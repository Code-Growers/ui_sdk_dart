import 'dart:ui' show SemanticsRole;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';
import 'menu.dart';
import 'shortcuts.dart' show appleShortcuts;

/// A horizontal bar of menus, as at the top of a desktop app.
class SdkMenubar extends StatefulWidget {
  const SdkMenubar({
    super.key,
    required this.label,
    required this.controller,
    this.observe = true,
  });
  final String label;

  /// Registers the menubar for agent observation. A typed primitive that
  /// hosts the menubar observes it instead.
  final bool observe;
  final MenubarController controller;
  @override
  State<SdkMenubar> createState() => _Bar();
}

class _Bar extends State<SdkMenubar> {
  final region = GlobalKey();
  final nodes = <String, FocusNode>{};
  MenubarController get c => widget.controller;
  late MenubarPointer pointer;
  final panels = <String, GlobalKey>{};
  @override
  void initState() {
    super.initState();
    pointer = MenubarPointer(c);
  }

  Widget track(MenubarEntry entry, Widget child) {
    void point(PointerEvent event) {
      if (event.kind == PointerDeviceKind.touch) return;
      final panel = pointer.crossing
          ? panels[c.open]?.currentContext?.findRenderObject() as RenderBox?
          : null;
      final bounds = panel == null || !panel.attached || !panel.hasSize
          ? null
          : MatrixUtils.transformRect(
              panel.getTransformTo(null),
              Offset.zero & panel.size,
            );
      pointer.point(
        entry.id,
        (x: event.position.dx, y: event.position.dy),
        bounds == null
            ? null
            : (
                x: bounds.left,
                y: bounds.top,
                width: bounds.width,
                height: bounds.height,
              ),
        () {
          if (c.pointAt(entry.id)) nodes[entry.id]?.requestFocus();
        },
      );
    }

    return MouseRegion(
      onEnter: point,
      onHover: (event) {
        if (pointer.crossing) point(event);
      },
      onExit: (event) {
        if (event.kind != PointerDeviceKind.touch) {
          pointer.leave(entry.id, (x: event.position.dx, y: event.position.dy));
        }
      },
      child: child,
    );
  }

  KeyEventResult handle(KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final rtl = Directionality.of(context) == TextDirection.rtl,
        k = e.logicalKey;
    final prev = c.vertical
        ? LogicalKeyboardKey.arrowUp
        : rtl
        ? LogicalKeyboardKey.arrowRight
        : LogicalKeyboardKey.arrowLeft;
    final next = c.vertical
        ? LogicalKeyboardKey.arrowDown
        : rtl
        ? LogicalKeyboardKey.arrowLeft
        : LogicalKeyboardKey.arrowRight;
    if (k == prev || k == next) {
      c.move(k == prev ? -1 : 1);
    } else if (k == LogicalKeyboardKey.home || k == LogicalKeyboardKey.end) {
      c.edge(k == LogicalKeyboardKey.end);
    } else {
      return KeyEventResult.ignored;
    }
    if (c.open == null) nodes[c.active]?.requestFocus();
    return KeyEventResult.handled;
  }

  @override
  void didUpdateWidget(SdkMenubar old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      pointer.dispose();
      pointer = MenubarPointer(c);
    }
    final ids = c.entries.map((e) => e.id).toSet();
    panels.removeWhere((id, _) => !ids.contains(id));
    for (final id in nodes.keys.where((id) => !ids.contains(id)).toList()) {
      nodes.remove(id)!.dispose();
    }
  }

  @override
  void dispose() {
    pointer.dispose();
    for (final node in nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ControllerView<String?>(
    controller: c,
    bindObservation: widget.observe
        ? (binding, registry) =>
              c.bindObservation(binding, registry, label: widget.label)
        : null,
    builder: () => Semantics(
      role: SemanticsRole.menuBar,
      label: widget.label,
      child: Focus(
        canRequestFocus: false,
        onKeyEvent: (_, e) => handle(e),
        child: Flex(
          key: region,
          mainAxisSize: MainAxisSize.min,
          direction: c.vertical ? Axis.vertical : Axis.horizontal,
          children: [
            for (final e in c.entries)
              if (e.disabled || c.disabled)
                track(
                  e,
                  Focus(
                    focusNode: nodes.putIfAbsent(e.id, FocusNode.new),
                    skipTraversal: c.active != e.id,
                    onFocusChange: (focused) {
                      if (!focused) c.releasePointer(e.id);
                    },
                    onKeyEvent: (_, event) {
                      if (event is KeyDownEvent &&
                          event.logicalKey == LogicalKeyboardKey.escape) {
                        c.releasePointer(e.id);
                        return KeyEventResult.handled;
                      }
                      return KeyEventResult.ignored;
                    },
                    child: Semantics(
                      role: SemanticsRole.menuItem,
                      enabled: false,
                      hint: e.shortcut == null
                          ? null
                          : formatShortcut(e.shortcut!, apple: appleShortcuts),
                      child: Text(e.label),
                    ),
                  ),
                )
              else
                track(
                  e,
                  SdkMenu(
                    key: ValueKey(e.id),
                    label: e.label,
                    controller: e.menu,
                    triggerShortcut: e.shortcut,
                    modality: c.modality,
                    modalGroup: region,
                    rootPanelKey: panels.putIfAbsent(e.id, GlobalKey.new),
                    shouldRestoreFocus: () => c.held == null,
                    triggerFocus: nodes.putIfAbsent(e.id, FocusNode.new),
                    verticalBar: c.vertical,
                    skipTraversal: c.active != e.id,
                    onTriggerFocus: () => c.activate(e.id),
                    onUnhandledKey: handle,
                  ),
                ),
          ],
        ),
      ),
    ),
  );
}
