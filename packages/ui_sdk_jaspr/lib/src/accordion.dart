import 'dom_observation.dart'
    show
        observationRootName,
        nativeObservationSections,
        nativeAccessibleName,
        visibleObservationChoice,
        disabledObservationChoice;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';
import 'dom_tree.dart' show elementInTree;
import 'fieldset_state.dart';
import 'input_source.dart';

import 'package:universal_web/web.dart' as web;

import 'disclosure_panel.dart';
import 'disclosure_trigger.dart';

class SdkAccordion extends StatefulComponent {
  const SdkAccordion({
    super.key,
    required this.id,
    required this.controller,
    this.triggerTag,
    this.triggerAttributes,
    required this.triggerBuilder,
    required this.panelBuilder,
    this.keepMounted = false,
    this.onItemChangeComplete,
    this.keepItemMounted,
    this.triggerDisabled,
    this.observationLabel,
    this.labelledBy,
    this.hiddenUntilFound = false,
    this.findItemInPage,
    this.headingLevel = 3,
  });
  final String id;
  final String Function(String item)? triggerTag;
  final Map<String, String> Function(String item)? triggerAttributes;
  final bool Function(String)? findItemInPage;
  final AccordionController controller;
  final String? observationLabel, labelledBy;
  final Component Function(String item, bool open) triggerBuilder;
  final Component Function(String item) panelBuilder;
  final bool keepMounted, hiddenUntilFound;
  final int headingLevel;
  final bool Function(String)? keepItemMounted, triggerDisabled;
  final void Function(String, bool)? onItemChangeComplete;
  @override
  State<SdkAccordion> createState() => _AccordionState();
}

class _AccordionState extends State<SdkAccordion>
    with FieldsetState<SdkAccordion> {
  final node = GlobalNodeKey<web.HTMLElement>();
  @override
  web.HTMLElement? get fieldsetControl => node.currentNode;
  final input = InputSource();
  AccordionController get controller => component.controller;
  void focusItem(String value, {bool preventScroll = false}) {
    if (!kIsWeb) return;
    final root = node.currentNode;
    if (root == null) return;
    (elementInTree(
      root,
      '${component.id}-${Uri.encodeComponent(value)}-trigger',
    ) as web.HTMLElement?)?.focus(
      web.FocusOptions(preventScroll: preventScroll),
    );
  }

  void Function()? releaseForm;
  void attachController() {
    controller.addFocusHandler(focusItem, itemOrder: kIsWeb ? itemOrder : null);
    if (kIsWeb)
      releaseForm = controller.bindFormDisabled(() => fieldsetDisabled);
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) input.attach();
    attachController();
  }

  @override
  void didUpdateComponent(SdkAccordion old) {
    super.didUpdateComponent(old);
    if (old.controller != controller) {
      old.controller.removeFocusHandler(focusItem);
      releaseForm?.call();
      attachController();
    }
  }

  @override
  void dispose() {
    releaseForm?.call();
    controller.removeFocusHandler(focusItem);
    if (kIsWeb) input.dispose();
    super.dispose();
  }

  Component item(String value) {
    final open = controller.isOpen(value);
    final stem = '${component.id}-${Uri.encodeComponent(value)}';
    final keepMounted =
        component.keepItemMounted?.call(value) ?? component.keepMounted;
    final find =
        component.findItemInPage?.call(value) ?? component.hiddenUntilFound;
    final disabled = fieldsetDisabled || controller.isDisabled(value);
    final triggerDisabled =
        disabled || component.triggerDisabled?.call(value) == true;
    final state = {
      if (open) 'data-open': '' else 'data-closed': '',
      if (disabled) 'data-disabled': '',
    };
    return div(
      key: ValueKey(value),
      attributes: {...state, 'data-slot': 'accordion-item'},
      [
        DisclosurePanel(
          id: '$stem-panel',
          slot: 'accordion-panel',
          animateOnToggle: true,
          open: open,
          opening: controller.opening(value),
          keepMounted: keepMounted,
          hiddenUntilFound: find,
          attributes: {
            ...state,
            'role': 'region',
            'aria-labelledby': '$stem-trigger',
          },
          focusTrigger: () => focusItem(value, preventScroll: true),
          onReveal: (event) => InputSource.run(
            event,
            () => controller.open(
              value,
              reason: AccordionReason.findInPage,
              event: event,
            ),
          ),
          onComplete: (open) {
            controller.settled(value, open);
            component.onItemChangeComplete?.call(value, open);
          },
          triggerBuilder: (present) => div(
            attributes: {
              ...state,
              'data-slot': 'accordion-header',
              'role': 'heading',
              'aria-level': '${component.headingLevel.clamp(1, 6)}',
            },
            [
              disclosureTrigger(
                id: '$stem-trigger',
                tag: component.triggerTag?.call(value) ?? 'button',
                disabled: triggerDisabled,
                attributes: {
                  ...?component.triggerAttributes?.call(value),
                  ...state,
                  'data-slot': 'accordion-trigger',
                  if (triggerDisabled) 'data-disabled': '',
                  'aria-expanded': '$open',
                  if (present) 'aria-controls': '$stem-panel',
                  if (triggerDisabled || !controller.canToggle(value))
                    'aria-disabled': 'true',
                },
                press: (event) => controller.toggle(
                  value,
                  reason: AccordionReason.triggerPress,
                  event: event,
                ),
                child: component.triggerBuilder(value, open),
              ),
            ],
          ),
          builder: () => component.panelBuilder(value),
        ),
      ],
    );
  }

  Iterable<(String, web.HTMLElement)> triggersInOrder() sync* {
    final root = node.currentNode;
    if (root == null) return;
    final values = {
      for (final value in controller.items)
        '${component.id}-${Uri.encodeComponent(value)}-trigger': value,
    };
    final nodes = root.querySelectorAll('[data-slot=accordion-trigger]');
    for (var index = 0; index < nodes.length; index++) {
      final trigger = nodes.item(index) as web.HTMLElement;
      if (trigger.closest('[data-slot=accordion-root]') != root) continue;
      final value = values.remove(trigger.id);
      if (value != null) yield (value, trigger);
    }
  }

  Iterable<String> itemOrder() => triggersInOrder().map((entry) => entry.$1);

  Iterable<AgentItem> observedSections() sync* {
    if (!kIsWeb) {
      for (final value in controller.items) {
        yield AgentItem(
          value,
          value,
          disabled:
              controller.isDisabled(value) ||
              component.triggerDisabled?.call(value) == true,
        );
      }
      return;
    }
    for (final (value, trigger) in triggersInOrder()) {
      if (!visibleObservationChoice(trigger)) continue;
      final label = nativeAccessibleName(trigger);
      yield AgentItem(
        value,
        label.isEmpty ? value : label,
        disabled:
            controller.isDisabled(value) ||
            trigger.hasAttribute('data-disabled') ||
            trigger.matches(':disabled') ||
            controller.canToggle(value) && disabledObservationChoice(trigger),
      );
    }
  }

  @override
  Component build(BuildContext context) => ControllerView<List<String>>(
    controller: controller,
    bindObservation: (binding, registry) => controller.bindObservation(
      binding,
      registry,
      choices: observedSections,
      locked: () => controller.disabled || fieldsetDisabled,
      label: component.observationLabel,
      resolveLabel: () =>
          observationRootName(node.currentNode, null) ??
          component.observationLabel,
      resolveSections: () => nativeObservationSections(node.currentNode),
    ),
    builder: () => div(
      key: node,
      id: component.id,
      attributes: {
        'data-slot': 'accordion-root',
        if (component.labelledBy case final ids?) 'aria-labelledby': ids,
        if (fieldsetDisabled || controller.disabled) 'data-disabled': '',
      },
      [for (final v in controller.items) item(v)],
    ),
  );
}
