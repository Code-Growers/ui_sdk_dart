import 'disclosure_panel.dart';
export 'check_controls.dart';
import 'primitive.dart';

import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';
import 'grouped_toggle_control.dart';

class SdkToggle extends StatefulWidget {
  const SdkToggle({
    super.key,
    this.pressed,
    this.value,
    this.label,
    this.onChanged,
    required this.child,
    this.defaultPressed = false,
    this.disabled,
    this.focusableWhenDisabled = false,
    this.controller,
    this.onChange,
  });
  final String? value, label;
  final bool? pressed, disabled;
  final bool defaultPressed, focusableWhenDisabled;
  final ValueChanged<bool>? onChanged;
  final void Function(ToggleChange)? onChange;
  final ToggleController? controller;
  final Widget child;
  @override
  State<SdkToggle> createState() => _Toggle();
}

class _Toggle extends State<SdkToggle> {
  final node = FocusNode();
  @override
  void dispose() {
    node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final group = toggleGroupPrimitive.maybeOf(context, nearest: true)?.api;
    return SdkPrimitive(
      definition: togglePrimitive,
      observationLabel: w.label,
      options: ToggleOptions(
        group: group,
        value: w.value,
        label: w.label,
        pressed: w.pressed,
        defaultPressed: w.defaultPressed,
        disabled:
            w.disabled ??
            (w.pressed != null && w.onChange == null && w.onChanged == null),
        controller: w.controller,
        onFocus: node.requestFocus,
        onChange: (e) {
          w.onChange?.call(e);
          if (!e.cancelled) w.onChanged?.call(e.value);
        },
      ),
      builder: (instance) {
        final root = instance.parts.root.resolve(null);
        if (instance.api.tabIndex case final tabIndex?) {
          return GroupedToggleControl(
            node: node,
            tabStop: tabIndex == 0,
            pressed: root.pressed,
            disabled: root.disabled,
            didFocus: instance.api.didFocus,
            move: instance.api.move,
            activate: root.press,
            child: w.child,
          );
        }
        return SdkActionControl(
          focusNode: node,
          button: true,
          toggled: root.pressed,
          focusableWhenDisabled: w.focusableWhenDisabled,
          activateWithInput: root.disabled
              ? null
              : (input) => root.press(input.event),
          child: w.child,
        );
      },
    );
  }
}

/// A decorative icon inside a toggle. Directional icons can mirror in RTL.
class SdkToggleIcon extends StatelessWidget {
  const SdkToggleIcon({super.key, required this.child, this.mirror = false});
  final Widget child;
  final bool mirror;
  @override
  Widget build(BuildContext context) {
    final instance = togglePrimitive.maybeOf(context, nearest: true);
    Widget icon(bool flip) => ExcludeSemantics(
      child: flip && Directionality.of(context) == TextDirection.rtl
          ? Transform.flip(flipX: true, child: child)
          : child,
    );
    if (instance == null) return icon(mirror);
    return SdkPrimitivePart(
      slot: 'icon',
      properties: {'mirror': mirror},
      builder: (props) => icon(
        instance.parts.icon
            .resolve(ToggleIconProps(mirror: props['mirror'] == true))
            .mirror,
      ),
    );
  }
}

class SdkCollapsible extends StatefulWidget {
  const SdkCollapsible({
    super.key,

    this.expanded,
    this.onChanged,
    this.duration = Duration.zero,
    this.onOpenChangeComplete,
    this.defaultOpen = false,
    this.disabled,
    this.controller,
    this.onChange,
    this.keepMounted = false,

    required this.trigger,
    required this.content,
  });

  final bool? expanded, disabled;
  final bool defaultOpen, keepMounted;
  final void Function(bool)? onChanged, onOpenChangeComplete;
  final Duration duration;
  final void Function(CollapsibleChange)? onChange;
  final CollapsibleController? controller;
  final Widget trigger, content;
  @override
  State<SdkCollapsible> createState() => _Collapsible();
}

class _Collapsible extends State<SdkCollapsible> {
  final node = FocusNode();
  @override
  void dispose() {
    node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return SdkPrimitive(
      definition: collapsiblePrimitive,
      options: CollapsibleOptions(
        open: w.expanded,
        defaultOpen: w.defaultOpen,
        disabled: w.disabled ?? false,
        controller: w.controller,
        onOpenChangeComplete: w.onOpenChangeComplete,
        onFocus: node.requestFocus,
        onChange: (change) {
          w.onChange?.call(change);
          if (!change.cancelled) w.onChanged?.call(change.value);
        },
      ),
      builder: (instance) {
        final trigger = instance.parts.trigger.resolve(null);
        final panel = instance.parts.panel.resolve(
          CollapsiblePanelProps(keepMounted: w.keepMounted),
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SdkActionControl(
              focusNode: node,
              button: true,
              expanded: trigger.open,
              focusableWhenDisabled: true,
              activateWithInput: trigger.disabled
                  ? null
                  : (input) => trigger.press(input.event),
              child: w.trigger,
            ),
            DisclosurePanel(
              open: panel.open,
              keepMounted: w.keepMounted,
              duration: w.duration,
              onComplete: instance.api.settled,
              focusTrigger: node.requestFocus,
              builder: (_) => w.content,
            ),
          ],
        );
      },
    );
  }
}
