import 'grouped_toggle_control.dart';
import 'field.dart' show SdkFieldSet;
import 'primitive.dart' show SdkObservationScope;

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
            GroupedToggleControl(
              node: nodes.putIfAbsent(item.value, FocusNode.new),
              tabStop: c.active == item.value,
              pressed: c.pressed(item.value),
              disabled: fieldsetDisabled || c.disabled || item.disabled,
              didFocus: () => c.didFocus(item.value),
              move: (key, {rtl = false, modified = false}) =>
                  c.roving.key(item.value, key, rtl: rtl, modified: modified),
              activate: (event) => c.press(item.value, event: event),
              child:
                  widget.builder?.call(item, c.pressed(item.value)) ??
                  Text(item.label),
            ),
        ],
      ),
    );
  }
}
