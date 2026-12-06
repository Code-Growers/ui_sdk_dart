import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'direct_drag.dart';

/// Place inside a Stack. The box appears as soon as its draft or committed
/// geometry exists, and a press on its body can move it.
class SdkResizeBox extends StatefulWidget {
  const SdkResizeBox({
    super.key,
    required this.boxKey,
    required this.label,
    required this.controller,
    required this.child,
    this.focusNode,
    this.resizeMessage,
  });
  final String boxKey, label;
  final ResizeController controller;
  final Widget child;
  final FocusNode? focusNode;
  final String Function(ResizeDraft result)? resizeMessage;
  @override
  State<SdkResizeBox> createState() => _BoxState();
}

class _BoxState extends State<SdkResizeBox> {
  ResizeDraft? heard;
  String announcement = '';
  void bind() {
    heard = widget.controller.lastResize;
    announcement = '';
    widget.controller.addListener(refresh);
  }

  void refresh() {
    final result = widget.controller.lastResize;
    if (result != null && !identical(result, heard)) {
      heard = result;
      if (result.key == widget.boxKey) {
        announcement =
            widget.resizeMessage?.call(result) ?? result.describe(widget.label);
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
  void didUpdateWidget(SdkResizeBox old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller || old.boxKey != widget.boxKey) {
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
    final box = widget.controller.box(widget.boxKey);
    if (box == null) {
      return const Positioned(left: 0, top: 0, child: SizedBox.shrink());
    }
    return Positioned(
      left: box.x,
      top: box.y,
      width: box.width,
      height: box.height,
      child: SdkResizeHandle(
        boxKey: widget.boxKey,
        label: widget.label,
        controller: widget.controller,
        handle: ResizeHandle.move,
        focusNode: widget.focusNode,
        child: Stack(
          fit: StackFit.expand,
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
    );
  }
}

/// A focusable edge or corner. Position and size its child to set its hit area.
class SdkResizeHandle extends StatelessWidget {
  const SdkResizeHandle({
    super.key,
    required this.boxKey,
    required this.label,
    required this.controller,
    required this.handle,
    required this.child,
    this.focusNode,
  });
  final ResizeController controller;
  final String boxKey, label;
  final ResizeHandle handle;
  final Widget child;
  final FocusNode? focusNode;
  @override
  Widget build(BuildContext context) {
    final cursor = switch (handle) {
      ResizeHandle.n || ResizeHandle.s => SystemMouseCursors.resizeUpDown,
      ResizeHandle.e || ResizeHandle.w => SystemMouseCursors.resizeLeftRight,
      ResizeHandle.nw ||
      ResizeHandle.se => SystemMouseCursors.resizeUpLeftDownRight,
      ResizeHandle.ne ||
      ResizeHandle.sw => SystemMouseCursors.resizeUpRightDownLeft,
      ResizeHandle.move => SystemMouseCursors.move,
    };
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: Focus(
        focusNode: focusNode,
        onKeyEvent: (node, event) {
          if (event is KeyUpEvent || !node.hasPrimaryFocus) {
            return KeyEventResult.ignored;
          }
          final key = switch (event.logicalKey) {
            LogicalKeyboardKey.home => 'Home',
            LogicalKeyboardKey.end => 'End',
            LogicalKeyboardKey.pageUp => 'PageUp',
            LogicalKeyboardKey.pageDown => 'PageDown',
            _ => dragArrow(event.logicalKey),
          };
          return key != null &&
                  controller.handleKey(
                    boxKey,
                    handle,
                    key,
                    modifiers: dragModifiers,
                  )
              ? KeyEventResult.handled
              : KeyEventResult.ignored;
        },
        child: MouseRegion(
          cursor: cursor,
          child: DirectDragSurface(
            key: ValueKey((controller, boxKey, handle)),
            start: (e) => controller.beginDrag(boxKey, handle, dragPoint(e)),
            move: (e) =>
                controller.updateDrag(dragPoint(e), modifiers: dragModifiers),
            end: (cancelled) => controller.endDrag(cancel: cancelled),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Draws behind the child, where the surface itself wins the hit test.
class SdkDrawSurface extends StatelessWidget {
  const SdkDrawSurface({
    super.key,
    required this.controller,
    required this.label,
    required this.newKey,
    required this.child,
    this.toCanvas,
  });
  final ResizeController controller;
  final String label;
  final String Function() newKey;
  final CanvasPoint Function(CanvasPoint screen)? toCanvas;
  final Widget child;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    container: true,
    explicitChildNodes: true,
    child: Stack(
      fit: StackFit.expand,
      children: [
        DirectDragSurface(
          key: ValueKey(controller),
          start: (e) {
            final screen = dragPoint(e);
            final at =
                toCanvas?.call(screen) ??
                (x: e.localPosition.dx, y: e.localPosition.dy);
            return controller.beginDrawing(newKey(), at, screen);
          },
          move: (e) =>
              controller.updateDrag(dragPoint(e), modifiers: dragModifiers),
          end: (cancelled) => controller.endDrag(cancel: cancelled),
          child: const SizedBox.expand(),
        ),
        child,
      ],
    ),
  );
}
