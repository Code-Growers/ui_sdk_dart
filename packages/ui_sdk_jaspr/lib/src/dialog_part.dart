import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'dialog.dart';
import 'popup_focus_target.dart';
import 'primitive.dart';

/// Hosts the content part of a typed [dialogPrimitive] or
/// [alertDialogPrimitive] in a native dialog element. It layers, traps and
/// returns focus, dismisses and portals the panel as [SdkDialog] does, around
/// authored title, description, close and viewport parts.
class SdkDialogPart extends StatelessComponent {
  const SdkDialogPart({
    super.key,
    required this.children,
    this.label = '',
    this.container,
    this.attributes = const {},
    this.initialFocusSelector,
    this.initialFocusTarget,
    this.finalFocusSelector,
    this.finalFocusTarget,
    this.focusPanelOnOpen = false,
    this.scrollViewport = false,
    this.viewport,
    this.viewportAttributes = const {},
    this.resolvePersistentElements,
  });

  final List<Component> children;

  /// A fallback name. The title part names the panel.
  final String label;

  /// A CSS selector for the element the panel is portaled into.
  final String? container;
  final Map<String, String> attributes;
  final String? initialFocusSelector, finalFocusSelector;
  final PopupFocusTarget? initialFocusTarget, finalFocusTarget;
  final bool focusPanelOnOpen;

  /// Scrolls tall content in a viewport that covers the available window.
  final bool scrollViewport;

  /// Places the native viewport around the authored content.
  final DialogViewportProps? viewport;
  final Map<String, String> viewportAttributes;
  final Iterable<web.Element> Function()? resolvePersistentElements;

  @override
  Component build(BuildContext context) {
    final instance =
        dialogPrimitive.maybeOf(context) ?? alertDialogPrimitive.of(context);
    final api = instance.api, options = api.options;
    final content = instance.parts.content.resolve(null);
    return SdkDialog<Object?, Object?>(
      id: api.id,
      title: label,
      container: container,
      controller: api.controller,
      modal: options.modal,
      trapFocus: options.trapFocus,
      presentation: options.presentation,
      keepMounted:
          options.keepMounted ||
          viewport?.placed == true && viewport!.keepMounted,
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
      dialogAttributes: {'data-slot': 'content', ...attributes},
      describedBy: content.describedBy,
      defaultParts: false,
      scrollViewport: scrollViewport,
      placedViewport: viewport?.placed == true,
      viewportAttributes: viewportAttributes,
      observe: false,
      content: (_) => Component.fragment(children),
    );
  }
}
