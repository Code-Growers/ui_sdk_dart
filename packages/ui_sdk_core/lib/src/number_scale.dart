import 'dart:math' as math;

/// Maps numeric values into an evenly spaced coordinate system and back.
class NumberScale {
  const NumberScale({required this.to, required this.from});
  final double Function(double) to, from;
  static double _identity(double value) => value;
  static const linear = NumberScale(to: _identity, from: _identity);

  /// A logarithmic scale requires positive bounds.
  static const log = NumberScale(to: math.log, from: math.exp);
}

/// The relative position of a value between the bounds, limited to 0 through 1.
double fractionOf(
  double value, {
  required double min,
  required double max,
  NumberScale scale = NumberScale.linear,
}) {
  if (value.isNaN) return 0;
  final low = scale.to(min);
  final fraction =
      (scale.to(value.clamp(min, max)) - low) / (scale.to(max) - low);
  return fraction.isFinite ? fraction.clamp(0, 1) : 0;
}

/// Converts a position to a value on the scale before snapping to a step.
double valueAt(
  double fraction, {
  required double min,
  required double max,
  NumberScale scale = NumberScale.linear,
}) {
  if (fraction.isNaN) return double.nan;
  final low = scale.to(min);
  final value = scale.from(low + fraction.clamp(0, 1) * (scale.to(max) - low));
  return value.isNaN ? value : value.clamp(min, max);
}

/// Wraps a value into the loop from [min] up to, but excluding, [max], as an
/// angle or a carousel index does. An empty loop gives [min].
double wrap(double value, double min, double max) {
  final span = max - min;
  if (!(span > 0) || !value.isFinite) return min;
  return min + (value - min) % span;
}
