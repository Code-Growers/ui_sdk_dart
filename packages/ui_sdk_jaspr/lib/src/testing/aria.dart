// Reading the DOM the way assistive technology does, for `checkPattern`:
// roles, names, tab stops, id references, direction, and what a person can't
// reach. Approximations a page can answer without asking a screen reader.
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// What takes focus, like the tab order in `input.dart`.
const focusableSelector =
    'a[href], button, input, select, textarea, summary, [tabindex], '
    '[contenteditable]:not([contenteditable=false])';

const _referenceAttributes = [
  'aria-controls',
  'aria-labelledby',
  'aria-describedby',
  'aria-activedescendant',
  'aria-owns',
];

// The roles elements have without a `role` attribute, for the ones patterns use.
const _implicitRoles = [
  ('button', 'button'),
  ('a[href]', 'link'),
  ('input[type=checkbox][switch]', 'switch'),
  ('input[type=checkbox]', 'checkbox'),
  ('input[type=radio]', 'radio'),
  ('input[type=range]', 'slider'),
  ('dialog', 'dialog'),
  ('h1, h2, h3, h4, h5, h6', 'heading'),
];

/// Roles a name can come from the element's text for.
const namedByContent = {
  'button',
  'cell',
  'checkbox',
  'columnheader',
  'gridcell',
  'heading',
  'link',
  'menuitem',
  'menuitemcheckbox',
  'menuitemradio',
  'option',
  'radio',
  'row',
  'rowheader',
  'switch',
  'tab',
  'treeitem',
};

/// The element's role: its first `role` token, else the implicit role.
String roleOf(web.Element el) {
  final explicit = (el.getAttribute('role') ?? '').trim();
  if (explicit.isNotEmpty) return explicit.split(RegExp(r'\s+')).first;
  for (final (selector, role) in _implicitRoles) {
    if (el.matches(selector)) return role;
  }
  return '';
}

/// The elements `selector` matches in `scope`, in page order.
List<web.Element> queryAll(web.Node scope, String selector) {
  final web.NodeList nodes;
  if (scope.isA<web.Document>()) {
    nodes = (scope as web.Document).querySelectorAll(selector);
  } else if (scope.isA<web.DocumentFragment>()) {
    nodes = (scope as web.DocumentFragment).querySelectorAll(selector);
  } else {
    nodes = (scope as web.Element).querySelectorAll(selector);
  }
  return [for (var i = 0; i < nodes.length; i++) nodes.item(i) as web.Element];
}

List<web.Element> _childrenOf(web.Element el) {
  final children = el.children;
  return [for (var i = 0; i < children.length; i++) children.item(i)!];
}

web.CSSStyleDeclaration _style(web.Element el) =>
    web.window.getComputedStyle(el);

/// Not rendered, so no person meets it: removed, `hidden`, or `inert`.
bool isGone(web.Element el) =>
    !el.isConnected || el.closest('[hidden], [inert]') != null;

/// Rendered but hidden from screen readers, or unreachable: focus must never land here.
bool isUnreachable(web.Element el) =>
    el.closest('[aria-hidden="true"], [inert]') != null;

// The parent the page renders an element in: the slot it's assigned to, or a shadow root's host.
web.Element? _renderedParent(web.Element el) {
  final slot = el.assignedSlot;
  if (slot != null) return slot;
  final parent = el.parentElement;
  if (parent != null) return parent;
  final node = el.parentNode;
  if (node != null && node.isA<web.ShadowRoot>()) {
    return (node as web.ShadowRoot).host;
  }
  return null;
}

/// Whether `display: none` on `el` or an element around it hides it.
bool isUndisplayed(web.Element? el) {
  for (var at = el; at != null; at = _renderedParent(at)) {
    if (_style(at).display == 'none') return true;
  }
  return false;
}

/// Every element in `scope` with one of `roles`, in page order, leaving out
/// what isn't rendered or is hidden from screen readers. With `displayed`
/// false it keeps what styles hide, like a collapsed tree branch's group.
List<web.Element> withRole(
  web.Element scope,
  List<String> roles, {
  bool displayed = true,
}) => [
  for (final el in queryAll(scope, '*'))
    if (roles.contains(roleOf(el)) &&
        !isGone(el) &&
        !isUnreachable(el) &&
        (!displayed || !isUndisplayed(el)))
      el,
];

/// Whether an attribute is "true" or "false", as a boolean state must be.
bool hasBoolean(web.Element el, String attribute) =>
    const ['true', 'false'].contains(el.getAttribute(attribute) ?? '');

/// A checked state as a screen reader reads it: aria-checked, or a native input's `checked`.
String checkedOf(web.Element el) =>
    el.isA<web.HTMLInputElement>() && !el.hasAttribute('aria-checked')
    ? '${(el as web.HTMLInputElement).checked}'
    : (el.getAttribute('aria-checked') ?? '');

/// `aria-readonly` says a control keeps its state: it takes focus, never a change.
bool isReadOnly(web.Element el) => el.getAttribute('aria-readonly') == 'true';

/// Disabled natively, or by `aria-disabled="true"`.
bool isDisabledElement(web.Element el) =>
    el.matches(':disabled') || el.getAttribute('aria-disabled') == 'true';

bool _isTabStop(web.Element el) {
  if (!el.matches(focusableSelector) || isGone(el)) return false;
  if ((el as web.HTMLElement).tabIndex < 0 || el.matches(':disabled')) {
    return false;
  }
  final input = el.isA<web.HTMLInputElement>()
      ? el as web.HTMLInputElement
      : null;
  if (input != null && input.type == 'hidden') return false;
  if (isUndisplayed(el)) return false;
  // Native radios that share a name are one stop: the checked one, else the first.
  if (input != null && input.type == 'radio' && input.name.isNotEmpty) {
    final group = [
      for (final radio in queryAll(el.ownerDocument!, 'input[type=radio]'))
        if ((radio as web.HTMLInputElement).name == input.name &&
            radio.form == input.form &&
            !isUndisplayed(radio))
          radio,
    ];
    web.Element? stop;
    for (final radio in group) {
      if (radio.checked) {
        stop = radio;
        break;
      }
    }
    stop ??= group.isEmpty ? null : group.first;
    return el == stop;
  }
  return true;
}

/// The elements in `scope`, itself included, that Tab stops at.
List<web.Element> tabStops(web.Element scope) => [
  for (final el in [scope, ...queryAll(scope, focusableSelector)])
    if (_isTabStop(el)) el,
];

/// The elements in `scope` that can take focus, by Tab or by script, like roving items.
List<web.Element> focusables(web.Element scope) => [
  for (final el in queryAll(scope, focusableSelector))
    if (!isGone(el) &&
        !el.matches(':disabled') &&
        !(el.isA<web.HTMLInputElement>() &&
            (el as web.HTMLInputElement).type == 'hidden') &&
        !isUndisplayed(el))
      el,
];

/// The id references an attribute holds.
List<String> ids(web.Element el, String attribute) =>
    (el.getAttribute(attribute) ?? '')
        .split(RegExp(r'\s+'))
        .where((id) => id.isNotEmpty)
        .toList();

String _textOf(web.Element el) =>
    (el.textContent ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();

/// The element an id reference names, in the document or shadow root `el` is
/// in, as ARIA resolves it.
web.Element? byId(web.Element el, String id) {
  final root = el.getRootNode();
  if (root.isA<web.Document>()) {
    return (root as web.Document).getElementById(id);
  }
  if (root.isA<web.ShadowRoot>()) {
    return (root as web.ShadowRoot).getElementById(id);
  }
  return null;
}

/// An id reference that points at nothing, with the attribute that holds it.
typedef DanglingReference = ({web.Element el, String attribute, String id});

/// The id references in `scope` that point at nothing.
List<DanglingReference> danglingReferences(web.Element scope) {
  final dangling = <DanglingReference>[];
  // What isn't rendered says nothing to anyone, like a popup that closed.
  for (final el in [scope, ...queryAll(scope, '*')]) {
    if (isGone(el)) continue;
    for (final attribute in _referenceAttributes) {
      // A closed popup's trigger may point at a popup that isn't rendered,
      // as axe allows: aria-controls with aria-expanded=false.
      if (attribute == 'aria-controls' &&
          el.getAttribute('aria-expanded') == 'false') {
        continue;
      }
      for (final id in ids(el, attribute)) {
        if (byId(el, id) == null) {
          dangling.add((el: el, attribute: attribute, id: id));
        }
      }
    }
  }
  return dangling;
}

/// Whether `el` reads right to left: the nearest `dir`, else its computed direction.
bool isRtl(web.Element el) {
  final dir = el.closest('[dir]')?.getAttribute('dir')?.toLowerCase();
  if (dir == 'rtl' || dir == 'ltr') return dir == 'rtl';
  return _style(el).direction == 'rtl';
}

/// A short selector that names an element in a problem, like `button#tabs-tab-b[role=tab]`.
String describe(web.Element? el) {
  if (el == null) return 'nothing';
  if (el == el.ownerDocument?.body) return 'body';
  final role = el.getAttribute('role');
  final id = el.id;
  final selector =
      '${el.tagName.toLowerCase()}${id.isNotEmpty ? '#$id' : ''}'
      '${role != null && role.isNotEmpty ? '[role=$role]' : ''}';
  // Without an id, the start of its text tells an item from its siblings. A
  // container's text is all its items', which tells nothing.
  if (id.isNotEmpty ||
      (el.children.length > 0 && !namedByContent.contains(roleOf(el)))) {
    return selector;
  }
  final text = _textOf(el);
  final start = text.length > 24 ? text.substring(0, 24) : text;
  return start.isNotEmpty ? '$selector "$start"' : selector;
}

// Accessible names, close to how browsers compute them
// (https://www.w3.org/TR/accname-1.2/#computation-steps).

// Hidden from everyone, by attribute or by styles.
bool _isHidden(web.Element el) {
  if (el.hasAttribute('hidden') || el.getAttribute('aria-hidden') == 'true') {
    return true;
  }
  final style = _style(el);
  return style.display == 'none' || style.visibility == 'hidden';
}

// The text of the elements aria-labelledby names, each by its aria-label or its content.
String _labelledByOf(web.Element el) => [
  for (final id in ids(el, 'aria-labelledby'))
    if (byId(el, id) case final label?)
      label.getAttribute('aria-label') ?? _contentOf(label, labelling: true),
].join(' ');

// What an image or an icon is called by its own markup: an `<img>`'s alt or an `<svg>`'s `<title>`.
String _embeddedName(web.Element el) {
  if (el.localName == 'img') return el.getAttribute('alt') ?? '';
  if (el.localName != 'svg') return '';
  for (final child in _childrenOf(el)) {
    if (child.localName == 'title') return child.textContent ?? '';
  }
  return '';
}

// What an element inside another's content adds to its name.
String _nameWithin(web.Element el, bool labelling, bool hidden) {
  if (el.matches('input, select, textarea')) return '';
  var own = !labelling ? _labelledByOf(el) : '';
  if (own.isEmpty) own = el.getAttribute('aria-label')?.trim() ?? '';
  if (own.isEmpty) own = _embeddedName(el);
  if (own.isNotEmpty) return ' $own ';
  // An icon's drawing isn't text.
  if (el.localName == 'svg') return '';
  final content = _contentOf(el, labelling: labelling, hidden: hidden);
  final title = el.getAttribute('title');
  return content.isNotEmpty
      ? content
      : (title != null && title.isNotEmpty ? ' $title ' : '');
}

// The text an element's content names it with, without its hidden descendants.
String _contentOf(web.Element el, {bool labelling = false, bool? hidden}) {
  // Whether the element is hidden matters only for its child elements, so
  // text alone reads no styles.
  bool? hiddenSelf = hidden;
  final buffer = StringBuffer();
  final nodes = el.childNodes;
  for (var i = 0; i < nodes.length; i++) {
    final node = nodes.item(i)!;
    if (node.nodeType == web.Node.TEXT_NODE) {
      buffer.write(node.nodeValue ?? '');
    } else if (node.nodeType == web.Node.ELEMENT_NODE) {
      final hide = hiddenSelf ??= _isHidden(el);
      if (!hide && _isHidden(node as web.Element)) continue;
      final child = node as web.Element;
      final name = _nameWithin(child, labelling, hide);
      buffer.write(_apart(child, name) ? ' $name ' : name);
    }
  }
  return buffer.toString();
}

// Anything but plain inline content stands apart from its neighbors, as
// Chromium names it. An empty inline-block doesn't.
bool _apart(web.Element el, String name) {
  final display = _style(el).display;
  return display.isNotEmpty &&
      display != 'inline' &&
      (!display.startsWith('inline') || name.trim().isNotEmpty);
}

String _collapse(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

String _labelsOf(web.Element el) {
  if (!el.isA<web.HTMLInputElement>() &&
      !el.isA<web.HTMLButtonElement>() &&
      !el.isA<web.HTMLSelectElement>() &&
      !el.isA<web.HTMLTextAreaElement>() &&
      !el.isA<web.HTMLMeterElement>() &&
      !el.isA<web.HTMLOutputElement>() &&
      !el.isA<web.HTMLProgressElement>()) {
    return '';
  }
  final labels = (el as web.HTMLInputElement).labels;
  if (labels == null) return '';
  return [
    for (var i = 0; i < labels.length; i++)
      _contentOf(labels.item(i) as web.Element),
  ].join(' ');
}

/// An approximate accessible name: what `aria-labelledby`, `aria-label`,
/// labels, an image's alt, content for roles named by it, or `title` give,
/// with whitespace collapsed.
String accessibleName(web.Element el) {
  final sources = <String Function()>[
    () => _labelledByOf(el),
    () => el.getAttribute('aria-label') ?? '',
    () => _labelsOf(el),
    () => _embeddedName(el),
    () => namedByContent.contains(roleOf(el)) ? _contentOf(el) : '',
    () => el.getAttribute('title') ?? '',
  ];
  for (final source in sources) {
    final name = _collapse(source());
    if (name.isNotEmpty) return name;
  }
  return '';
}

/// A number as JavaScript writes it: `30`, not `30.0`.
String formatNumber(num value) {
  if (value is double &&
      value.isFinite &&
      value == value.truncateToDouble() &&
      value.abs() < 1e21) {
    return value.toInt().toString();
  }
  return '$value';
}

/// A number as JavaScript's `Number()` reads an attribute: missing is NaN, blank is 0.
double numberOf(String? text) {
  if (text == null) return double.nan;
  final trimmed = text.trim();
  if (trimmed.isEmpty) return 0;
  return double.tryParse(trimmed) ?? double.nan;
}
