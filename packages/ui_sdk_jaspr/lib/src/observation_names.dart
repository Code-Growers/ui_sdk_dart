import 'package:jaspr/jaspr.dart' show kIsWeb;
import 'package:ui_sdk_core/ui_sdk_core.dart' show sensitiveAutofill;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_tree.dart';

const _privateNameSource = '[data-agent-secret], [data-agent-hidden]';

String _agentText(web.Element? source, {bool rendered = false}) {
  if (source == null || composedClosest(source, _privateNameSource) != null)
    return '';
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
              web.window.getComputedStyle(element).display == 'none'))
        return;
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

String _explicitAccessibleName(web.Element node) {
  final ids =
      node.getAttribute('aria-labelledby')?.split(RegExp(r'\s+')) ?? const [];
  final text = ids
      .map((id) => _agentText(elementInTree(node, id)))
      .where((label) => label.isNotEmpty)
      .join(' ');
  if (text.isNotEmpty) return text;
  if (node.getAttribute('aria-label')?.trim() case final label?
      when label.isNotEmpty)
    return label;
  return '';
}

/// A composite's name comes from its root. Its options and panel content may
/// have their own names, even when there is only one item.
String? observationRootName(web.HTMLElement? root, String? fallback) {
  if (root != null && composedClosest(root, _privateNameSource) != null)
    return null;
  final name = root == null ? fallback ?? '' : _explicitAccessibleName(root);
  return name.isEmpty ? null : name;
}

/// Resolves names from a primitive's own parts without borrowing item or panel
/// contents. A popup may fall back to the accessible name of its panel.
String? primitiveObservationName(Map<String, Set<web.HTMLElement>> parts) {
  final panels = parts['content'] ?? const <web.HTMLElement>{};
  final items = parts['item'] ?? const <web.HTMLElement>{};
  String? nameOf(web.HTMLElement? node, {bool allowText = false}) {
    if (node == null || composedClosest(node, _privateNameSource) != null)
      return null;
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

bool observationSecret(web.HTMLElement? node) => node == null
    ? kIsWeb
    : composedClosest(node, '[data-agent-secret]') != null;

bool sensitiveObservationInput(web.HTMLElement? node) =>
    observationSecret(node) ||
    node != null &&
        (node.getAttribute('type')?.toLowerCase() == 'password' ||
            sensitiveAutofill(
              (node.getAttribute('autocomplete') ?? '').split(RegExp(r'\s+')),
            ));

bool observationItemDisabled(web.HTMLElement? group, String id) {
  if (group == null) return kIsWeb;
  final node = elementInTree(group, id);
  return node != null &&
      (node.matches(':disabled') ||
          composedClosest(node, '[aria-disabled=true], [inert]') != null);
}

List<String> nativeObservationSections(web.Element? node) {
  if (node == null || composedClosest(node, _privateNameSource) != null)
    return const [];
  final sections = <String>[];
  const landmarks =
      'section, fieldset, [role=region], [role=group], [role=tabpanel]';
  for (
    var parent = composedParent(node);
    parent != null;
    parent = composedParent(parent)
  ) {
    if (!parent.matches(landmarks) ||
        parent.matches('[hidden], [aria-hidden=true]'))
      continue;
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
  if (anchors.any((node) => composedClosest(node, _privateNameSource) != null))
    return null;
  const records = 'li, tr, [role=row], [role=listitem]';
  final rows = {for (final node in anchors) composedClosest(node, records)};
  final row = rows.singleOrNull;
  if (row == null ||
      composedClosest(row, 'thead, $_privateNameSource, [hidden]') != null ||
      row.querySelector(':scope > :not(th):not([role=columnheader])') == null &&
          row.childElementCount > 0)
    return null;
  final own = <web.Element>{root, ...parts, ...contents};
  if (own.any((part) => part.contains(row))) return null;
  for (final part in parts) {
    final labels = _labels(part);
    if (labels == null) continue;
    for (var i = 0; i < labels.length; i++) {
      own.add(labels.item(i) as web.Element);
    }
  }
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
          el.matches(
            '$_privateNameSource, [hidden], [aria-hidden=true], input, select, textarea, script, style, template',
          ))
        return;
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
  final excluded =
      '$marks, [inert], [hidden], [aria-hidden=true], [data-ending-style]';
  if (composedClosest(node, excluded) != null) return false;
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
      final label = labels.item(i) as web.HTMLElement;
      final text = _agentText(
        label,
        rendered: label.getClientRects().length > 0,
      );
      if (text.isNotEmpty) names.add(text);
    }
  }
  final named = names.join(' ');
  if (named.isNotEmpty) return named;
  if (node.tagName == 'INPUT') {
    final input = node as web.HTMLInputElement;
    if (composedClosest(node, _privateNameSource) == null &&
        const {'button', 'submit', 'reset'}.contains(input.type))
      return input.value.trim();
  } else if (!const {'TEXTAREA', 'SELECT'}.contains(node.tagName)) {
    final content = _agentText(node, rendered: true);
    if (content.isNotEmpty) return content;
  }
  return node.getAttribute('title')?.trim() ?? '';
}
