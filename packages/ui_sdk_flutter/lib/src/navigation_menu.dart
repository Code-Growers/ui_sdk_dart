import 'control.dart';
import 'disclosure_panel.dart';
import 'primitive.dart' show SdkObservationScope;

import 'dart:ui' show SemanticsRole;

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Site navigation with links and panels that open on hover or press.
class SdkNavigationMenu extends StatefulWidget {
  const SdkNavigationMenu({
    super.key,
    required this.label,
    required this.controller,
    this.observe = true,
    this.onOpenChangeComplete,
    this.keepPanelMounted,
    this.sharedViewport = false,
    this.linkIcon,
    this.mirrorLinkIcon,
    required this.onNavigate,
    this.transitionDuration = Duration.zero,
  });
  final String label;
  final Duration transitionDuration;
  final bool sharedViewport;

  /// Registers the menu for agent observation. A typed primitive that hosts
  /// the menu observes it instead.
  final bool observe;
  final NavigationMenuController controller;
  final void Function(bool)? onOpenChangeComplete;
  final bool Function(String id)? keepPanelMounted, mirrorLinkIcon;
  final Widget? Function(String id)? linkIcon;
  final ValueChanged<String> onNavigate;
  @override
  State<SdkNavigationMenu> createState() => _Navigation();
}

class _Navigation extends State<SdkNavigationMenu> {
  NavigationMenuController get c => widget.controller;
  final nodes = <String, FocusNode>{};
  final observation = ValueObservationBinding<String?>();
  int request = 0;
  String? observedValue;
  (String, bool)? settling;
  void settled(String id, bool open) {
    if (settling != (id, open) || (c.value != null) != open) return;
    settling = null;
    widget.onOpenChangeComplete?.call(open);
  }

  void update() {
    final next = c.value, previous = observedValue;
    observedValue = next;
    if (next == null && previous != null) {
      settling = (previous, false);
    } else if (next != null && (previous == null || settling?.$2 == true)) {
      settling = (next, true);
    }
    setState(() {});
    if (c.focusRequest != request) {
      request = c.focusRequest;
      final key = c.focusTarget;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) nodes[key]?.requestFocus();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    request = c.focusRequest;
    observedValue = c.value;
    c.addListener(update);
  }

  @override
  void didUpdateWidget(SdkNavigationMenu old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      old.controller.cancelHover();
      request = c.focusRequest;
      observedValue = c.value;
      settling = null;
      c.addListener(update);
      final ids = {
        for (final i in c.items) ...[i.id, ...i.links.map((l) => l.id)],
      };
      for (final key in nodes.keys.where((id) => !ids.contains(id)).toList()) {
        nodes.remove(key)!.dispose();
      }
    }
  }

  @override
  void dispose() {
    observation.dispose();
    c.removeListener(update);
    c.cancelHover();
    for (final node in nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  Widget target(
    String id,
    String label, {
    required VoidCallback activate,
    String? href,
    bool disabled = false,
    bool? expanded,
    bool current = false,
  }) {
    final icon = href == null ? null : widget.linkIcon?.call(id);
    final mirror =
        icon != null &&
        widget.mirrorLinkIcon?.call(id) == true &&
        Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      enabled: !disabled,
      link: href != null,
      linkUrl: semanticLinkUrl(href),
      button: href == null,
      expanded: expanded,
      selected: current ? true : null,
      child: Focus(
        focusNode: nodes.putIfAbsent(id, FocusNode.new),
        canRequestFocus: !disabled,
        onKeyEvent: (_, event) {
          if (event is KeyUpEvent ||
              HardwareKeyboard.instance.logicalKeysPressed.any(
                (k) => [
                  LogicalKeyboardKey.shiftLeft,
                  LogicalKeyboardKey.shiftRight,
                  LogicalKeyboardKey.controlLeft,
                  LogicalKeyboardKey.controlRight,
                  LogicalKeyboardKey.altLeft,
                  LogicalKeyboardKey.altRight,
                  LogicalKeyboardKey.metaLeft,
                  LogicalKeyboardKey.metaRight,
                ].contains(k),
              )) {
            return KeyEventResult.ignored;
          }
          final k = event.logicalKey;
          if (k == LogicalKeyboardKey.enter ||
              href == null && k == LogicalKeyboardKey.space) {
            activate();
            return KeyEventResult.handled;
          }
          final key = {
            LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
            LogicalKeyboardKey.arrowRight: 'ArrowRight',
            LogicalKeyboardKey.arrowDown: 'ArrowDown',
            LogicalKeyboardKey.arrowUp: 'ArrowUp',
            LogicalKeyboardKey.escape: 'Escape',
            LogicalKeyboardKey.home: 'Home',
            LogicalKeyboardKey.end: 'End',
          }[k];
          return key != null &&
                  c.key(
                    id,
                    key,
                    rtl: Directionality.of(context) == TextDirection.rtl,
                  )
              ? KeyEventResult.handled
              : KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: disabled ? null : activate,
          child: icon == null
              ? Text(label)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: mirror
                          ? Transform.flip(flipX: true, child: icon)
                          : icon,
                    ),
                    Text(label),
                  ],
                ),
        ),
      ),
    );
  }

  Widget link(NavigationLink l) => target(
    l.id,
    l.label,
    href: l.href,
    current: l.current,
    activate: () {
      c.selectLink(l);
      widget.onNavigate(l.href);
    },
  );
  Widget trigger(NavigationItem item) => MouseRegion(
    onEnter: (_) => c.hover(item.id),
    onExit: (_) => c.leave(),
    child: target(
      item.id,
      item.label,
      disabled: item.disabled,
      expanded: item.href == null ? c.value == item.id : null,
      current: item.current,
      href: item.href,
      activate: () {
        if (item.href case final href?) {
          c.selectLink(null);
          widget.onNavigate(href);
        } else {
          c.toggle(item.id);
        }
      },
    ),
  );

  Widget panel(NavigationItem item) => DisclosurePanel(
    key: ValueKey(item.id),
    open: c.value == item.id,
    keepMounted: widget.keepPanelMounted?.call(item.id) ?? false,
    onComplete: (open) => settled(item.id, open),
    duration: widget.transitionDuration,
    builder: (_) => MouseRegion(
      onEnter: (_) => c.cancelHover(),
      onExit: (_) => c.leave(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...item.links.map(link),
          if (item.submenu case final child?)
            SdkNavigationMenu(
              label: item.label,
              controller: child,
              onNavigate: widget.onNavigate,
              linkIcon: widget.linkIcon,
              mirrorLinkIcon: widget.mirrorLinkIcon,
              transitionDuration: widget.transitionDuration,
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    c.bindObservation(
      observation,
      widget.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      label: widget.label,
    );
    final shared = widget.sharedViewport;
    final headers = Flex(
      mainAxisSize: MainAxisSize.min,
      direction: c.vertical ? Axis.vertical : Axis.horizontal,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, item) in c.items.indexed)
          if (shared)
            FocusTraversalOrder(
              order: NumericFocusOrder(index * 2.0),
              child: trigger(item),
            )
          else
            Column(
              key: ValueKey(item.id),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [trigger(item), if (item.href == null) panel(item)],
            ),
      ],
    );
    final menu = !shared
        ? headers
        : FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: Flex(
              mainAxisSize: MainAxisSize.min,
              direction: c.vertical ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                headers,
                Stack(
                  children: [
                    for (final (index, item) in c.items.indexed)
                      if (item.href == null)
                        FocusTraversalOrder(
                          key: ValueKey(item.id),
                          order: NumericFocusOrder(index * 2.0 + 1),
                          child: panel(item),
                        ),
                  ],
                ),
              ],
            ),
          );
    return TapRegion(
      onTapOutside: (_) => c.setValue(null, reason: NavigationReason.outside),
      child: Focus(
        canRequestFocus: false,
        onFocusChange: (focused) {
          if (!focused) c.setValue(null, reason: NavigationReason.focusOut);
        },
        child: Semantics(
          role: SemanticsRole.navigation,
          label: widget.label,
          child: MouseRegion(onExit: (_) => c.leave(), child: menu),
        ),
      ),
    );
  }
}
