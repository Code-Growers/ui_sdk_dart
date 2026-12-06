import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';
import 'observation_choices.dart';
import 'field.dart';
import 'disclosure_panel.dart';
import 'controller_view.dart';

/// Stacked sections that expand and collapse, driven by an
/// [AccordionController] and observable by agents.
class SdkAccordion extends StatefulWidget {
  const SdkAccordion({
    super.key,
    required this.controller,
    required this.triggerBuilder,
    required this.panelBuilder,
    this.keepMounted = false,
    this.duration = Duration.zero,
    this.onItemChangeComplete,
    this.keepItemMounted,
    this.triggerDisabled,
    this.observationLabel,
    this.headingLevel = 3,
  });
  final AccordionController controller;
  final String? observationLabel;
  final Widget Function(String item, bool open) triggerBuilder;
  final Widget Function(String item) panelBuilder;
  final bool keepMounted;
  final int headingLevel;
  final bool Function(String)? keepItemMounted, triggerDisabled;
  final Duration duration;
  final void Function(String, bool)? onItemChangeComplete;
  @override
  State<SdkAccordion> createState() => _AccordionState();
}

class _AccordionState extends State<SdkAccordion> {
  final nodes = <String, FocusNode>{};
  AccordionController get controller => widget.controller;
  void focusItem(String value) => nodes[value]?.requestFocus();
  late void Function() releaseForm;
  bool fieldsetDisabled = false;
  void attachController() {
    controller.addFocusHandler(focusItem);
    releaseForm = controller.bindFormDisabled(() => fieldsetDisabled);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    fieldsetDisabled = SdkFieldSet.disabledOf(context);
  }

  @override
  void initState() {
    super.initState();
    attachController();
  }

  @override
  void didUpdateWidget(SdkAccordion old) {
    super.didUpdateWidget(old);
    if (old.controller != controller) {
      old.controller.removeFocusHandler(focusItem);
      releaseForm();
      attachController();
      for (final key in nodes.keys.toList()) {
        if (!controller.items.contains(key)) nodes.remove(key)!.dispose();
      }
    }
  }

  @override
  void dispose() {
    releaseForm();
    controller.removeFocusHandler(focusItem);
    for (final node in nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  Widget item(String value, bool disabled) {
    final open = controller.isOpen(value);
    return Column(
      key: ValueKey(value),
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          headingLevel: widget.headingLevel.clamp(1, 6),
          child: SdkActionControl(
            button: true,
            focusNode: nodes.putIfAbsent(value, FocusNode.new),
            expanded: open,
            focusableWhenDisabled: true,
            activateWithInput:
                !disabled &&
                    widget.triggerDisabled?.call(value) != true &&
                    controller.canToggle(value)
                ? (input) => controller.toggle(
                    value,
                    reason: AccordionReason.triggerPress,
                    event: input.event,
                  )
                : null,
            child: widget.triggerBuilder(value, open),
          ),
        ),
        DisclosurePanel(
          open: open,
          keepMounted:
              widget.keepItemMounted?.call(value) ?? widget.keepMounted,
          duration: widget.duration,
          focusTrigger: () => focusItem(value),
          onComplete: (open) {
            controller.settled(value, open);
            widget.onItemChangeComplete?.call(value, open);
          },
          builder: (_) => widget.panelBuilder(value),
        ),
      ],
    );
  }

  Iterable<AgentItem> observedSections() sync* {
    for (final value in controller.items) {
      final trigger = nodes[value]?.context;
      if (trigger == null || !trigger.mounted) continue;
      final label = mountedChoiceLabel(trigger);
      yield AgentItem(
        value,
        label.isEmpty ? value : label,
        disabled:
            controller.isDisabled(value) ||
            widget.triggerDisabled?.call(value) == true ||
            fieldsetDisabled,
      );
    }
  }

  @override
  Widget build(BuildContext context) => ControllerView<List<String>>(
    controller: controller,
    bindObservation: (binding, registry) => controller.bindObservation(
      binding,
      registry,
      choices: observedSections,
      locked: () => controller.disabled || fieldsetDisabled,
      label: widget.observationLabel,
    ),
    builder: () => Column(
      mainAxisSize: MainAxisSize.min,
      children: [for (final v in controller.items) item(v, fieldsetDisabled)],
    ),
  );
}
