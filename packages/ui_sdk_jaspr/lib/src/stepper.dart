import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_part.dart';
import 'input_source.dart';
import 'primitive.dart';

class SdkStepper extends StatelessComponent {
  const SdkStepper({
    super.key,
    required this.id,
    required this.controller,
    required this.label,
    this.panelBuilder,
    this.keepMounted = false,
    this.previousLabel = 'Back',
    this.nextLabel = 'Next',
  });
  final String id, label, previousLabel, nextLabel;
  final StepperController controller;
  final Component Function(StepperItem)? panelBuilder;
  final bool keepMounted;

  String partId(String part, String value) =>
      '$id-$part-${Uri.encodeComponent(value)}';

  Component step(StepperItem item, int index) {
    final key = item.value;
    final disabled = !controller.reachable(key);
    final current = controller.current == key;
    Map<String, String> attrs(String slot) => {
      'data-slot': 'stepper-$slot',
      'data-orientation': controller.orientation.name,
      'data-${controller.status(key).name}': '',
      if (disabled) 'data-disabled': '',
    };
    return Component.element(
      tag: 'li',
      key: ValueKey(key),
      attributes: attrs('item'),
      children: [
        Component.element(
          tag: 'button',
          attributes: {
            ...attrs('trigger'),
            'type': 'button',
            'id': partId('trigger', key),
            'tabindex': controller.tabStop == key ? '0' : '-1',
            'aria-labelledby': partId('title', key),
            if (item.description != null)
              'aria-describedby': partId('description', key),
            if (current) 'aria-current': 'step',
            if (disabled) 'aria-disabled': 'true',
          },
          events: {
            'focus': (_) => controller.focused(key),
            'blur': (_) {
              if (controller.tabStop == key) controller.focused(null);
            },
            'click': (e) {
              if (!controller.reachable(key)) return;
              (e.currentTarget as web.HTMLElement).focus(
                web.FocusOptions(preventScroll: true),
              );
              InputSource.run(
                e,
                () => controller.setValue(key, reason: StepperReason.itemPress),
              );
            },
            'keydown': (e) {
              final event = e as web.KeyboardEvent;
              if (event.defaultPrevented ||
                  event.altKey ||
                  event.ctrlKey ||
                  event.metaKey) {
                return;
              }
              final node = event.currentTarget as web.HTMLElement;
              final target = controller.focusTarget(
                key,
                event.key,
                rtl: web.window.getComputedStyle(node).direction == 'rtl',
              );
              if (target == null) return;
              event.preventDefault();
              (node.ownerDocument?.getElementById(
                partId('trigger', target),
              ) as web.HTMLElement?)?.focus();
            },
          },
          children: [
            Component.element(
              tag: 'span',
              attributes: {...attrs('indicator'), 'aria-hidden': 'true'},
              children: [Component.text('${index + 1}')],
            ),
            Component.element(
              tag: 'span',
              attributes: {...attrs('title'), 'id': partId('title', key)},
              children: [Component.text(item.title)],
            ),
            if (item.description case final text?)
              Component.element(
                tag: 'span',
                attributes: {
                  ...attrs('description'),
                  'id': partId('description', key),
                },
                children: [Component.text(text)],
              ),
          ],
        ),
        if (index + 1 < controller.items.length)
          Component.element(
            tag: 'span',
            attributes: {...attrs('separator'), 'aria-hidden': 'true'},
            children: const [],
          ),
      ],
    );
  }

  Component action(bool next, StepperButtonState state) => Component.element(
    tag: 'button',
    attributes: {
      'type': 'button',
      'data-slot': next ? 'stepper-next' : 'stepper-previous',
      if (state.disabled) ...{'aria-disabled': 'true', 'data-disabled': ''},
    },
    events: {'click': (e) => InputSource.run(e, state.press)},
    children: [Component.text(next ? nextLabel : previousLabel)],
  );

  @override
  Component build(BuildContext context) => SdkPrimitive(
    definition: stepperPrimitive,
    observationLabel: label,
    options: SdkStepperOptions(
      controller: controller,
      onFocus: (key) => (web.document.getElementById(
        partId('trigger', key),
      ) as web.HTMLElement?)?.focus(),
    ),
    builder: (instance) {
      final orientation = controller.orientation.name;
      return Component.element(
        tag: 'div',
        attributes: {
          'id': id,
          'role': 'group',
          'aria-label': label,
          'data-slot': 'stepper-root',
          'data-orientation': orientation,
        },
        children: [
          Component.element(
            tag: 'ol',
            attributes: {
              'role': 'list',
              'data-slot': 'stepper-list',
              'data-orientation': orientation,
            },
            children: [
              for (final (index, item) in controller.items.indexed)
                step(item, index),
            ],
          ),
          if (panelBuilder case final buildPanel?)
            for (final item in controller.items)
              if (keepMounted || controller.current == item.value)
                SdkDomPart(
                  key: ValueKey(item.value),
                  slot: 'panel',
                  dataSlot: 'stepper-panel',
                  tag: 'div',
                  id: partId('panel', item.value),
                  attributes: {
                    'role': 'group',
                    'aria-labelledby': partId('title', item.value),
                    'data-orientation': orientation,
                    if (controller.current != item.value) 'hidden': '',
                  },
                  children: [buildPanel(item)],
                ),
          action(false, instance.parts.previous.resolve(null)),
          action(true, instance.parts.next.resolve(null)),
        ],
      );
    },
  );
}
