import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'drawer.dart';
import 'primitive.dart';

/// Hosts the content part of a typed [drawerPrimitive]. It sizes the panel to
/// the snap point, follows drags of its handle and body, and layers, traps
/// and returns focus as [SdkDrawer] does, around authored title,
/// description, close and handle parts.
class SdkDrawerPart extends StatelessWidget {
  const SdkDrawerPart({
    super.key,
    required this.child,
    this.label = '',
    this.handle = true,
    this.handleLabel = 'Resize drawer',
    this.maxExtent,
    this.initialFocus,
    this.finalFocus,
    this.focusPanelOnOpen = false,
  });

  /// The panel's authored parts. It is built in the drawer's own layer.
  final Widget child;

  /// The panel's accessible name.
  final String label;

  /// Renders the draggable resize handle above the child.
  final bool handle;
  final String handleLabel;
  final double? maxExtent;
  final FocusNode? initialFocus, finalFocus;
  final bool focusPanelOnOpen;

  @override
  Widget build(BuildContext context) {
    final api = drawerPrimitive.of(context).api, options = api.options;
    return SdkDrawer<Object?, Object?>(
      title: label,
      controller: api.drawer,
      maxExtent: maxExtent,
      returnFocus: options.returnFocus,
      pendingAnnouncement: options.pendingAnnouncement,
      onOpenChangeComplete: options.onOpenChangeComplete,
      initialFocus: initialFocus,
      finalFocus: finalFocus,
      focusPanelOnOpen: focusPanelOnOpen,
      handle: handle,
      handleLabel: handleLabel,
      defaultParts: false,
      observe: false,
      content: (_) => carryPrimitiveScope(context, drawerPrimitive, child),
    );
  }
}
