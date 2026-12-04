import 'dom_observation.dart'
    show
        observationRootName,
        nativeObservationSections,
        observationSecret,
        observationItemDisabled;
import 'fieldset_state.dart';
import 'input_source.dart';
import 'primitive.dart' show SdkObservationScope;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

class SdkToggleGroup extends StatefulComponent {
  const SdkToggleGroup({
    super.key,
    this.label = '',
    this.labelledBy,
    required this.id,
    required this.controller,
    this.builder,
  });
  final String id, label;
  final String? labelledBy;
  final ToggleGroupController controller;
  final Component Function(ToggleItem, bool)? builder;
  @override
  State<SdkToggleGroup> createState() => _Group();
}

class _Group extends State<SdkToggleGroup> with FieldsetState<SdkToggleGroup> {
  final root = GlobalNodeKey<web.HTMLElement>();
  @override
  web.HTMLElement? get fieldsetControl => root.currentNode;
  final observation = ValueObservationBinding<List<String>>();
  ToggleGroupController get c => component.controller;
  final input = InputSource();
  int request = 0;
  String id(String key) => '${component.id}-${Uri.encodeComponent(key)}';
  Iterable<({ToggleItem item, web.HTMLElement el})> renderedItems() sync* {
    final group = root.currentNode;
    if (group == null || !group.isConnected) return;
    final byId = {for (final item in c.items) id(item.value): item};
    final nodes = group.querySelectorAll('[data-slot=toggle]');
    for (var index = 0; index < nodes.length; index++) {
      final el = nodes.item(index) as web.HTMLElement;
      if (el.closest('[data-slot=toggle-group]') != group) continue;
      final item = byId.remove(el.id);
      if (item != null) yield (item: item, el: el);
    }
  }

  Iterable<String> itemOrder() =>
      renderedItems().map((entry) => entry.item.value);
  void Function()? releaseOrder, releaseForm;
  void attach() {
    if (kIsWeb) {
      releaseOrder = c.bindItemOrder(itemOrder);
      releaseForm = c.bindFormDisabled(() => fieldsetDisabled);
    }
    request = c.roving.focusRequest;
    c.addListener(update);
  }

  void update() {
    setState(() {});
    if (request != c.roving.focusRequest) {
      request = c.roving.focusRequest;
      if (kIsWeb) {
        final target = renderedItems()
            .where((entry) => entry.item.value == c.active)
            .firstOrNull;
        target?.el.focus();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) input.attach();
    attach();
  }

  @override
  void didUpdateComponent(SdkToggleGroup old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      releaseOrder?.call();
      releaseForm?.call();
      attach();
    }
  }

  @override
  void dispose() {
    if (kIsWeb) input.dispose();
    releaseOrder?.call();
    releaseForm?.call();
    observation.dispose();
    c.removeListener(update);
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    c.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      label: component.label,
      resolveLabel: () =>
          observationRootName(root.currentNode, component.label),
      resolveSections: () => nativeObservationSections(root.currentNode),
      inheritedDisabled: () => fieldsetDisabled,
      resolveSecret: () => observationSecret(root.currentNode),
      itemDisabled: (key) => observationItemDisabled(root.currentNode, id(key)),
    );
    final orientation = c.roving.vertical ? 'vertical' : 'horizontal';
    final disabled = c.disabled || fieldsetDisabled;
    return div(
      key: root,
      id: component.id,
      attributes: {
        'role': 'group',
        if (c.secret) 'data-agent-secret': '',
        if (component.label.isNotEmpty) 'aria-label': component.label,
        if (component.labelledBy case final ids?) 'aria-labelledby': ids,
        'data-slot': 'toggle-group',
        'data-orientation': orientation,
        if (disabled) 'data-disabled': '',
      },
      [
        for (final item in c.items)
          button(
            id: id(item.value),
            type: ButtonType.button,
            attributes: {
              'data-slot': 'toggle',
              'data-orientation': orientation,
              'aria-pressed': c.pressed(item.value).toString(),
              'tabindex': c.active == item.value ? '0' : '-1',
              if (c.pressed(item.value)) 'data-pressed': '',
              if (disabled || item.disabled) ...{
                'aria-disabled': 'true',
                'data-disabled': '',
              },
            },
            events: {
              'click': (event) {
                if (c.disabled || fieldsetDisabled || item.disabled) {
                  event.preventDefault();
                  return;
                }
                final button = event.currentTarget as web.HTMLElement;
                if (!button.matches(':focus')) {
                  button.focus(web.FocusOptions(preventScroll: true));
                }
                InputSource.run(event, () => c.press(item.value, event: event));
              },
              'focus': (_) => c.didFocus(item.value),
              'keydown': (event) {
                final e = event as web.KeyboardEvent;
                if (c.roving.key(
                  item.value,
                  e.key,
                  renderedOrder: itemOrder(),
                  rtl:
                      web.window
                          .getComputedStyle(e.currentTarget as web.Element)
                          .direction ==
                      'rtl',
                  modified: e.shiftKey || e.ctrlKey || e.metaKey || e.altKey,
                ))
                  e.preventDefault();
              },
            },
            [
              component.builder?.call(item, c.pressed(item.value)) ??
                  .text(item.label),
            ],
          ),
      ],
    );
  }
}
