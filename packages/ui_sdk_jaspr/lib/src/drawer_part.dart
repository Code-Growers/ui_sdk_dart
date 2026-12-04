import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'drawer.dart';
import 'popup_focus_target.dart';
import 'primitive.dart';

/// Hosts the content part of a typed [drawerPrimitive]. It sizes the panel to
/// the snap point, follows drags of its handle and body, and layers, traps
/// and returns focus as [SdkDrawer] does, around authored title,
/// description, close and handle parts.
class SdkDrawerPart extends StatelessComponent {
  const SdkDrawerPart({
    super.key,
    required this.children,
    this.label = '',
    this.container,
    this.attributes = const {},
    this.handle = true,
    this.handleLabel = 'Resize drawer',
    this.maxExtent,
    this.initialFocusSelector,
    this.initialFocusTarget,
    this.finalFocusSelector,
    this.finalFocusTarget,
    this.focusPanelOnOpen = false,
    this.resolvePersistentElements,
  });

  final List<Component> children;

  /// A fallback name. The title part names the panel.
  final String label;

  /// A CSS selector for the element the panel is portaled into.
  final String? container;
  final Map<String, String> attributes;

  /// Renders the draggable resize handle before the children.
  final bool handle;
  final String handleLabel;
  final double? maxExtent;
  final String? initialFocusSelector, finalFocusSelector;
  final PopupFocusTarget? initialFocusTarget, finalFocusTarget;
  final bool focusPanelOnOpen;
  final Iterable<web.Element> Function()? resolvePersistentElements;

  @override
  Component build(BuildContext context) {
    final instance = drawerPrimitive.of(context);
    final api = instance.api, options = api.options;
    final content = instance.parts.content.resolve(null);
    return SdkDrawer<Object?, Object?>(
      id: api.id,
      title: label,
      container: container,
      controller: api.drawer,
      driver: options.driver,
      themeColor: options.themeColor,
      preventEdgeSwipe: options.preventEdgeSwipe,
      maxExtent: maxExtent,
      keepMounted: options.keepMounted,
      returnFocus: options.returnFocus,
      persistentElements: options.persistentElements,
      resolvePersistentElements: resolvePersistentElements,
      pendingAnnouncement: options.pendingAnnouncement,
      onOpenChangeComplete: options.onOpenChangeComplete,
      initialFocusSelector: initialFocusSelector,
      initialFocusTarget: initialFocusTarget,
      finalFocusSelector: finalFocusSelector,
      finalFocusTarget: finalFocusTarget,
      focusPanelOnOpen: focusPanelOnOpen,
      handle: handle,
      handleLabel: handleLabel,
      attributes: attributes,
      describedBy: content.describedBy,
      defaultParts: false,
      observe: false,
      content: (_) => Component.fragment(children),
    );
  }
}
