import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';
import 'primitive.dart';
import 'choice_indicator.dart';
import 'dom_observation.dart'
    show
        agentChoiceConfirm,
        agentConfirm,
        observationRootName,
        nativeObservationSections,
        nativeAccessibleName,
        visibleObservationChoice,
        disabledObservationChoice;
import 'fieldset_state.dart';
import 'toolbar.dart' show JoinedToolbar, joinedToolbar, toolbarGroupDisabled;

import 'package:jaspr/dom.dart' as dom show label;
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'dart:async';

import 'package:universal_web/js_interop.dart';

class SdkRadioGroup<T extends Object> extends StatefulComponent {
  const SdkRadioGroup({
    super.key,
    required this.id,
    this.label = '',
    this.labelledBy,
    required this.controller,
    required this.itemBuilder,
    this.observationComponent = 'radio',
    this.itemLabel,
    this.onItemEnter,
    this.name,
    this.form,
    this.required = false,
    this.serialize,
    this.vertical,
    this.indicator,
    this.indicatorBuilder,
    this.keepIndicatorMounted = false,
    this.layoutBuilder,
    this.inputAttributes = const {},
  });
  final String id, label;
  final String? labelledBy;
  final String observationComponent;
  final RadioController<T> controller;
  final Component Function(T value, bool checked) itemBuilder;
  final String Function(T)? itemLabel, serialize;
  final void Function(T)? onItemEnter;
  final String? name, form;
  final bool required, keepIndicatorMounted;
  final bool? vertical;
  final Component? indicator;
  final Component Function(T value, bool checked)? indicatorBuilder;
  final Map<String, String> inputAttributes;
  final List<Component> Function(Component Function(T) radio)? layoutBuilder;
  @override
  State<SdkRadioGroup<T>> createState() => _RadioGroupState<T>();
}

class _RadioGroupState<T extends Object> extends State<SdkRadioGroup<T>>
    with FieldsetState<SdkRadioGroup<T>> {
  final root = GlobalNodeKey<web.HTMLElement>();
  @override
  web.HTMLElement? get fieldsetControl => root.currentNode;
  @override
  bool get useLegendName => component.labelledBy == null;

  final observation = ValueObservationBinding<T?>();

  JoinedToolbar? toolbar;
  bool toolbarDisabled = false;
  final joined = <String>{};

  String toolbarValue(T value) => 'sdk-segment:${itemId(value)}';

  void syncToolbar(BuildContext context) {
    final next = component.observationComponent == 'segmented-control'
        ? joinedToolbar(context)
        : null;
    final keep = identical(next, toolbar)
        ? controller.items.map(toolbarValue).toSet()
        : const <String>{};
    for (final value in joined.difference(keep)) {
      toolbar?.leave(value);
      joined.remove(value);
    }
    toolbar = next;
    toolbarDisabled =
        next != null && (next.disabled || toolbarGroupDisabled(context));
  }

  RadioController<T> get controller => component.controller;
  int request = 0;
  void refresh() {
    setState(() {});
    if (request == controller.focusRequest) return;
    request = controller.focusRequest;
    final stop = controller.tabStop;
    if (kIsWeb && !fieldsetDisabled && stop != null) {
      (web.document.getElementById(itemId(stop)) as web.HTMLElement?)?.focus();
    }
  }

  late final reset = ((web.Event event) {
    if (controller.items.isEmpty) return;
    final first = web.document.getElementById(
      itemId(controller.items.first),
    ) as web.HTMLInputElement?;
    if (first?.form != event.target) return;
    scheduleMicrotask(() {
      if (!mounted || event.defaultPrevented) return;
      controller.reset();
      for (final value in controller.items) {
        final input =
            web.document.getElementById(itemId(value)) as web.HTMLInputElement?;
        if (input != null) input.checked = controller.value == value;
      }
    });
  }).toJS;
  @override
  void initState() {
    super.initState();
    request = controller.focusRequest;
    if (rendersOnClient(context)) controller.addListener(refresh);
    if (kIsWeb) web.document.addEventListener('reset', reset, true.toJS);
  }

  @override
  void didUpdateComponent(SdkRadioGroup<T> old) {
    super.didUpdateComponent(old);
    if (old.controller != controller) {
      old.controller.removeListener(refresh);
      request = controller.focusRequest;
      if (rendersOnClient(context)) controller.addListener(refresh);
    }
  }

  @override
  void dispose() {
    for (final value in joined) {
      toolbar?.leave(value);
    }
    observation.dispose();
    controller.removeListener(refresh);
    if (kIsWeb) web.document.removeEventListener('reset', reset, true.toJS);
    super.dispose();
  }

  T? focusedItem;
  String itemId(T item) =>
      '${component.id}-radio-${controller.items.indexOf(item)}';
  Iterable<MapEntry<T, AgentItem>> observedChoices() sync* {
    if (!kIsWeb) {
      for (final value in controller.items) {
        final key = component.serialize?.call(value) ?? value.toString();
        yield MapEntry(
          value,
          AgentItem(
            key,
            component.itemLabel?.call(value) ?? key,
            disabled: !controller.enabled(value) || fieldsetDisabled,
          ),
        );
      }
      return;
    }
    final group = root.currentNode;
    if (group == null) return;
    final values = {
      for (final (index, value) in controller.items.indexed)
        '${component.id}-radio-$index': value,
    };
    final region = agentConfirm(group);
    final nodes = group.querySelectorAll('input[type=radio]');
    for (var index = 0; index < nodes.length; index++) {
      final node = nodes.item(index) as web.HTMLInputElement;
      if (node.closest('[role=radiogroup]') != group ||
          !visibleObservationChoice(node)) {
        continue;
      }
      final value = values.remove(node.id);
      if (value == null) continue;
      final label = nativeAccessibleName(node);
      yield MapEntry(
        value,
        AgentItem(
          node.value,
          label.isEmpty ? node.value : label,
          disabled:
              !controller.enabled(value) || disabledObservationChoice(node),
          confirm: agentChoiceConfirm(node.closest('label') ?? node, region),
        ),
      );
    }
  }

  Component item(T value) {
    final checked = controller.value == value;
    final disabled =
        !controller.enabled(value) || fieldsetDisabled || toolbarDisabled;
    final member = toolbar == null ? null : toolbarValue(value);
    if (member != null) {
      joined.add(member);
      toolbar!.join(
        member,
        ToolbarItem.button(
          member,
          component.itemLabel?.call(value) ?? value.toString(),
          disabled: disabled,
        ),
        () => (web.document.getElementById(itemId(value)) as web.HTMLElement?)
            ?.focus(),
      );
    }
    final radio = component.observationComponent == 'radio';
    return dom.label(
      attributes: {
        'for': itemId(value),
        if (component.vertical != null) 'data-slot': 'segmented-control-item',
        if (radio) 'data-slot': 'radio-root',
        if (disabled) 'data-disabled': '',
        if (controller.readOnly) 'data-readonly': '',
        if (checked) 'data-checked': '',
        if (!checked) 'data-unchecked': '',
      },
      events: {
        if (component.onItemEnter != null)
          'pointerenter': (event) {
            if ((event as web.PointerEvent).pointerType != 'touch') {
              component.onItemEnter!(value);
            }
          },
      },
      [
        input(
          id: itemId(value),
          type: InputType.radio,
          name: component.name,
          value: component.serialize?.call(value) ?? value.toString(),
          checked: checked,
          disabled: disabled,
          attributes: {
            ...component.inputAttributes,
            if (radio) 'data-slot': 'radio-input',
            if (component.form != null) 'form': component.form!,
            if (component.required) 'required': '',
            if (component.itemLabel != null)
              'aria-label': component.itemLabel!(value),
            if (member != null) 'data-toolbar-member': member,
            'tabindex': member == null
                ? ((focusedItem ?? controller.tabStop) == value ? '0' : '-1')
                : '${toolbar!.tabIndex(member, disabled)}',
          },
          events: {
            if (member != null)
              'focus': (_) => toolbar!.didFocus(member)
            else ...{
              'focus': (_) => setState(() => focusedItem = value),
              'blur': (_) {
                if (mounted && focusedItem == value) {
                  setState(() => focusedItem = null);
                }
              },
            },
            'click': (e) {
              final changed = controller.press(value);
              if (!changed || controller.value != value) {
                e.preventDefault();
                scheduleMicrotask(() {
                  if (!mounted) return;
                  for (final v in controller.items) {
                    final input = web.document.getElementById(
                      itemId(v),
                    ) as web.HTMLInputElement?;
                    if (input != null) input.checked = controller.value == v;
                  }
                });
              }
            },
            'keydown': (e) {
              // A keydown with no key, like the one autofill sends, isn't a key.
              if (!isKeyEvent(e)) return;
              final event = e as web.KeyboardEvent;
              if (event.altKey || event.defaultPrevented || event.isComposing) {
                return;
              }
              if (member != null) {
                if (toolbar!.key(member, event)) event.preventDefault();
                return;
              }
              final rtl =
                  web.window
                      .getComputedStyle(event.currentTarget as web.Element)
                      .direction ==
                  'rtl';
              final delta = switch (event.key) {
                'Home' || 'ArrowUp' => -1,
                'End' || 'ArrowDown' => 1,
                'ArrowLeft' => rtl ? 1 : -1,
                'ArrowRight' => rtl ? -1 : 1,
                _ => 0,
              };
              if (delta == 0) return;
              event.preventDefault();
              final next = controller.navigate(
                value,
                delta,
                boundary: event.key == 'Home' || event.key == 'End',
              );
              if (next != null) {
                (web.document.getElementById(itemId(next)) as web.HTMLElement?)
                    ?.focus();
              }
            },
          },
        ),
        if (component.indicatorBuilder case final builder?)
          ChoiceIndicator(
            slot: 'radio-indicator',
            checked: checked,
            child: checked || component.keepIndicatorMounted
                ? builder(value, checked)
                : null,
          ),
        component.itemBuilder(value, checked),
      ],
    );
  }

  @override
  Component build(BuildContext context) {
    syncToolbar(context);
    final m = component.controller;
    m.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      component: component.observationComponent,
      choices: observedChoices,
      locked: () =>
          m.disabled || m.readOnly || fieldsetDisabled || toolbarDisabled,
      label: component.label,
      resolveLabel: () =>
          observationRootName(root.currentNode, component.label),
      resolveSections: () => nativeObservationSections(root.currentNode),
    );
    return div(
      key: root,
      id: component.id,
      events: {'focusin': (_) => refreshLegendName()},
      attributes: {
        'role': 'radiogroup',
        if (component.observationComponent == 'radio')
          'data-slot': 'radio-group',
        ...nameAttributes(
          label: component.label.isEmpty ? null : component.label,
          labelledBy: component.labelledBy,
        ),
        if (component.vertical != null)
          'aria-orientation': component.vertical! ? 'vertical' : 'horizontal',
        if (component.vertical != null) 'data-slot': 'segmented-control-root',
        if (component.required) 'aria-required': 'true',
        if (controller.readOnly) 'aria-readonly': 'true',
        if (controller.disabled || fieldsetDisabled) 'aria-disabled': 'true',
      },
      [
        if (component.indicator != null) component.indicator!,
        if (component.layoutBuilder case final layout?)
          ...layout(item)
        else
          for (final value in controller.items) item(value),
      ],
    );
  }
}
