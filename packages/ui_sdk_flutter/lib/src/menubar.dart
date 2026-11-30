import 'dart:ui' show SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'controller_view.dart';
import 'menu.dart';

class SdkMenubar extends StatefulWidget {
  const SdkMenubar({super.key, required this.label, required this.controller});
  final String label;
  final MenubarController controller;
  @override
  State<SdkMenubar> createState() => _Bar();
}

class _Bar extends State<SdkMenubar> {
  final region = GlobalKey();
  final nodes = <String, FocusNode>{};
  MenubarController get c => widget.controller;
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
    if (k == prev || k == next)
      c.move(k == prev ? -1 : 1);
    else if (k == LogicalKeyboardKey.home || k == LogicalKeyboardKey.end)
      c.edge(k == LogicalKeyboardKey.end);
    else {
      return KeyEventResult.ignored;
    }
    if (c.open == null) nodes[c.active]?.requestFocus();
    return KeyEventResult.handled;
  }

  @override
  void didUpdateWidget(SdkMenubar old) {
    super.didUpdateWidget(old);
    final ids = c.entries.map((e) => e.id).toSet();
    for (final id in nodes.keys.where((id) => !ids.contains(id)).toList()) {
      nodes.remove(id)!.dispose();
    }
  }

  @override
  void dispose() {
    for (final node in nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ControllerView<String?>(
    controller: c,
    bindObservation: (binding, registry) =>
        c.bindObservation(binding, registry, label: widget.label),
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
                Semantics(enabled: false, child: Text(e.label))
              else
                MouseRegion(
                  onEnter: (_) {
                    if (c.open != null) c.activate(e.id, openMenu: true);
                  },
                  child: SdkMenu(
                    key: ValueKey(e.id),
                    label: e.label,
                    controller: e.menu,
                    modality: c.modality,
                    modalGroup: region,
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
