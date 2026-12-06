import 'canvas_viewport.dart';
import 'roving_focus.dart';

/// A box on screen, like a renderer's bounding rect.
typedef SpatialRect = CanvasRect;

const _arrows = <String, (double, double)>{
  'ArrowUp': (0, -1),
  'ArrowDown': (0, 1),
  'ArrowLeft': (-1, 0),
  'ArrowRight': (1, 0),
};

/// The key of the box nearest [from] in [direction], `(1, 0)` for right, or
/// null when none lies that way. Boxes inside a 45° cone come first, and
/// distance to the side counts double, so a box straight ahead beats a
/// closer one off to the side.
String? nearestInDirection(
  SpatialRect from,
  Iterable<({String key, SpatialRect rect})> candidates,
  (double, double) direction,
) {
  final (dx, dy) = direction;
  final cx = (from.left + from.right) / 2, cy = (from.top + from.bottom) / 2;
  ({String key, double score, bool cone})? best;
  for (final (:key, :rect) in candidates) {
    final x = (rect.left + rect.right) / 2 - cx;
    final y = (rect.top + rect.bottom) / 2 - cy;
    final ahead = x * dx + y * dy;
    if (ahead <= 0) continue;
    final aside = (dx != 0 ? y : x).abs();
    final cone = aside <= ahead;
    final score = ahead + aside * 2;
    if (best == null ||
        cone && !best.cone ||
        cone == best.cone && score < best.score) {
      best = (key: key, score: score, cone: cone);
    }
  }
  return best?.key;
}

/// A `move` for [RovingFocus] that sends each arrow to the nearest item on
/// screen in its direction, for layouts that aren't a line or a regular
/// grid. Home and End go to the first and last item. Directions are
/// physical, so Left is left in either reading direction. Arrows with Alt,
/// Control or Command are left alone, for a component's own shortcuts.
String? Function(RovingKey, RovingMoveContext<P, E>)
spatialMove<P, E extends Object>({
  required SpatialRect Function(E element, String key) rect,
}) => (press, context) {
  if (press.alt || press.control || press.meta) return null;
  final items = context.items, from = context.from;
  if (press.key == 'Home') return items.firstOrNull?.key;
  if (press.key == 'End') return items.lastOrNull?.key;
  final direction = _arrows[press.key];
  if (direction == null) return null;
  return nearestInDirection(rect(from.element, from.key), [
    for (final item in items)
      if (item.key != from.key)
        (key: item.key, rect: rect(item.element, item.key)),
  ], direction);
};

/// The scroll offset along one axis that brings a span starting at [start]
/// with length [size] into a [viewport] scrolled to [scroll], or [scroll]
/// itself when the span already shows. The span stays [before] and [after]
/// clear of the edges, like scroll-padding, and the offset never goes below 0.
double scrollToShow(
  double scroll,
  double viewport,
  double start,
  double size, {
  double before = 0,
  double after = 0,
}) {
  if (start - before < scroll) {
    return (start - before).clamp(0, double.infinity);
  }
  if (start + size + after > scroll + viewport) {
    return (start + size + after - viewport).clamp(0, double.infinity);
  }
  return scroll;
}
