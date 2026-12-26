import 'input_event.dart' show isKeyEvent;

import 'dom_observation.dart'
    show
        observationRootName,
        nativeObservationSections,
        observationSecret,
        observationItemDisabled;
import 'observation_names.dart' show agentInnerConfirms;
import 'client_render.dart';
import 'fieldset_state.dart';
import 'input_source.dart';
import 'primitive.dart' show SdkObservationScope;
import 'toolbar.dart' show JoinedToolbar, joinedToolbar, toolbarGroupDisabled;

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
  static var _groups = 0;
  // Toolbar stops for this group's buttons, distinct from other groups'.
  final toolbarPrefix = 'ui-toggle-group-${++_groups}';
  String toolbarValue(String key) =>
      '$toolbarPrefix-${Uri.encodeComponent(key)}';
  JoinedToolbar? toolbar;
  final joined = <String>{};

  void leaveToolbar(Iterable<String> values) {
    for (final value in values.toList()) {
      toolbar?.leave(value);
      joined.remove(value);
    }
  }

  void focusItem(String key) => renderedItems()
      .where((entry) => entry.item.value == key)
      .firstOrNull
      ?.el
      .focus();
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
    if (rendersOnClient(context)) c.addListener(update);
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
        // Like the toolbar's own focus requests, do not wait for the event.
        if (target != null) toolbar?.didFocus(toolbarValue(c.active!));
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
    leaveToolbar(joined);
    if (kIsWeb) input.dispose();
    releaseOrder?.call();
    releaseForm?.call();
    observation.dispose();
    c.removeListener(update);
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final toolbar = joinedToolbar(context);
    final toolbarDisabled =
        toolbar != null && (toolbar.disabled || toolbarGroupDisabled(context));
    c.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      label: component.label,
      resolveLabel: () =>
          observationRootName(root.currentNode, component.label),
      resolveSections: () => nativeObservationSections(root.currentNode),
      inheritedDisabled: () => fieldsetDisabled || toolbarDisabled,
      resolveSecret: () => observationSecret(root.currentNode),
      itemDisabled: (key) => observationItemDisabled(root.currentNode, id(key)),
      itemConfirm: (key) {
        final toggle = renderedItems()
            .where((entry) => entry.item.value == key)
            .firstOrNull;
        final marks = toggle == null
            ? const <String>{}
            : agentInnerConfirms(toggle.el);
        return marks.isEmpty ? null : marks.join('; ');
      },
    );
    final orientation = c.roving.vertical ? 'vertical' : 'horizontal';
    if (!identical(toolbar, this.toolbar)) {
      leaveToolbar(joined);
      this.toolbar = toolbar;
    }
    leaveToolbar(
      joined.difference({
        if (toolbar != null)
          for (final item in c.items) toolbarValue(item.value),
      }),
    );
    final disabled = c.disabled || fieldsetDisabled || toolbarDisabled;
    String? join(ToggleItem item) {
      if (toolbar == null) return null;
      final value = toolbarValue(item.value);
      joined.add(value);
      toolbar.join(
        value,
        ToolbarItem.button(
          value,
          item.label,
          disabled: disabled || item.disabled,
        ),
        () => focusItem(item.value),
      );
      return value;
    }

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
          for (final member in [join(item)])
            button(
              id: id(item.value),
              type: ButtonType.button,
              attributes: {
                'data-slot': 'toggle',
                'data-orientation': orientation,
                'aria-pressed': c.pressed(item.value).toString(),
                if (member != null) 'data-toolbar-member': member,
                'tabindex': member != null
                    ? '${toolbar!.tabIndex(member, disabled || item.disabled)}'
                    : c.active == item.value
                    ? '0'
                    : '-1',
                if (c.pressed(item.value)) 'data-pressed': '',
                if (disabled || item.disabled) ...{
                  'aria-disabled': 'true',
                  'data-disabled': '',
                },
              },
              events: {
                'click': (event) {
                  if (disabled || item.disabled) {
                    event.preventDefault();
                    return;
                  }
                  final button = event.currentTarget as web.HTMLElement;
                  if (!button.matches(':focus')) {
                    button.focus(web.FocusOptions(preventScroll: true));
                  }
                  // The focus event does not fire while the window is inactive.
                  if (member != null) {
                    c.didFocus(item.value);
                    toolbar!.didFocus(member);
                  }
                  InputSource.run(
                    event,
                    () => c.press(item.value, event: event),
                  );
                },
                'focus': (_) {
                  c.didFocus(item.value);
                  if (member != null) toolbar!.didFocus(member);
                },
                'keydown': (event) {
                  // A keydown with no key, like the one autofill sends, isn't a key.
                  if (!isKeyEvent(event)) return;
                  final e = event as web.KeyboardEvent;
                  if (member != null) {
                    if (toolbar!.key(member, e)) e.preventDefault();
                    return;
                  }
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
                  )) {
                    e.preventDefault();
                  }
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
