import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'popover.dart';
import 'primitive.dart';

/// Hosts the content part of a typed [popoverPrimitive], [tooltipPrimitive]
/// or [hoverCardPrimitive]. It positions the panel at the active trigger
/// part, keeps it open while the pointer crosses to it, and layers,
/// dismisses and returns focus as [SdkPopover] does.
///
/// Wrap each trigger part in a `TapRegion` with its trigger state's group,
/// so pressing it does not count as a press outside the popup.
class SdkPopoverPart extends StatelessWidget {
  const SdkPopoverPart({
    super.key,
    required this.child,
    this.label = '',
    this.arrow,
    this.initialFocusNode,
    this.finalFocusNode,
    this.transitionDuration = Duration.zero,
  });

  final Widget child;

  /// The content's accessible name.
  final String label;

  /// An authored arrow part, positioned against the trigger.
  final Widget? arrow;
  final FocusNode? initialFocusNode, finalFocusNode;
  final Duration transitionDuration;

  @override
  Widget build(BuildContext context) {
    final instance =
        popoverPrimitive.maybeOf(context) ??
        tooltipPrimitive.maybeOf(context) ??
        hoverCardPrimitive.of(context);
    final api = instance.api, options = api.options;
    Widget content(Object? _) => child;
    return switch (api.kind) {
      PopupKind.popover => SdkPopover<Object?, Object?>(
        controller: api.controller,
        trigger: '',
        label: label,
        content: content,
        side: options.side,
        align: options.align,
        gap: options.sideOffset,
        alignOffset: options.alignOffset,
        padding: options.collisionPadding,
        arrowPadding: options.arrowPadding,
        arrow: arrow,
        modal: options.modal,
        presentation: options.presentation,
        trapFocus: options.trapFocus,
        initialFocus: options.initialFocus,
        initialFocusNode: initialFocusNode,
        finalFocusNode: finalFocusNode,
        returnFocus: options.returnFocus,
        onOpenChangeComplete: options.onOpenChangeComplete,
        transitionDuration: transitionDuration,
        authored: true,
      ),
      PopupKind.tooltip => SdkTooltip<Object?>(
        controller: api.controller as TooltipController<Object?>,
        trigger: '',
        message: label,
        messageBuilder: content,
        side: options.side,
        align: options.align,
        gap: options.sideOffset,
        alignOffset: options.alignOffset,
        padding: options.collisionPadding,
        arrowPadding: options.arrowPadding,
        arrow: arrow,
        onOpenChangeComplete: options.onOpenChangeComplete,
        transitionDuration: transitionDuration,
        authored: true,
      ),
      PopupKind.hoverCard => SdkHoverCard<Object?>(
        controller: api.controller as HoverCardController<Object?>,
        trigger: '',
        // The authored trigger is the link.
        href: '',
        content: content,
        side: options.side,
        align: options.align,
        gap: options.sideOffset,
        alignOffset: options.alignOffset,
        padding: options.collisionPadding,
        arrowPadding: options.arrowPadding,
        arrow: arrow,
        onOpenChangeComplete: options.onOpenChangeComplete,
        transitionDuration: transitionDuration,
        authored: true,
      ),
    };
  }
}
