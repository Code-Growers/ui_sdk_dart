import 'dart:math' as math;

import 'number_precision.dart';

enum GridRounding { nearest, down, up }

enum NumberStep { normal, large, small }

typedef NumberScrub = ({double value, double? point});

/// Optional stops for a keyboard step or a pointer scrub, in the range's units.
class NumberSnap {
  NumberSnap(Iterable<double> points, {required this.threshold})
    : points = List.unmodifiable(points);
  final List<double> points;
  final double threshold;
}

/// A step grid starts at the minimum, or at zero for an unbounded minimum.
/// A zero step keeps continuous values. Snap points can sit between steps.
class NumberRange {
  const NumberRange({
    required this.min,
    required this.max,
    required this.step,
    this.largeStep,
    this.smallStep,
    this.snap,
  }) : assert(min <= max),
       assert(step >= 0);
  final double min, max, step;
  final double? largeStep, smallStep;
  final NumberSnap? snap;

  double get _base => min.isFinite ? min : 0;

  // A count of steps without floating point noise. Storing the value and the
  // base adds noise in proportion to them, like 2.99999999999997 steps from 36
  // to 36.3, and dividing adds noise cut at the 15 digits a double holds.
  double _count(double value, double grid) {
    final count = (value - _base) / grid;
    if (!count.isFinite) return count;
    final nearest = count.roundToDouble();
    final noise = 2 * _epsilon * (value.abs() + _base.abs()) / grid;
    return (count - nearest).abs() <= noise
        ? nearest
        : double.parse(count.toStringAsPrecision(15));
  }

  static const _epsilon = 2.220446049250313e-16;

  double _gridValue(double count, double grid) {
    final value = _base + count * grid;
    final digits = math.max(decimalsOf(_base), decimalsOf(grid));
    if (digits > 20) return double.parse(value.toStringAsPrecision(15));
    return double.parse(value.toStringAsFixed(digits));
  }

  double maxOnGrid({double? grid}) {
    final unit = grid ?? step;
    if (!max.isFinite || unit <= 0) return max;
    final steps = _count(max, unit).floorToDouble();
    final top = _gridValue(steps, unit);
    return top > max ? _gridValue(steps - 1, unit) : top;
  }

  /// Snaps to the grid without clamping, for the edge of a drawn interval.
  double onGrid(double value, {GridRounding rounding = GridRounding.nearest}) =>
      _onGrid(value, step, rounding);

  double _onGrid(double value, double unit, GridRounding rounding) {
    if (unit <= 0 || !value.isFinite) return value;
    final count = _count(value, unit);
    final lower = count.floorToDouble();
    final tick = switch (rounding) {
      GridRounding.down => lower,
      GridRounding.up => count.ceilToDouble(),
      GridRounding.nearest => count - lower >= .5 ? lower + 1 : lower,
    };
    return _gridValue(tick, unit);
  }

  double snapToStep(double value) => _snap(value, step);

  double _snap(double value, double unit) {
    final bounded = value.clamp(min, max);
    if (unit <= 0 || !bounded.isFinite) return bounded;
    return _onGrid(
      bounded,
      unit,
      GridRounding.nearest,
    ).clamp(min, maxOnGrid(grid: unit));
  }

  /// Moves from an off-grid value to the next grid point in the direction
  /// of travel. A large step stops at the first snap point it passes.
  double stepBy(
    double value,
    int steps, {
    NumberStep size = NumberStep.normal,
    bool useSnap = true,
  }) {
    if (steps == 0) return value;
    final unit = size == NumberStep.small ? smallStep ?? step : step;
    final double next;
    if (size == NumberStep.large) {
      next = snapToStep(value + steps * (largeStep ?? step * 10));
    } else if (unit <= 0) {
      next = (value + steps).clamp(min, max);
    } else {
      final count = _count(value, unit);
      final from = steps > 0 ? count.floorToDouble() : count.ceilToDouble();
      next = _gridValue(from + steps, unit).clamp(min, maxOnGrid(grid: unit));
    }
    final stops = snap;
    if (!useSnap || stops == null) return next;
    final direction = steps.sign;
    double? stop;
    for (final point in stops.points) {
      if ((point - value) * direction > 0 &&
          (point - next) * direction <= stops.threshold &&
          (stop == null || (point - stop) * direction < 0)) {
        stop = point;
      }
    }
    return stop?.clamp(min, max) ?? next;
  }

  /// Finds the nearest stop. With easing, the live value approaches the
  /// stop as the pointer draws closer. The returned point is the release value.
  NumberScrub scrubTo(
    double value, {
    bool useSnap = true,
    bool ease = false,
    double Function(double closeness)? curve,
  }) {
    final stops = snap;
    double? point;
    if (useSnap && stops != null) {
      var nearest = double.infinity;
      for (final candidate in stops.points) {
        final distance = (candidate - value).abs();
        if (distance <= stops.threshold && distance < nearest) {
          nearest = distance;
          point = candidate;
        }
      }
    }
    if (point == null) return (value: snapToStep(value), point: null);
    point = point.clamp(min, max);
    if ((!ease && curve == null) || stops!.threshold <= 0) {
      return (value: point, point: point);
    }
    final closeness = 1 - (point - value).abs() / stops.threshold;
    final pull = curve?.call(closeness) ?? closeness;
    return (
      value: (value + (point - value) * pull).clamp(min, max),
      point: point,
    );
  }
}
