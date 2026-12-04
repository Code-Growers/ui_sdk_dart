import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'navigation_menu.dart';
import 'primitive.dart';

/// Hosts a typed [navigationMenuPrimitive]: its triggers, positioned panels,
/// links, hover intent, viewport and indicator as in [SdkNavigationMenu].
class SdkNavigationMenuPart extends StatelessComponent {
  const SdkNavigationMenuPart({
    super.key,
    this.container,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.start,
    this.gap = 4,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.keepPanelMounted,
    this.linkIcon,
    this.mirrorLinkIcon,
    this.sharedViewport = false,
    this.hiddenUntilFound = false,
    this.followHover = false,
    this.onOpenChangeComplete,
  });

  final String? container;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset, collisionPadding;
  final bool sharedViewport, hiddenUntilFound, followHover;
  final bool Function(String id)? keepPanelMounted, mirrorLinkIcon;
  final Component? Function(String id)? linkIcon;
  final void Function(bool open)? onOpenChangeComplete;

  @override
  Component build(BuildContext context) {
    final api = navigationMenuPrimitive.of(context).api;
    return SdkNavigationMenu(
      id: api.options.id,
      label: api.options.label,
      controller: api.controller,
      container: container,
      side: side,
      align: align,
      gap: gap,
      alignOffset: alignOffset,
      collisionPadding: collisionPadding,
      keepPanelMounted: keepPanelMounted,
      linkIcon: linkIcon,
      mirrorLinkIcon: mirrorLinkIcon,
      sharedViewport: sharedViewport,
      hiddenUntilFound: hiddenUntilFound,
      followHover: followHover,
      onOpenChangeComplete: onOpenChangeComplete,
      observe: false,
    );
  }
}
