import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'menu.dart';
import 'primitive.dart';

/// Hosts a typed [menuPrimitive]: its built-in trigger, which shows
/// [trigger] or the menu's label, and its positioned panels with roving
/// focus, typeahead, submenus and dismissal as in [SdkMenu]. [itemBuilder]
/// renders each item, typically from the item part's state.
class SdkMenuPart extends StatelessWidget {
  const SdkMenuPart({
    super.key,
    this.trigger,
    this.itemBuilder,
    this.indicatorBuilder,
    this.payload,
    this.triggerShortcut,
    this.disabled = false,
    this.keepMounted = false,
    this.contextTrigger = false,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.start,
    this.gap = 0,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.contentLabel,
    this.triggerFocus,
  });

  final Widget? trigger;
  final Widget Function(MenuEntry item, bool active, bool checked)? itemBuilder;
  final Widget Function(MenuEntry item, bool checked)? indicatorBuilder;
  final Object? payload;
  final String? triggerShortcut;
  final bool disabled, keepMounted, contextTrigger;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset, collisionPadding;
  final String? Function(int depth)? contentLabel;
  final FocusNode? triggerFocus;

  @override
  Widget build(BuildContext context) {
    final api = menuPrimitive.of(context).api;
    return SdkMenu(
      label: api.options.label,
      controller: api.controller,
      payload: payload,
      triggerShortcut: triggerShortcut,
      triggerFocus: triggerFocus,
      disabled: disabled,
      keepMounted: keepMounted,
      contextTrigger: contextTrigger,
      side: side,
      align: align,
      gap: gap,
      alignOffset: alignOffset,
      collisionPadding: collisionPadding,
      contentLabel: contentLabel,
      itemBuilder: itemBuilder,
      indicatorBuilder: indicatorBuilder,
      triggerChild: trigger,
      observe: false,
    );
  }
}

/// An additional trigger part for a typed [menuPrimitive], which opens the
/// menu with its [payload].
class SdkMenuTriggerPart extends StatelessWidget {
  const SdkMenuTriggerPart({
    super.key,
    required this.child,
    this.payload,
    this.shortcut,
    this.label,
    this.disabled = false,
  });
  final Widget child;
  final Object? payload;
  final String? shortcut, label;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final api = menuPrimitive.of(context).api;
    return SdkMenuTrigger(
      controller: api.controller,
      payload: payload,
      shortcut: shortcut,
      label: label,
      disabled: disabled,
      child: child,
    );
  }
}
