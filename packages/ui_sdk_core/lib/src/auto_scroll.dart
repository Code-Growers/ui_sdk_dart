import 'dart:math' as math;

import 'canvas_viewport.dart';

/// Scrollable areas under the pointer are visited from innermost to outermost.
typedef AutoScrollTarget<T> = ({
  T scroller,
  CanvasRect bounds,
  bool horizontal,
  bool vertical,
});

/// Physical pixel displacement from this scroller's position when the drag first moved it.
typedef AutoScrollDistance<T> = ({T scroller, double x, double y});

/// Frame-driven edge scrolling shared by the browser and Flutter drag adapters.
abstract class DragAutoScroller<T extends Object> {
  DragAutoScroller({
    this.edge = 48,
    this.speed = 18,
    this.inset,
    this.onScroll,
  });

  final double edge, speed;
  final ViewportPadding? Function(T scroller)? inset;
  final void Function(List<AutoScrollDistance<T>> scrolled)? onScroll;

  Iterable<AutoScrollTarget<T>> targetsAt(CanvasPoint point);
  CanvasPoint? positionOf(T scroller);
  void scrollBy(T scroller, double x, double y);
  int scheduleFrame(void Function() run);
  void cancelFrame(int frame);

  CanvasPoint? _point;
  int? _frame;
  final _starts = <T, CanvasPoint>{};

  /// Update the drag location in viewport coordinates, including points beyond its edges.
  void update(double x, double y) {
    _point = (x: x, y: y);
    _frame ??= scheduleFrame(_tick);
  }

  /// Call on drop, cancellation or disposal. The same scroller can then start a new drag.
  void stop() {
    _point = null;
    if (_frame case final frame?) cancelFrame(frame);
    _frame = null;
    _starts.clear();
  }

  double _velocity(double at, double start, double end) {
    final band = math.min(edge, (end - start) / 3);
    if (band < 0) return 0;
    if (at < start + band) {
      return -speed * math.min(1, (start + band - at) / band);
    }
    if (at > end - band) return speed * math.min(1, (at - end + band) / band);
    return 0;
  }

  void _tick() {
    _frame = null;
    final point = _point;
    if (point == null) return;
    var movedX = false, movedY = false;
    for (final target in targetsAt(point)) {
      final box = target.bounds;
      final x =
          !movedX &&
          target.horizontal &&
          point.y >= box.top &&
          point.y <= box.bottom;
      final y =
          !movedY &&
          target.vertical &&
          point.x >= box.left &&
          point.x <= box.right;
      if (!x && !y) continue;
      final pad = inset?.call(target.scroller) ?? const ViewportPadding();
      final dx = x
          ? _velocity(point.x, box.left + pad.left, box.right - pad.right)
          : 0.0;
      final dy = y
          ? _velocity(point.y, box.top + pad.top, box.bottom - pad.bottom)
          : 0.0;
      if (dx == 0 && dy == 0) continue;
      final before = positionOf(target.scroller);
      if (before == null) continue;
      _starts.putIfAbsent(target.scroller, () => before);
      scrollBy(target.scroller, dx, dy);
      final after = positionOf(target.scroller);
      if (after == null) continue;
      movedX |= dx != 0 && after.x != before.x;
      movedY |= dy != 0 && after.y != before.y;
      if (movedX && movedY) break;
    }
    if (!movedX && !movedY) return;
    onScroll?.call(
      List.unmodifiable([
        for (final entry in _starts.entries)
          if (positionOf(entry.key) case final at?)
            (
              scroller: entry.key,
              x: at.x - entry.value.x,
              y: at.y - entry.value.y,
            ),
      ]),
    );
    if (_point != null) _frame ??= scheduleFrame(_tick);
  }
}
