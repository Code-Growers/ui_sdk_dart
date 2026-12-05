import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'menu.dart';
import 'primitive.dart';

/// Hosts a typed [menuPrimitive]: its built-in trigger, which shows
/// [trigger] or the menu's label, and its positioned, layered panels with
/// roving focus, typeahead, submenus and dismissal as in [SdkMenu].
/// [itemBuilder] renders each item, typically from the item part's state.
class SdkMenuPart extends StatelessComponent {
  const SdkMenuPart({
    super.key,
    this.trigger,
    this.itemBuilder,
    this.indicatorBuilder,
    this.container,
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
    this.onOpenChangeComplete,
  });

  final Component? trigger;
  final Component Function(MenuEntry item, bool active, bool checked)?
  itemBuilder;
  final Component Function(MenuEntry item, bool checked)? indicatorBuilder;
  final String? container;
  final Object? payload;
  final String? triggerShortcut;
  final bool disabled, keepMounted, contextTrigger;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset, collisionPadding;
  final String? Function(int depth)? contentLabel;

  /// Called once the menu has finished opening or closing.
  final void Function(bool open)? onOpenChangeComplete;

  @override
  Component build(BuildContext context) {
    final api = menuPrimitive.of(context).api;
    return SdkMenu(
      id: api.id,
      label: api.options.label,
      controller: api.controller,
      container: container,
      payload: payload,
      triggerShortcut: triggerShortcut,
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
      onOpenChangeComplete: onOpenChangeComplete,
      observe: false,
    );
  }
}

/// An additional trigger part for a typed [menuPrimitive], which opens the
/// menu with its [payload].
class SdkMenuTriggerPart extends StatelessComponent {
  const SdkMenuTriggerPart({
    super.key,
    required this.id,
    required this.child,
    this.payload,
    this.shortcut,
    this.disabled = false,
  });
  final String id;
  final Component child;
  final Object? payload;
  final String? shortcut;
  final bool disabled;

  @override
  Component build(BuildContext context) {
    final api = menuPrimitive.of(context).api;
    return SdkMenuTrigger(
      id: id,
      menuId: api.id,
      controller: api.controller,
      payload: payload,
      shortcut: shortcut,
      disabled: disabled,
      child: child,
    );
  }
}
