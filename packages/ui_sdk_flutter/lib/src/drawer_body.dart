import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';
import 'direct_drag.dart';

/// Keeps gestures in this subtree available to the drawer's content.
class SdkDrawerNoDrag extends StatelessWidget {
  const SdkDrawerNoDrag({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

class DrawerBodySurface extends StatefulWidget {
  const DrawerBodySurface({
    super.key,
    required this.controller,
    required this.visibleExtent,
    required this.child,
  });
  final DrawerController controller;
  final double? Function() visibleExtent;
  final Widget child;

  @override
  State<DrawerBodySurface> createState() => _DrawerBodySurfaceState();
}

class _DrawerBodySurfaceState extends State<DrawerBodySurface> {
  final content = GlobalKey();
  DrawerHandleDrag? drag;

  bool accepts(PointerDownEvent event) {
    final hit = HitTestResult();
    GestureBinding.instance.hitTestInView(hit, event.position, event.viewId);
    final path = <RenderObject>{};
    for (final entry in hit.path) {
      final target = entry.target;
      if (target is! RenderObject) continue;
      for (RenderObject? r = target; r != null && path.add(r); r = r.parent) {}
    }
    final touch = event.kind == PointerDeviceKind.touch;
    final axis = widget.controller.vertical ? Axis.vertical : Axis.horizontal;
    bool allowed = true;
    void visit(Element element) {
      if (!allowed || !path.contains(element.findRenderObject())) return;
      final child = element.widget;
      if (child is SdkDrawerNoDrag ||
          child is EditableText ||
          child is DirectDragSurface ||
          child is Draggable ||
          child is GestureDetector &&
              (child.onPanStart != null ||
                  child.onHorizontalDragStart != null ||
                  child.onVerticalDragStart != null ||
                  child.onScaleStart != null) ||
          !touch &&
              (child is SdkActionControl ||
                  child is FocusableActionDetector ||
                  child is GestureDetector &&
                      (child.onTap != null || child.onTapDown != null))) {
        allowed = false;
        return;
      }
      if (element case StatefulElement(state: final ScrollableState state)) {
        final position = state.position;
        if (position.axis == axis &&
            position.hasContentDimensions &&
            position.maxScrollExtent - position.minScrollExtent > 1) {
          allowed = false;
          return;
        }
      }
      element.visitChildElements(visit);
    }

    final root = content.currentContext;
    if (root is! Element) return false;
    visit(root);
    return allowed;
  }

  void end(bool cancelled, Object? event) {
    final gesture = drag;
    drag = null;
    gesture?.finish(
      time: event is PointerEvent ? event.timeStamp.inMicroseconds / 1000 : 0,
      cancelled: cancelled,
    );
  }

  @override
  void didUpdateWidget(DrawerBodySurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) end(true, null);
  }

  @override
  Widget build(BuildContext context) => DirectDragSurface(
    escapeAfterThreshold: true,
    start: (event) {
      final c = widget.controller;
      if (!c.isOpen || c.dragging || !accepts(event)) return false;
      drag = c.beginHandleDrag(
        event.position.dx,
        event.position.dy,
        event.timeStamp.inMicroseconds / 1000,
        mouse: event.kind == PointerDeviceKind.mouse,
        rtl: Directionality.of(context) == TextDirection.rtl,
        visibleExtent: c.motion == null ? null : widget.visibleExtent(),
      );
      return drag != null;
    },
    move: (event) =>
        drag?.move(
          event.position.dx,
          event.position.dy,
          event.timeStamp.inMicroseconds / 1000,
        ) ??
        false,
    endWithEvent: end,
    child: KeyedSubtree(key: content, child: widget.child),
  );
}
