import 'package:jaspr/jaspr.dart' show kIsWeb;
import 'package:ui_sdk_core/ui_sdk_core.dart'
    show ObservationRegistry, sensitiveAutofill;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_tree.dart';

const _privateNameSource = '[data-agent-secret], [data-agent-hidden]';

String _agentText(web.Element? source, {bool rendered = false}) {
  if (source == null || markedClosest(source, _privateNameSource) != null) {
    return '';
  }
  final excluded = rendered
      ? '$_privateNameSource, [aria-hidden=true]'
      : _privateNameSource;
  if (source.querySelector(excluded) == null) {
    return (rendered && source.isA<web.HTMLElement>()
            ? (source as web.HTMLElement).innerText
            : source.textContent ?? '')
        .trim();
  }
  final text = StringBuffer();
  void append(web.Node node) {
    if (node.isA<web.Element>()) {
      final element = node as web.Element;
      if (element.matches(excluded)) return;
      if (rendered &&
          (element.matches('[hidden], script, style, template') ||
              web.window.getComputedStyle(element).display == 'none')) {
        return;
      }
    }
    if (node.nodeType == 3) {
      text.write(node.textContent ?? '');
      return;
    }
    for (
      var child = node.firstChild;
      child != null;
      child = child.nextSibling
    ) {
      append(child);
    }
  }

  append(source);
  return text.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

// Names, close to how browsers compute them
// (https://www.w3.org/TR/accname-1.2/#computation-steps), as the testing
// kit's `accessibleName` reads them, leaving out what the page marks private.

bool _nameHidden(web.Element el) {
  if (el.hasAttribute('hidden') || el.getAttribute('aria-hidden') == 'true') {
    return true;
  }
  final style = web.window.getComputedStyle(el);
  return style.display == 'none' || style.visibility == 'hidden';
}

// What an image or an icon is called by its own markup: an `<img>`'s alt or
// an `<svg>`'s `<title>`.
String _embeddedName(web.Element el) {
  if (el.localName == 'img') return el.getAttribute('alt') ?? '';
  if (el.localName != 'svg') return '';
  for (
    var child = el.firstElementChild;
    child != null;
    child = child.nextElementSibling
  ) {
    if (child.localName == 'title') return child.textContent ?? '';
  }
  return '';
}

// The text of the elements aria-labelledby names, each by its aria-label or
// its content. A hidden element still names another this way.
String _labelledByText(web.Element el) => [
  for (final id in (el.getAttribute('aria-labelledby') ?? '').split(
    RegExp(r'\s+'),
  ))
    if (id.isNotEmpty)
      if (elementInTree(el, id) case final label?
          when markedClosest(label, _privateNameSource) == null)
        label.getAttribute('aria-label') ?? _contentRaw(label, labelling: true),
].join(' ');

// What an element inside another's content adds to its name: its own
// labelledby, aria-label, image alt, content, then title. A field inside a
// label adds nothing, so a label doesn't repeat its field's name.
String _nameWithin(web.Element el, bool labelling, bool hidden) {
  if (el.matches('input, select, textarea')) return '';
  var own = labelling ? '' : _labelledByText(el);
  if (own.isEmpty) own = el.getAttribute('aria-label')?.trim() ?? '';
  if (own.isEmpty) own = _embeddedName(el);
  if (own.isNotEmpty) return ' $own ';
  if (el.localName == 'svg') return '';
  final content = _contentRaw(el, labelling: labelling, hidden: hidden);
  final title = el.getAttribute('title');
  return content.isNotEmpty
      ? content
      : (title != null && title.isNotEmpty ? ' $title ' : '');
}

// Anything but plain inline content stands apart from its neighbors, as
// Chromium names it. An empty inline-block doesn't.
bool _apart(web.Element el, String name) {
  final display = web.window.getComputedStyle(el).display;
  return display.isNotEmpty &&
      display != 'inline' &&
      (!display.startsWith('inline') || name.trim().isNotEmpty);
}

// The text an element's content names it with, without its hidden or private
// descendants. A hidden element gives all its text, as browsers do when it
// names another.
String _contentName(web.Element el) => _collapse(_contentRaw(el));

String _contentRaw(web.Element el, {bool labelling = false, bool? hidden}) {
  if (markedClosest(el, _privateNameSource) != null) return '';
  // Whether the element is hidden matters only for its child elements, so
  // text alone reads no styles.
  bool? hiddenSelf = hidden;
  final text = StringBuffer();
  for (var node = el.firstChild; node != null; node = node.nextSibling) {
    if (node.nodeType == 3) {
      text.write(node.nodeValue ?? '');
    } else if (node.nodeType == 1) {
      final child = node as web.Element;
      if (child.matches('$_privateNameSource, script, style, template')) {
        continue;
      }
      final hide = hiddenSelf ??= _nameHidden(el);
      if (!hide && _nameHidden(child)) {
        continue;
      }
      final name = _nameWithin(child, labelling, hide);
      text.write(_apart(child, name) ? ' $name ' : name);
    }
  }
  return text.toString();
}

String _collapse(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

String _explicitAccessibleName(web.Element node) {
  final text = _collapse(_labelledByText(node));
  if (text.isNotEmpty) return text;
  if (node.getAttribute('aria-label')?.trim() case final label?
      when label.isNotEmpty) {
    return label;
  }
  return '';
}

/// A composite's name comes from its root. Its options and panel content may
/// have their own names, even when there is only one item.
String? observationRootName(web.HTMLElement? root, String? fallback) {
  if (root != null && markedClosest(root, _privateNameSource) != null) {
    return null;
  }
  final name = root == null ? fallback ?? '' : _explicitAccessibleName(root);
  return name.isEmpty ? null : name;
}

/// Resolves names from a primitive's own parts without borrowing item or panel
/// contents. A popup may fall back to the accessible name of its panel.
String? primitiveObservationName(Map<String, Set<web.HTMLElement>> parts) {
  final panels = parts['content'] ?? const <web.HTMLElement>{};
  final items = parts['item'] ?? const <web.HTMLElement>{};
  String? nameOf(web.HTMLElement? node, {bool allowText = false}) {
    if (node == null || markedClosest(node, _privateNameSource) != null) {
      return null;
    }
    final value = allowText
        ? nativeAccessibleName(node)
        : _explicitAccessibleName(node);
    return value.isEmpty ? null : value;
  }

  String? resolve({required bool shownOnly}) {
    web.HTMLElement? own(String slot, {bool inPanel = false}) => parts[slot]
        ?.where(
          (node) =>
              (!shownOnly || composedClosest(node, '[hidden]') == null) &&
              (inPanel ||
                  !panels.any(
                    (panel) => panel != node && panel.contains(node),
                  )) &&
              !items.any((item) => item.contains(node)),
        )
        .singleOrNull;
    String? named(String slot, {bool allowText = false}) =>
        nameOf(own(slot), allowText: allowText);
    final root = own('root');
    final primary =
        named('label', allowText: true) ??
        named('group') ??
        nameOf(root) ??
        named('input', allowText: true) ??
        nameOf(own('title', inPanel: true), allowText: true) ??
        nameOf(own('heading', inPanel: true), allowText: true) ??
        named('trigger', allowText: true);
    if (primary != null) return primary;
    if (root?.matches('button, [role=button]') == true) {
      final name = nameOf(root, allowText: true);
      if (name != null) return name;
    }
    const handled = {
      'label',
      'root',
      'group',
      'input',
      'title',
      'heading',
      'trigger',
      'item',
      'content',
    };
    for (final slot in parts.keys.where((slot) => !handled.contains(slot))) {
      final name = named(slot);
      if (name != null) return name;
    }
    return parts.containsKey('trigger') ? named('content') : null;
  }

  return resolve(shownOnly: true) ?? resolve(shownOnly: false);
}

const _agentMarks = [
  'data-agent-confirm',
  'data-agent-hidden',
  'data-agent-secret',
  'data-agent-native',
];
final _markChecked = Expando<bool>('agentMarks');

/// How many single-character edits turn [a] into [b].
int _editDistance(String a, String b) {
  var row = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      next.add(
        [
          row[j] + 1,
          next[j - 1] + 1,
          row[j - 1] + cost,
        ].reduce((x, y) => x < y ? x : y),
      );
    }
    row = next;
  }
  return row[b.length];
}

/// In development, warns once per element about a misspelled agent mark,
/// like `data-agent-confim`, on [node] or its ancestors. Only near misses
/// warn: an app may use `data-agent-*` for its own data.
void checkAgentMarks(web.Element? node, [void Function(String)? warn]) {
  var debug = false;
  assert(debug = true);
  if (!debug) return;
  for (
    web.Element? el = node;
    el != null && _markChecked[el] != true;
    el = el.parentElement
  ) {
    _markChecked[el] = true;
    final names = el.getAttributeNames().toDart.map((n) => n.toDart);
    for (final name in names) {
      if (!name.startsWith('data-agent-') || _agentMarks.contains(name)) {
        continue;
      }
      final near = _agentMarks
          .where((mark) => _editDistance(name, mark) <= 2)
          .firstOrNull;
      if (near != null) {
        (warn ?? print)(
          "ui-sdk: $name isn't an agent mark, so it does nothing. "
          'Did you mean $near?',
        );
      }
    }
  }
}

/// Receives development warnings about agent marks; tests replace it.
void Function(String) agentMarkWarning = print;

/// What a person must approve before an agent acts on [node]: the nearest
/// `data-agent-confirm` around it, or around the place its portal was declared.
String? agentConfirm(web.Element? node) => node == null
    ? null
    : markedClosest(
        node,
        '[data-agent-confirm]',
      )?.getAttribute('data-agent-confirm');

const _choices =
    '[role=option], [role=treeitem], [role=radio], [role=tab], option';

/// What a person must approve before an agent picks [item]: the mark on or
/// around it, and those inside what it shows. [region] is the mark around the
/// whole component, which every step on it asks anyway.
String? agentChoiceConfirm(web.Element item, String? region) {
  final marks = <String>{?agentConfirm(item), ...agentInnerConfirms(item)};
  marks.remove(region);
  return marks.isEmpty ? null : marks.join('; ');
}

/// The marks inside what [item] shows.
Set<String> agentInnerConfirms(web.Element item) {
  final marks = <String>{};
  final inside = item.querySelectorAll('[data-agent-confirm]');
  for (var index = 0; index < inside.length; index++) {
    final mark = inside.item(index) as web.Element;
    // A tree row holds its children, whose marks are their own.
    final owner = mark.closest(_choices);
    if (owner != null && owner != item && item.contains(owner)) continue;
    marks.add(mark.getAttribute('data-agent-confirm') ?? '');
  }
  return marks;
}

bool observationSecret(web.Element? node) =>
    node == null ? kIsWeb : markedClosest(node, '[data-agent-secret]') != null;

/// Whether agents may not see or change [node], by a mark on it, around it or
/// around the place its portal was declared.
bool observationOffLimits(web.Element? node) =>
    node != null && markedClosest(node, '[data-agent-hidden]') != null;

/// The fields that were a password, by the id and name they had then. A
/// renderer can use the element for another field later.
final _passwords = Expando<String>();

bool sensitiveObservationInput(web.HTMLElement? node) =>
    observationSecret(node) ||
    node != null &&
        (_holdsPassword(node) ||
            sensitiveAutofill(
              (node.getAttribute('autocomplete') ?? '').split(RegExp(r'\s+')),
            ));

/// Whether [node] is a password, or was one until its page showed the text.
bool _holdsPassword(web.Element node) {
  final field = '${node.id}\n${node.getAttribute('name')}';
  if (node.getAttribute('type')?.toLowerCase() == 'password') {
    _passwords[node] = field;
  }
  return _passwords[node] == field;
}

/// The elements whose controls keep what they show from agents without a mark
/// on the page.
final privateElements = <Iterable<web.Element> Function()>{};

Object? _readIn;
Set<web.Element> _privateRead = const {};

/// Reads [privateElements] once for all rows of a pass over the page.
Set<web.Element> _readPrivateElements() {
  final pass = ObservationRegistry.pass;
  if (pass == null || !identical(pass, _readIn)) {
    _privateRead = {for (final read in privateElements) ...read()};
    _readIn = pass;
  }
  return _privateRead;
}

bool observationItemDisabled(web.HTMLElement? group, String id) {
  if (group == null) return kIsWeb;
  final node = elementInTree(group, id);
  return node != null &&
      (node.matches(':disabled') ||
          composedClosest(node, '[aria-disabled=true], [inert]') != null);
}

List<String> nativeObservationSections(web.Element? node) {
  if (node == null || markedClosest(node, _privateNameSource) != null) {
    return const [];
  }
  final sections = <String>[];
  const landmarks =
      'section, fieldset, [role=region], [role=group], [role=tabpanel]';
  for (
    var parent = composedParent(node);
    parent != null;
    parent = composedParent(parent)
  ) {
    if (!parent.matches(landmarks) ||
        parent.matches('[hidden], [aria-hidden=true]')) {
      continue;
    }
    var name = _explicitAccessibleName(parent);
    if (name.isEmpty && parent.tagName == 'FIELDSET') {
      final legend = parent.querySelector(':scope > legend');
      if (legend != null &&
          !legend.matches('[hidden], [aria-hidden=true]') &&
          legend.getClientRects().length > 0 &&
          web.window.getComputedStyle(legend).visibility == 'visible') {
        name = _agentText(legend, rendered: true);
      }
    }
    if (name.isNotEmpty) sections.add(name);
  }
  return sections.reversed.toList();
}

web.NodeList? _labels(web.Element node) => switch (node.tagName) {
  'INPUT' => (node as web.HTMLInputElement).labels,
  'SELECT' => (node as web.HTMLSelectElement).labels,
  'TEXTAREA' => (node as web.HTMLTextAreaElement).labels,
  'BUTTON' => (node as web.HTMLButtonElement).labels,
  _ => null,
};

String? nativeObservationRow(web.HTMLElement? node) =>
    node == null ? null : popupObservationRow(node, [node]);

/// Reads the surrounding record while excluding the popup, its triggers and
/// their form labels. Multiple triggers must agree on one row, unless a
/// particular trigger owns the current opening.
String? popupObservationRow(
  web.HTMLElement? root,
  Iterable<web.Element> triggers, {
  web.Element? active,
  Iterable<web.Element> contents = const [],
}) {
  if (root == null || !root.isConnected) return null;
  final parts = triggers.where((node) => node.isConnected).toList();
  final anchors = parts.contains(active)
      ? [active!]
      : parts.isEmpty
      ? [root]
      : parts;
  if (anchors.any((node) => markedClosest(node, _privateNameSource) != null)) {
    return null;
  }
  const records = 'li, tr, [role=row], [role=listitem]';
  final rows = {for (final node in anchors) composedClosest(node, records)};
  final row = rows.singleOrNull;
  if (row == null ||
      markedClosest(row, _privateNameSource) != null ||
      composedClosest(row, 'thead, [hidden]') != null ||
      row.querySelector(':scope > :not(th):not([role=columnheader])') == null &&
          row.childElementCount > 0) {
    return null;
  }
  final own = <web.Element>{root, ...parts, ...contents};
  if (own.any((part) => part.contains(row))) return null;
  for (final part in parts) {
    final labels = _labels(part);
    if (labels == null) continue;
    for (var i = 0; i < labels.length; i++) {
      own.add(labels.item(i) as web.Element);
    }
  }
  final unmarked = _readPrivateElements();
  final words = <String>[];
  void visit(web.Node node) {
    if (node.nodeType == 3) {
      final word = node.textContent?.trim() ?? '';
      if (word.isNotEmpty) words.add(word);
      return;
    }
    if (node.isA<web.Element>()) {
      final el = node as web.Element;
      if (own.contains(el) ||
          unmarked.contains(el) ||
          el.matches(
            '$_privateNameSource, [hidden], [aria-hidden=true], input, select, textarea, script, style, template',
          )) {
        return;
      }
    }
    for (
      var child = node.firstChild;
      child != null;
      child = child.nextSibling
    ) {
      visit(child);
    }
  }

  visit(row);
  final name = words.join(' ');
  return name.isEmpty ? null : name.substring(0, name.length.clamp(0, 200));
}

bool visibleObservationChoice(
  web.HTMLElement node, {
  bool includeSecret = false,
}) {
  final marks = includeSecret ? '[data-agent-hidden]' : _privateNameSource;
  const unseen = '[inert], [hidden], [aria-hidden=true], [data-ending-style]';
  final excluded = '$marks, $unseen';
  if (markedClosest(node, marks) != null ||
      composedClosest(node, unseen) != null) {
    return false;
  }
  final style = web.window.getComputedStyle(node);
  if (style.display != 'contents') {
    return style.visibility == 'visible' && node.getClientRects().length > 0;
  }
  for (
    var child = node.firstElementChild;
    child != null;
    child = child.nextElementSibling
  ) {
    if (!child.matches(excluded) &&
        child.getClientRects().length > 0 &&
        web.window.getComputedStyle(child).visibility == 'visible') {
      return true;
    }
  }
  return false;
}

bool disabledObservationChoice(web.HTMLElement node) =>
    node.matches(':disabled') ||
    composedClosest(node, '[aria-disabled=true]') != null;

String nativeAccessibleName(web.HTMLElement node) {
  final explicit = _explicitAccessibleName(node);
  if (explicit.isNotEmpty) return explicit;
  final labels = _labels(node);
  final names = <String>[];
  if (labels != null) {
    for (var i = 0; i < labels.length; i++) {
      final text = _contentName(labels.item(i) as web.Element);
      if (text.isNotEmpty) names.add(text);
    }
  }
  final named = names.join(' ');
  if (named.isNotEmpty) return named;
  if (node.tagName == 'INPUT') {
    final input = node as web.HTMLInputElement;
    if (markedClosest(node, _privateNameSource) == null &&
        const {'button', 'submit', 'reset'}.contains(input.type)) {
      return input.value.trim();
    }
  } else if (!const {'TEXTAREA', 'SELECT'}.contains(node.tagName)) {
    final embedded = _collapse(_embeddedName(node));
    if (embedded.isNotEmpty) return embedded;
    final content = _contentName(node);
    if (content.isNotEmpty) return content;
  }
  return _collapse(node.getAttribute('title') ?? '');
}
