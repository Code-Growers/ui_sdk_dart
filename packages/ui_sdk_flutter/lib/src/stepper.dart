import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';
import 'primitive.dart';

class SdkStepper extends StatefulWidget {
  const SdkStepper({
    super.key,
    required this.controller,
    required this.label,
    this.panelBuilder,
    this.stepBuilder,
    this.keepMounted = false,
    this.previousLabel = 'Back',
    this.nextLabel = 'Next',
  });
  final StepperController controller;
  final String label, previousLabel, nextLabel;
  final bool keepMounted;
  final Widget Function(StepperItem)? panelBuilder;
  final Widget Function(StepperItem, StepperItemState)? stepBuilder;
  @override
  State<SdkStepper> createState() => _StepperState();
}

class _StepperState extends State<SdkStepper> {
  final nodes = <String, FocusNode>{};
  StepperController get controller => widget.controller;
  @override
  void dispose() {
    for (final node in nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  KeyEventResult handleKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent ||
        HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final from = nodes.entries.where((e) => e.value.hasFocus).firstOrNull?.key;
    if (from == null) return KeyEventResult.ignored;
    final key = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight => 'ArrowRight',
      LogicalKeyboardKey.arrowLeft => 'ArrowLeft',
      LogicalKeyboardKey.arrowDown => 'ArrowDown',
      LogicalKeyboardKey.arrowUp => 'ArrowUp',
      LogicalKeyboardKey.home => 'Home',
      LogicalKeyboardKey.end => 'End',
      _ => '',
    };
    final target = controller.focusTarget(
      from,
      key,
      rtl: Directionality.of(context) == TextDirection.rtl,
    );
    if (target == null) return KeyEventResult.ignored;
    nodes[target]?.requestFocus();
    return KeyEventResult.handled;
  }

  Widget step(StepperItem item, StepperItemState state) {
    final key = item.value;
    final node = nodes.putIfAbsent(key, () {
      final node = FocusNode();
      node.addListener(() {
        if (node.hasFocus) {
          controller.focused(key);
        } else if (controller.tabStop == key) {
          controller.focused(null);
        }
      });
      return node;
    });
    return Semantics(
      key: ValueKey(key),
      container: true,
      role: SemanticsRole.listItem,
      child: FocusTraversalGroup(
        descendantsAreTraversable: controller.tabStop == key,
        child: SdkActionControl(
          button: true,
          label: item.title,
          hint: item.description,
          selected: state.status == StepperStatus.current,
          focusableWhenDisabled: true,
          focusNode: node,
          activate: state.disabled
              ? null
              : () {
                  node.requestFocus();
                  state.press();
                },
          child: ExcludeSemantics(
            child:
                widget.stepBuilder?.call(item, state) ??
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          fontWeight: state.status == StepperStatus.current
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                      if (item.description case final text?) Text(text),
                    ],
                  ),
                ),
          ),
        ),
      ),
    );
  }

  Widget action(String label, StepperButtonState state) => SdkActionControl(
    button: true,
    focusableWhenDisabled: true,
    activate: state.disabled ? null : state.press,
    child: Padding(padding: const EdgeInsets.all(8), child: Text(label)),
  );

  @override
  Widget build(BuildContext context) => SdkPrimitive(
    definition: stepperPrimitive,
    observationLabel: widget.label,
    options: SdkStepperOptions(
      controller: controller,
      onFocus: (key) => nodes[key]?.requestFocus(),
    ),
    builder: (instance) {
      final keys = controller.items.map((item) => item.value).toSet();
      for (final key in nodes.keys.toSet().difference(keys)) {
        nodes.remove(key)?.dispose();
      }
      return Semantics(
        container: true,
        label: widget.label,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              container: true,
              role: SemanticsRole.list,
              child: Focus(
                skipTraversal: true,
                canRequestFocus: false,
                onKeyEvent: handleKey,
                child: Wrap(
                  direction:
                      controller.orientation == StepperOrientation.vertical
                      ? Axis.vertical
                      : Axis.horizontal,
                  children: [
                    for (final item in controller.items)
                      step(item, instance.parts.trigger.resolve(item.value)),
                  ],
                ),
              ),
            ),
            if (widget.panelBuilder case final buildPanel?)
              for (final item in controller.items)
                if (widget.keepMounted || controller.current == item.value)
                  Visibility(
                    key: ValueKey(item.value),
                    visible: controller.current == item.value,
                    maintainState: widget.keepMounted,
                    child: Semantics(
                      container: true,
                      label: item.title,
                      child: buildPanel(item),
                    ),
                  ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                action(
                  widget.previousLabel,
                  instance.parts.previous.resolve(null),
                ),
                action(widget.nextLabel, instance.parts.next.resolve(null)),
              ],
            ),
          ],
        ),
      );
    },
  );
}
