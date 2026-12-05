import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'popover.dart';
import 'popup_focus_target.dart';
import 'primitive.dart';

/// Hosts the content part of a typed [popoverPrimitive], [tooltipPrimitive]
/// or [hoverCardPrimitive]. It positions the panel at the active trigger,
/// keeps it open while the pointer crosses to it, and layers, dismisses and
/// returns focus as [SdkPopover] does.
///
/// Give each trigger part the DOM id that its trigger props name.
class SdkPopoverPart extends StatelessComponent {
  const SdkPopoverPart({
    super.key,
    required this.children,
    this.label = '',
    this.container,
    this.arrow,
    this.initialFocusSelector,
    this.finalFocusSelector,
    this.initialFocusTarget,
    this.finalFocusTarget,
  });

  final List<Component> children;

  /// The content's accessible name when no title part names it.
  final String label;

  /// A CSS selector for the element the panel is portaled into.
  final String? container;

  /// An authored arrow part, positioned against the trigger.
  final Component? arrow;
  final String? initialFocusSelector, finalFocusSelector;
  final PopupFocusTarget? initialFocusTarget, finalFocusTarget;

  @override
  Component build(BuildContext context) {
    final instance =
        popoverPrimitive.maybeOf(context) ??
        tooltipPrimitive.maybeOf(context) ??
        hoverCardPrimitive.of(context);
    final api = instance.api, options = api.options;
    final view = instance.parts.content.resolve(null);
    String? primary() {
      final first = elements(instance.context, 'trigger').firstOrNull?.el.id;
      return first == null || first.isEmpty ? null : first;
    }

    // Untitled, the panel is named by its trigger: the one that opened it,
    // or the first one rendered when its own default id names nothing.
    final labelledBy = view.labelledBy == '${api.id}-trigger'
        ? primary() ?? view.labelledBy
        : view.labelledBy;
    Component content(Object? _) => Component.fragment(children);
    return switch (api.kind) {
      PopupKind.popover => SdkPopover<Object?, Object?>(
        id: api.id,
        container: container,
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
        initialFocusSelector: initialFocusSelector,
        finalFocusSelector: finalFocusSelector,
        initialFocusTarget: initialFocusTarget,
        finalFocusTarget: finalFocusTarget,
        returnFocus: options.returnFocus,
        keepMounted: options.keepMounted,
        onOpenChangeComplete: options.onOpenChangeComplete,
        authored: true,
        primaryTrigger: primary,
        labelledBy: labelledBy,
        describedBy: view.describedBy,
      ),
      PopupKind.tooltip => SdkTooltip<Object?>(
        id: api.id,
        container: container,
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
        authored: true,
        primaryTrigger: primary,
      ),
      PopupKind.hoverCard => SdkHoverCard<Object?>(
        id: api.id,
        container: container,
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
        keepMounted: options.keepMounted,
        onOpenChangeComplete: options.onOpenChangeComplete,
        authored: true,
        primaryTrigger: primary,
        labelledBy: labelledBy,
        describedBy: view.describedBy,
      ),
    };
  }
}
