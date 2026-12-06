import 'dart:math' as math;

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

/// The draggable body of a drawer: it hands drags between the drawer and its
/// scrolling content.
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
  _BodyDrag? drag;

  ({bool allowed, ScrollableState? area}) target(PointerDownEvent event) {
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
    ScrollableState? area;
    void visit(Element element) {
      if (!allowed || !path.contains(element.findRenderObject())) return;
      final child = element.widget;
      if (child is SdkDrawerNoDrag ||
          child is EditableText ||
          child is DirectDragSurface ||
          child is Draggable ||
          child is GestureDetector && handlesDrag(child, event.kind) ||
          !touch &&
              (child is SdkActionControl ||
                  child is FocusableActionDetector ||
                  // A roving item, like a list's option or a menu item,
                  // takes its press on tap up.
                  child is GestureDetector &&
                      (child.onTap != null ||
                          child.onTapDown != null ||
                          child.onTapUp != null))) {
        allowed = false;
        return;
      }
      if (element case StatefulElement(state: final ScrollableState state)) {
        final position = state.position;
        if (position.axis == axis &&
            position.hasContentDimensions &&
            position.maxScrollExtent - position.minScrollExtent > 1 &&
            position.physics.shouldAcceptUserOffset(position)) {
          area = state;
        }
      }
      element.visitChildElements(visit);
    }

    final root = content.currentContext;
    if (root is Element) visit(root);
    return (allowed: root is Element && allowed, area: area);
  }

  bool handlesDrag(GestureDetector child, PointerDeviceKind kind) {
    if (child.supportedDevices?.contains(kind) == false) return false;
    return child.onHorizontalDragDown != null ||
        child.onHorizontalDragStart != null ||
        child.onHorizontalDragUpdate != null ||
        child.onHorizontalDragEnd != null ||
        child.onHorizontalDragCancel != null ||
        child.onVerticalDragDown != null ||
        child.onVerticalDragStart != null ||
        child.onVerticalDragUpdate != null ||
        child.onVerticalDragEnd != null ||
        child.onVerticalDragCancel != null ||
        child.onPanDown != null ||
        child.onPanStart != null ||
        child.onPanUpdate != null ||
        child.onPanEnd != null ||
        child.onPanCancel != null ||
        child.onScaleStart != null ||
        child.onScaleUpdate != null ||
        child.onScaleEnd != null;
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
      if (!c.isOpen || c.dragging) return false;
      final hit = target(event);
      if (!hit.allowed) return false;
      drag = _BodyDrag(
        c,
        event,
        hit.area,
        Directionality.of(context) == TextDirection.rtl,
        c.motion == null ? null : widget.visibleExtent(),
      );
      return true;
    },
    claimMove: (event) => drag?.claim(event) ?? false,
    move: (event) {
      drag?.move(event);
      return drag != null;
    },
    endWithEvent: end,
    child: KeyedSubtree(key: content, child: widget.child),
  );
}

class _BodyDrag {
  _BodyDrag(this.c, this.press, this.area, this.rtl, double? visible)
    : velocity = PointerVelocity(horizon: c.physics.velocityHorizon) {
    origin = axis(press.position);
    last = origin;
    velocity.add(time(press), origin);
    if (visible != null && (visible - c.extent).abs() > .5) {
      c.startDrag(visibleExtent: visible);
      resizing = true;
      resume = true;
    }
  }

  final DrawerController c;
  final PointerDownEvent press;
  final ScrollableState? area;
  final bool rtl;
  final PointerVelocity velocity;
  late final double origin;
  late double last;
  bool offAxis = false, resizing = false;

  // Whether the press caught the drawer while it settled and the finger is
  // still within the slop, so a release lets the drawer go on, like a tap on
  // a button in it.
  bool resume = false;
  Drag? scroll;
  late final direction = switch (c.physical(rtl)) {
    DrawerSide.bottom || DrawerSide.right => 1.0,
    _ => -1.0,
  };
  ScrollPosition? get position => area?.mounted == true ? area!.position : null;
  double axis(Offset point) => c.vertical ? point.dy : point.dx;
  double cross(Offset point) => c.vertical ? point.dx : point.dy;
  double time(PointerEvent e) => e.timeStamp.inMicroseconds / 1000;

  // Distance from the edge where the content hands a closing drag to the drawer.
  double distance(ScrollPosition p, {required bool fromStart}) {
    final increasing =
        p.axisDirection == AxisDirection.down ||
        p.axisDirection == AxisDirection.right;
    final startIsMin = increasing == (direction > 0);
    final fromMin = fromStart ? startIsMin : !startIsMin;
    return fromMin
        ? p.pixels - p.minScrollExtent
        : p.maxScrollExtent - p.pixels;
  }

  bool claim(PointerMoveEvent e) {
    if (offAxis || !c.isOpen) return false;
    velocity.add(time(e), axis(e.position));
    if (resizing) return true;
    final along = axis(e.position) - origin,
        across = (cross(e.position) - cross(press.position)).abs();
    final slop = press.kind == PointerDeviceKind.mouse
        ? c.physics.mouseSlop
        : c.physics.touchSlop;
    if (math.max(along.abs(), across) < slop) return false;
    if (across > along.abs()) {
      offAxis = true;
      return false;
    }
    final pos = position;
    if (pos != null && press.kind == PointerDeviceKind.mouse) {
      final expanding = along * direction < 0;
      if (expanding
          ? !c.expandOnScroll || c.extent >= c.resolve(c.ordered.last) - .5
          : distance(pos, fromStart: true) > .5) {
        return false;
      }
    }
    last = origin + along.sign * slop;
    return true;
  }

  void resize(double amount) {
    scroll?.cancel();
    if (!resizing) {
      c.startDrag();
      resizing = true;
    }
    c.dragBy(-direction * amount, rtl: rtl);
  }

  void scrollBy(ScrollPosition p, double amount, PointerMoveEvent e) {
    resume = false;
    scroll ??= p.drag(
      DragStartDetails(
        globalPosition: press.position,
        kind: press.kind,
        sourceTimeStamp: press.timeStamp,
      ),
      () => scroll = null,
    );
    final delta = -direction * amount;
    scroll?.update(
      DragUpdateDetails(
        globalPosition: e.position,
        sourceTimeStamp: e.timeStamp,
        primaryDelta: delta,
        delta: c.vertical ? Offset(0, delta) : Offset(delta, 0),
      ),
    );
  }

  void move(PointerMoveEvent e) {
    if (!c.isOpen || resizing && !c.dragging) return;
    final at = axis(e.position);
    velocity.add(time(e), at);
    final slop = press.kind == PointerDeviceKind.mouse
        ? c.physics.mouseSlop
        : c.physics.touchSlop;
    if (resume &&
        math.max(
              (at - origin).abs(),
              (cross(e.position) - cross(press.position)).abs(),
            ) >=
            slop) {
      resume = false;
    }
    var amount = (last - at) * direction;
    last = at;
    final pos = position;
    if (pos == null) {
      resize(amount);
      return;
    }
    if (amount < 0) {
      final remaining = math.max(0.0, distance(pos, fromStart: true));
      if (remaining > .5) {
        final consumed = math.max(amount, -remaining);
        scrollBy(pos, consumed, e);
        amount -= consumed;
        if (amount == 0) return;
      }
    } else {
      final available = c.resolve(c.ordered.last) - c.extent;
      if (!resizing &&
          (scroll != null || !c.expandOnScroll || available <= .5)) {
        scrollBy(pos, amount, e);
        return;
      }
      if (amount > available &&
          available >= 0 &&
          distance(pos, fromStart: false) > .5) {
        if (available > 0) resize(available);
        scrollBy(pos, amount - available, e);
        return;
      }
    }
    resize(amount);
  }

  void finish({required double time, required bool cancelled}) {
    final speed = cancelled ? 0.0 : velocity.velocity(time);
    final activeScroll = scroll;
    if (activeScroll != null) {
      if (cancelled) {
        activeScroll.cancel();
      } else {
        final px = speed * 1000;
        activeScroll.end(
          DragEndDetails(
            primaryVelocity: px,
            velocity: Velocity(
              pixelsPerSecond: c.vertical ? Offset(0, px) : Offset(px, 0),
            ),
          ),
        );
      }
    }
    if (resizing && c.dragging && resume && !cancelled) {
      c.resumeDrag();
    } else if (resizing && c.dragging) {
      c.endDrag(
        cancel: cancelled,
        velocity: activeScroll == null ? speed : 0,
        rtl: rtl,
      );
    }
  }
}
