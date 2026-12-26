import 'grouped_toggle_control.dart';
import 'field.dart' show SdkFieldSet;
import 'primitive.dart' show SdkObservationScope;
import 'toolbar.dart'
    show
        JoinedToolbar,
        JoinedToolbarMember,
        joinedToolbar,
        toolbarGroupDisabled;

import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Toggle buttons where one or several can be pressed at a time.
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
      final node = nodes[c.active];
      node?.requestFocus();
      // Like the toolbar's own focus requests, do not wait for the event.
      if (node != null && c.active != null) {
        toolbar?.didFocus(toolbarValue(c.active!));
      }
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
    leaveToolbar(joined);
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
    final toolbar = joinedToolbar(context);
    final groupDisabled = toolbar != null && toolbarGroupDisabled(context);
    c.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      label: widget.label,
      inheritedDisabled: () =>
          fieldsetDisabled ||
          toolbar != null && (toolbar.disabled || groupDisabled),
    );
    if (!identical(toolbar, this.toolbar)) {
      leaveToolbar(joined);
      this.toolbar = toolbar;
    }
    final current = {
      if (toolbar != null)
        for (final item in c.items) toolbarValue(item.value),
    };
    leaveToolbar(joined.difference(current));
    Widget control(ToggleItem item) {
      final node = nodes.putIfAbsent(item.value, FocusNode.new);
      final disabled =
          fieldsetDisabled ||
          c.disabled ||
          item.disabled ||
          toolbar != null && (toolbar.disabled || groupDisabled);
      if (toolbar == null) {
        return GroupedToggleControl(
          node: node,
          tabStop: c.active == item.value,
          pressed: c.pressed(item.value),
          disabled: disabled,
          didFocus: () => c.didFocus(item.value),
          move: (key, {rtl = false, modified = false}) =>
              c.roving.key(item.value, key, rtl: rtl, modified: modified),
          activate: (event) => c.press(item.value, event: event),
          child:
              widget.builder?.call(item, c.pressed(item.value)) ??
              Text(item.label),
        );
      }
      final value = toolbarValue(item.value);
      joined.add(value);
      final member = ToolbarItem.button(value, item.label, disabled: disabled);
      toolbar.join(value, member, node.requestFocus);
      return JoinedToolbarMember(
        toolbar: toolbar,
        item: member,
        child: GroupedToggleControl(
          node: node,
          tabStop: toolbar.tabStop(value),
          pressed: c.pressed(item.value),
          disabled: disabled,
          didFocus: () {
            c.didFocus(item.value);
            toolbar.didFocus(value);
          },
          move: (key, {rtl = false, modified = false}) =>
              toolbar.move(value, key, rtl: rtl, modified: modified),
          activate: (event) => c.press(item.value, event: event),
          child:
              widget.builder?.call(item, c.pressed(item.value)) ??
              Text(item.label),
        ),
      );
    }

    return Semantics(
      container: true,
      label: widget.label,
      explicitChildNodes: true,
      child: Flex(
        mainAxisSize: MainAxisSize.min,
        direction: c.roving.vertical ? Axis.vertical : Axis.horizontal,
        children: [for (final item in c.items) control(item)],
      ),
    );
  }
}
