import 'control.dart' show withActivationSource, activationSource;
import 'field.dart' show SdkFieldSet;
import 'primitive.dart' show SdkObservationScope;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

class SdkToggleGroup extends StatefulWidget {
  const SdkToggleGroup({
    super.key,
    required this.label,
    required this.controller,
    this.builder,
  });
  final String label;
  final ToggleGroupController controller;
  final Widget Function(ToggleItem, bool)? builder;
  @override
  State<SdkToggleGroup> createState() => _Group();
}

class _Group extends State<SdkToggleGroup> {
  final observation = ValueObservationBinding<List<String>>();
  ToggleGroupController get c => widget.controller;
  final nodes = <String, FocusNode>{};
  int request = 0;
  bool fieldsetDisabled = false;
  late void Function() releaseForm;

  void attach() {
    releaseForm = c.bindFormDisabled(() => fieldsetDisabled);
    request = c.roving.focusRequest;
    c.addListener(update);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    fieldsetDisabled = SdkFieldSet.disabledOf(context);
  }

  void update() {
    setState(() {});
    if (request != c.roving.focusRequest) {
      request = c.roving.focusRequest;
      nodes[c.active]?.requestFocus();
    }
  }

  @override
  void initState() {
    super.initState();
    attach();
  }

  @override
  void didUpdateWidget(SdkToggleGroup old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      releaseForm();
      attach();
      final ids = c.items.map((i) => i.value).toSet();
      for (final id in nodes.keys.where((i) => !ids.contains(i)).toList()) {
        nodes.remove(id)!.dispose();
      }
    }
  }

  @override
  void dispose() {
    releaseForm();
    observation.dispose();
    c.removeListener(update);
    for (final node in nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void press(ToggleItem item, ChangeSource source, [Object? event]) {
    if (fieldsetDisabled || c.disabled || item.disabled) return;
    final node = nodes[item.value];
    if (node != null && node.canRequestFocus) {
      node.requestFocus();
      // Flutter applies focus on the next microtask. Change callbacks can
      // already query which item holds the group's tab stop.
      c.didFocus(item.value);
    }
    withActivationSource(source, () => c.press(item.value, event: event));
  }

  @override
  Widget build(BuildContext context) {
    c.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      label: widget.label,
      inheritedDisabled: () => fieldsetDisabled,
    );
    return Semantics(
      container: true,
      label: widget.label,
      explicitChildNodes: true,
      child: Flex(
        mainAxisSize: MainAxisSize.min,
        direction: c.roving.vertical ? Axis.vertical : Axis.horizontal,
        children: [
          for (final item in c.items)
            Semantics(
              button: true,
              toggled: c.pressed(item.value),
              onTap: fieldsetDisabled || c.disabled || item.disabled
                  ? null
                  : () => press(item, ChangeSource.virtual),
              enabled: !fieldsetDisabled && !c.disabled && !item.disabled,
              child: Focus(
                focusNode: nodes.putIfAbsent(item.value, FocusNode.new),
                skipTraversal: c.active != item.value,
                onFocusChange: (f) {
                  if (f) c.didFocus(item.value);
                },
                onKeyEvent: (_, e) {
                  if (e is KeyUpEvent) return KeyEventResult.ignored;
                  if (e.logicalKey == LogicalKeyboardKey.space ||
                      e.logicalKey == LogicalKeyboardKey.enter) {
                    if (e is KeyDownEvent)
                      press(item, ChangeSource.keyboard, e);
                    return KeyEventResult.handled;
                  }
                  final key = {
                    LogicalKeyboardKey.arrowUp: 'ArrowUp',
                    LogicalKeyboardKey.arrowDown: 'ArrowDown',
                    LogicalKeyboardKey.arrowRight: 'ArrowRight',
                    LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
                    LogicalKeyboardKey.home: 'Home',
                    LogicalKeyboardKey.end: 'End',
                  }[e.logicalKey];
                  final kb = HardwareKeyboard.instance;
                  return key != null &&
                          c.roving.key(
                            item.value,
                            key,
                            rtl:
                                Directionality.of(context) == TextDirection.rtl,
                            modified:
                                kb.isShiftPressed ||
                                kb.isMetaPressed ||
                                kb.isControlPressed ||
                                kb.isAltPressed,
                          )
                      ? KeyEventResult.handled
                      : KeyEventResult.ignored;
                },
                child: GestureDetector(
                  excludeFromSemantics: true,
                  onTapUp: fieldsetDisabled || c.disabled || item.disabled
                      ? null
                      : (details) => press(
                          item,
                          activationSource(details.kind),
                          details,
                        ),
                  child:
                      widget.builder?.call(item, c.pressed(item.value)) ??
                      Text(item.label),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
