import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'dialog.dart';
import 'primitive.dart';

/// Hosts the content part of a typed [dialogPrimitive] or
/// [alertDialogPrimitive] in a dialog route or a non-modal overlay. It
/// layers, traps and returns focus and dismisses the panel as [SdkDialog]
/// does, around authored title, description, close and viewport parts.
class SdkDialogPart extends StatelessWidget {
  const SdkDialogPart({
    super.key,
    required this.child,
    this.label = '',
    this.alignment = Alignment.center,
    this.frame,
    this.initialFocus,
    this.finalFocus,
    this.focusPanelOnOpen = false,
    this.scrollViewport = false,
    this.viewport,
  });

  /// The panel's authored parts. It is built in the dialog's own layer.
  final Widget child;

  /// The panel's accessible name.
  final String label;
  final AlignmentGeometry alignment;
  final Widget Function(BuildContext, Widget)? frame;
  final FocusNode? initialFocus, finalFocus;
  final bool focusPanelOnOpen;

  /// Scrolls tall content in a viewport that covers the available window.
  final bool scrollViewport;

  /// Places the scroll viewport around the authored content.
  final DialogViewportProps? viewport;

  @override
  Widget build(BuildContext context) {
    final alert = alertDialogPrimitive.maybeOf(context) != null;
    final definition = alert ? alertDialogPrimitive : dialogPrimitive;
    final api = definition.of(context).api, options = api.options;
    return SdkDialog<Object?, Object?>(
      title: label,
      controller: api.controller,
      modal: options.modal,
      trapFocus: options.trapFocus,
      presentation: options.presentation,
      returnFocus: options.returnFocus,
      pendingAnnouncement: options.pendingAnnouncement,
      onOpenChangeComplete: options.onOpenChangeComplete,
      alignment: alignment,
      frame: frame,
      initialFocus: initialFocus,
      finalFocus: finalFocus,
      focusPanelOnOpen: focusPanelOnOpen,
      defaultParts: false,
      scrollViewport: scrollViewport,
      placedViewport: viewport?.placed == true,
      keepMounted:
          options.keepMounted ||
          viewport?.placed == true && viewport!.keepMounted,
      observe: false,
      content: (_) => carryPrimitiveScope(context, definition, child),
    );
  }
}
