import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'primitive.dart' show SdkObservationScope;
import 'dom_tree.dart';

/// Observes native controls that are part of an application but have no SDK
/// controller. Mark the controls with `data-agent-native` or set a selector.
class SdkDomObservation extends StatefulComponent {
  const SdkDomObservation({
    super.key,
    required this.id,
    required this.child,
    this.selector = '[data-agent-native]',
  });

  final String id, selector;
  final Component child;

  @override
  State<SdkDomObservation> createState() => _DomObservationState();
}

class _DomObservationState extends State<SdkDomObservation> {
  final controls = <web.HTMLElement, _NativeControl>{};
  final root = GlobalNodeKey<web.HTMLElement>();
  ObservationRegistry? registry;
  web.MutationObserver? observer;

  void clear() {
    observer?.disconnect();
    observer = null;
    for (final control in controls.values) {
      control.dispose();
    }
    controls.clear();
  }

  void scan() {
    final element = root.currentNode, target = registry;
    if (!mounted || element == null || target == null) return;
    final matches = element.querySelectorAll(component.selector);
    final discovered = <web.HTMLElement>{};
    for (var index = 0; index < matches.length; index++) {
      final match = matches.item(index);
      if (match == null || !match.isA<web.HTMLElement>()) continue;
      final node = match as web.HTMLElement;
      final metadata = _NativeControl.describe(node);
      if (metadata == null) continue;
      discovered.add(node);
      final current = controls[node];
      if (current?.metadata == metadata) continue;
      current?.dispose();
      controls[node] = _NativeControl(target, node, metadata);
    }
    for (final node
        in controls.keys.where((node) => !discovered.contains(node)).toList()) {
      controls.remove(node)!.dispose();
    }
  }

  void start() {
    if (!mounted || registry == null || root.currentNode == null) return;
    observer ??= web.MutationObserver((() => scan()).toJS)
      ..observe(
        root.currentNode!,
        web.MutationObserverInit(
          subtree: true,
          childList: true,
          characterData: true,
          attributes: true,
        ),
      );
    scan();
  }

  @override
  void dispose() {
    clear();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final inherited = SdkObservationScope.of(context);
    if (inherited != registry) {
      clear();
      registry = inherited;
    }
    if (kIsWeb && inherited != null)
      context.binding.addPostFrameCallback(start);
    return div(key: root, id: component.id, [component.child]);
  }
}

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
  final name = root == null ? fallback ?? '' : _explicitAccessibleName(root);
  return name.isEmpty ? null : name;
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

List<String> nativeObservationSections(web.HTMLElement? node) {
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

String nativeAccessibleName(web.HTMLElement node) {
  final explicit = _explicitAccessibleName(node);
  if (explicit.isNotEmpty) return explicit;
  final labels = _labels(node);
  final named = [
    if (labels != null)
      for (var i = 0; i < labels.length; i++)
        _agentText(labels.item(i) as web.Element?),
  ].where((s) => s.isNotEmpty).join(' ');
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

enum _NativeKind { button, text, checkbox, radio, select }

typedef _NativeMetadata = ({
  _NativeKind kind,
  String name,
  bool secret,
  bool offLimits,
  String? confirm,
});

class _NativeControl {
  _NativeControl(ObservationRegistry registry, this.node, this.metadata) {
    previous = metadata.secret ? null : read();
    entry = registry.attach(
      switch (metadata.kind) {
        _NativeKind.button => node.tagName == 'A' ? 'link' : 'button',
        _NativeKind.text => node.tagName == 'TEXTAREA' ? 'textarea' : 'input',
        _NativeKind.checkbox => 'checkbox',
        _NativeKind.radio => 'radio',
        _NativeKind.select => 'select',
      },
      label: metadata.name,
      resolveLabel: () => nativeAccessibleName(node),
      resolvePosition: () => DomObservationPosition.of(node),
      resolveRow: () => nativeObservationRow(node),
      resolveSections: () => nativeObservationSections(node),
      offLimits: metadata.offLimits,
      hidden: () => hidden || nativeAccessibleName(node).isEmpty,
      secret: metadata.secret,
      resolveSecret: () => sensitiveObservationInput(node),
      resolvePlaceholder: metadata.kind == _NativeKind.text
          ? () => node.getAttribute('placeholder')
          : null,
      confirm: metadata.confirm,
      read: () => {
        if (metadata.kind != _NativeKind.button)
          key: sensitiveObservationInput(node) ? '[redacted]' : read(),
      },
      actions: () => available
          ? {
              action: (args) async {
                if (!write(args)) return false;
                if (metadata.kind == _NativeKind.button) return true;
                await Future<void>.delayed(Duration.zero);
                return matches(args.single);
              },
            }
          : {},
      items: metadata.kind == _NativeKind.select ? options : null,
      restore: (field, expected, value) =>
          field == key &&
          !metadata.secret &&
          available &&
          matches(expected) &&
          write([value]) &&
          matches(value),
    );
    node.addEventListener('input', changed);
    node.addEventListener('change', changed);
  }

  final web.HTMLElement node;
  final _NativeMetadata metadata;
  late final ObservedControl entry;
  Object? previous;
  ChangeSource? dispatching;

  static _NativeMetadata? describe(web.HTMLElement node) {
    final kind = switch (node.tagName) {
      'BUTTON' || 'A' => _NativeKind.button,
      'SELECT' => _NativeKind.select,
      'TEXTAREA' => _NativeKind.text,
      'INPUT' => switch ((node as web.HTMLInputElement).type) {
        'button' || 'reset' || 'submit' || 'image' => _NativeKind.button,
        'checkbox' => _NativeKind.checkbox,
        'radio' => _NativeKind.radio,
        'hidden' || 'file' => null,
        _ => _NativeKind.text,
      },
      _ => null,
    };
    if (kind == null || node.tagName == 'A' && !node.hasAttribute('href'))
      return null;
    final name = nativeAccessibleName(node);
    if (name.isEmpty) return null;
    return (
      kind: kind,
      name: name,
      secret: sensitiveObservationInput(node),
      offLimits: composedClosest(node, '[data-agent-hidden]') != null,
      confirm: composedClosest(
        node,
        '[data-agent-confirm]',
      )?.getAttribute('data-agent-confirm'),
    );
  }

  String get key => switch (metadata.kind) {
    _NativeKind.checkbox || _NativeKind.radio => 'checked',
    _ => 'value',
  };

  String get action => switch (metadata.kind) {
    _NativeKind.button => 'press',
    _NativeKind.checkbox || _NativeKind.radio => 'setChecked',
    _ => 'setValue',
  };

  bool get hidden =>
      !node.isConnected ||
      composedClosest(
            node,
            '[inert], [hidden], [data-agent-hidden], [aria-hidden=true]',
          ) !=
          null ||
      node.getClientRects().length == 0 ||
      web.window.getComputedStyle(node).visibility != 'visible';

  bool get available =>
      !hidden &&
      !sensitiveObservationInput(node) &&
      !node.matches(
        ':disabled, [aria-disabled=true], [readonly], [aria-readonly=true]',
      );

  web.HTMLSelectElement get select => node as web.HTMLSelectElement;
  Iterable<web.HTMLOptionElement> get selectOptions sync* {
    final options = select.options;
    for (var i = 0; i < options.length; i++) {
      yield options.item(i) as web.HTMLOptionElement;
    }
  }

  Iterable<AgentItem> options() => selectOptions.map(
    (option) => AgentItem(
      option.value,
      option.label,
      disabled: option.matches(':disabled'),
    ),
  );

  Object? read() => switch (metadata.kind) {
    _NativeKind.button => null,
    _NativeKind.checkbox ||
    _NativeKind.radio => (node as web.HTMLInputElement).checked,
    _NativeKind.text =>
      node.tagName == 'TEXTAREA'
          ? (node as web.HTMLTextAreaElement).value
          : (node as web.HTMLInputElement).value,
    _NativeKind.select =>
      select.multiple
          ? List<String>.unmodifiable(
              selectOptions.where((o) => o.selected).map((o) => o.value),
            )
          : select.value,
  };

  bool matches(Object? expected) {
    final current = read();
    if (current is List && expected is List)
      return current.length == expected.length &&
          current.every(expected.contains);
    return current == expected;
  }

  bool write(List<Object?> args) {
    if (!available || metadata.secret || metadata.offLimits) return false;
    dispatching = currentChangeSource;
    try {
      if (metadata.kind == _NativeKind.button) {
        if (args.isNotEmpty) return false;
        node.click();
        return true;
      }
      if (args.length != 1) return false;
      final value = args.single;
      if (matches(value)) return true;
      switch (metadata.kind) {
        case _NativeKind.checkbox:
        case _NativeKind.radio:
          if (value is! bool || metadata.kind == _NativeKind.radio && !value)
            return false;
          node.click();
          return true;
        case _NativeKind.text:
          if (value is! String) return false;
          final previous = read() as String;
          void setText(String text) {
            if (node.tagName == 'TEXTAREA') {
              (node as web.HTMLTextAreaElement).value = text;
            } else {
              (node as web.HTMLInputElement).value = text;
            }
          }
          setText(value);
          if (!matches(value)) {
            setText(previous);
            return false;
          }
        case _NativeKind.select:
          final active = selectOptions
              .where((option) => !option.matches(':disabled'))
              .map((o) => o.value)
              .toSet();
          if (select.multiple) {
            if (value is! List ||
                !value.every(active.contains) ||
                value.toSet().length != value.length)
              return false;
            for (final option in selectOptions) {
              option.selected = value.contains(option.value);
            }
          } else {
            if (value is! String || !active.contains(value)) return false;
            select.value = value;
          }
        case _NativeKind.button:
          return false;
      }
      for (final event in ['input', 'change']) {
        node.dispatchEvent(web.Event(event, web.EventInit(bubbles: true)));
      }
      return true;
    } finally {
      dispatching = null;
    }
  }

  late final changed = ((web.Event event) {
    if (hidden || sensitiveObservationInput(node) || matches(previous)) return;
    final current = read(), from = previous;
    previous = current;
    withChangeSource(
      dispatching ??
          (event.isTrusted ? ChangeSource.virtual : ChangeSource.programmatic),
      () => entry.change(key, from, current, event.type),
    );
  }).toJS;

  void dispose() {
    node.removeEventListener('input', changed);
    node.removeEventListener('change', changed);
    entry.detach();
  }
}
