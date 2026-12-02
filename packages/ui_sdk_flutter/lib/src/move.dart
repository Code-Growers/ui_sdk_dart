import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'direct_drag.dart';

/// Positions a movable child in a Stack. Its offset is measured in the
/// Stack's coordinates, including when the Stack sits in a zoomed viewport.
class SdkMoveItem extends StatefulWidget {
  const SdkMoveItem({
    super.key,
    required this.itemKey,
    required this.label,
    required this.controller,
    required this.child,
    this.focusNode,
    this.moveMessage,
  });
  final String itemKey, label;
  final MoveController controller;
  final Widget child;
  final FocusNode? focusNode;
  final String Function(MoveResult move)? moveMessage;

  @override
  State<SdkMoveItem> createState() => _MoveItemState();
}

class _MoveItemState extends State<SdkMoveItem> {
  MoveResult? heard;
  String announcement = '';
  void bind() {
    heard = widget.controller.lastMove;
    announcement = '';
    widget.controller.addListener(refresh);
  }

  void refresh() {
    final move = widget.controller.lastMove;
    if (move != null && !identical(heard, move)) {
      heard = move;
      if (move.keys.first == widget.itemKey) {
        announcement =
            widget.moveMessage?.call(move) ?? move.describe(widget.label);
      }
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    bind();
  }

  @override
  void didUpdateWidget(SdkMoveItem old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller || old.itemKey != widget.itemKey) {
      old.controller.removeListener(refresh);
      bind();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller, item = widget.itemKey;
    final at = c.positions[item] ?? (x: 0.0, y: 0.0), draft = c.draftFor(item);
    final keyboard = HardwareKeyboard.instance;
    return Positioned(
      left: at.x,
      top: at.y,
      child: Transform.translate(
        offset: Offset(draft?.dx ?? 0, draft?.dy ?? 0),
        child: Focus(
          focusNode: widget.focusNode,
          onKeyEvent: (_, event) {
            if (event is KeyUpEvent) return KeyEventResult.ignored;
            final key = switch (event.logicalKey) {
              LogicalKeyboardKey.arrowLeft => 'ArrowLeft',
              LogicalKeyboardKey.arrowRight => 'ArrowRight',
              LogicalKeyboardKey.arrowUp => 'ArrowUp',
              LogicalKeyboardKey.arrowDown => 'ArrowDown',
              _ => null,
            };
            return key != null &&
                    c.handleKey(
                      item,
                      key,
                      alt: keyboard.isAltPressed,
                      shift: keyboard.isShiftPressed,
                    )
                ? KeyEventResult.handled
                : KeyEventResult.ignored;
          },
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            label: widget.label,
            child: DirectDragSurface(
              key: ValueKey((c, item)),
              start: (e) =>
                  c.beginDrag(item, (x: e.position.dx, y: e.position.dy)),
              move: (e) => c.updateDrag(
                (x: e.position.dx, y: e.position.dy),
                modifiers: DragModifiers(
                  alt: keyboard.isAltPressed,
                  control: keyboard.isControlPressed,
                  shift: keyboard.isShiftPressed,
                  meta: keyboard.isMetaPressed,
                ),
              ),
              end: (cancelled) => c.endDrag(cancel: cancelled),
              child: Stack(
                children: [
                  widget.child,
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Semantics(
                      liveRegion: true,
                      label: announcement,
                      child: const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
