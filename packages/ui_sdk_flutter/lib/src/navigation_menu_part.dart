import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'navigation_menu.dart';
import 'primitive.dart';

/// Hosts a typed [navigationMenuPrimitive]: its triggers, panels, links and
/// hover intent as in [SdkNavigationMenu].
class SdkNavigationMenuPart extends StatelessWidget {
  const SdkNavigationMenuPart({
    super.key,
    required this.onNavigate,
    this.keepPanelMounted,
    this.sharedViewport = false,
    this.linkIcon,
    this.mirrorLinkIcon,
    this.transitionDuration = Duration.zero,
    this.onOpenChangeComplete,
  });

  /// Follows a selected link's href.
  final ValueChanged<String> onNavigate;
  final bool sharedViewport;
  final Duration transitionDuration;
  final bool Function(String id)? keepPanelMounted, mirrorLinkIcon;
  final Widget? Function(String id)? linkIcon;
  final void Function(bool open)? onOpenChangeComplete;

  @override
  Widget build(BuildContext context) {
    final api = navigationMenuPrimitive.of(context).api;
    return SdkNavigationMenu(
      label: api.options.label,
      controller: api.controller,
      onNavigate: onNavigate,
      keepPanelMounted: keepPanelMounted,
      sharedViewport: sharedViewport,
      linkIcon: linkIcon,
      mirrorLinkIcon: mirrorLinkIcon,
      transitionDuration: transitionDuration,
      onOpenChangeComplete: onOpenChangeComplete,
      observe: false,
    );
  }
}
