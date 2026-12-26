// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'dialog_layer.dart' show DialogLayer;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'primitive.dart' show SdkObservationScope;
import 'dom_tree.dart';
import 'observation_names.dart';

export 'observation_names.dart';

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
    if (kIsWeb && inherited != null) {
      context.binding.addPostFrameCallback(start);
    }
    return div(key: root, id: component.id, [component.child]);
  }
}

enum _NativeKind { button, text, checkbox, radio, select }

typedef _NativeMetadata = ({
  _NativeKind kind,
  String name,
  bool secret,
  bool offLimits,
});

class _NativePlacement with ObservationPlacement {}

/// Tells the next control observed for an element how private its last was.
final _nativePlacements = Expando<_NativePlacement>();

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
      resolveRecord: () => node
          .closest('[data-agent-record]')
          ?.getAttribute('data-agent-record'),
      offLimits: metadata.offLimits,
      resolveOffLimits: () => observationOffLimits(node),
      placement: _nativePlacements[node] ??= _NativePlacement(),
      hidden: () => hidden || nativeAccessibleName(node).isEmpty,
      secret: metadata.secret,
      resolveSecret: () => sensitiveObservationInput(node),
      resolvePlaceholder: metadata.kind == _NativeKind.text
          ? () => node.getAttribute('placeholder')
          : null,
      // A mark can come and go on any element around it.
      resolveConfirm: () => agentConfirm(node),
      // A person can't write in a text input behind a modal.
      inert: metadata.kind == _NativeKind.text
          ? () => DialogLayer.covers(node)
          : null,
      stepConfirms: (_) => replacedConfirms(),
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
    if (kind == null || node.tagName == 'A' && !node.hasAttribute('href')) {
      return null;
    }
    final name = nativeAccessibleName(node);
    if (name.isEmpty) return null;
    return (
      kind: kind,
      name: name,
      secret: sensitiveObservationInput(node),
      offLimits: observationOffLimits(node),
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
      observationOffLimits(node) ||
      composedClosest(node, '[inert], [hidden], [aria-hidden=true]') != null ||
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

  static bool isPrivate(web.HTMLOptionElement option) =>
      option.closest('[data-agent-hidden], [data-agent-secret]') != null;

  /// The options an agent can read and pick.
  Iterable<web.HTMLOptionElement> get shownOptions =>
      selectOptions.where((option) => !isPrivate(option));

  Iterable<AgentItem> options() {
    final region = agentConfirm(node);
    return shownOptions.map(
      (option) => AgentItem(
        option.value,
        option.label,
        disabled: option.matches(':disabled'),
        confirm: agentChoiceConfirm(option, region),
      ),
    );
  }

  /// The marks on what a choice here takes out beside the options it lists:
  /// the other radio of its group, or a private option.
  Iterable<String?> replacedConfirms() sync* {
    if (metadata.kind == _NativeKind.select && !select.multiple) {
      for (final option in selectOptions) {
        if (option.selected && isPrivate(option)) yield agentConfirm(option);
      }
    }
    if (metadata.kind != _NativeKind.radio) return;
    final radio = node as web.HTMLInputElement;
    if (radio.checked || radio.name.isEmpty) return;
    final tree = radio.getRootNode();
    final radios = tree.isA<web.ShadowRoot>()
        ? (tree as web.ShadowRoot).querySelectorAll('input[type=radio]')
        : web.document.querySelectorAll('input[type=radio]');
    for (var index = 0; index < radios.length; index++) {
      final other = radios.item(index) as web.HTMLInputElement;
      if (other.checked &&
          other.name == radio.name &&
          other.form == radio.form) {
        yield agentConfirm(other);
      }
    }
  }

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
              shownOptions.where((o) => o.selected).map((o) => o.value),
            )
          : selectOptions.any((o) => o.selected && isPrivate(o))
          ? '[redacted]'
          : select.value,
  };

  bool matches(Object? expected) {
    final current = read();
    if (current is List && expected is List) {
      return current.length == expected.length &&
          current.every(expected.contains);
    }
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
          if (value is! bool || metadata.kind == _NativeKind.radio && !value) {
            return false;
          }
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
          final active = {
            for (final option in shownOptions)
              if (!option.matches(':disabled')) option.value: option,
          };
          if (select.multiple) {
            if (value is! List ||
                !value.every(active.containsKey) ||
                value.toSet().length != value.length) {
              return false;
            }
            for (final option in shownOptions) {
              option.selected = value.contains(option.value);
            }
          } else {
            final option = active[value];
            if (option == null) return false;
            option.selected = true;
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
