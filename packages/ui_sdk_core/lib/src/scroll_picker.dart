import 'dart:math' as math;

/// Rounds half up, as JavaScript's `Math.round` does.
int _round(double value) => (value + .5).floor();

/// Where [at] falls among the option [centers], ascending, as a fractional
/// index: 2 at the third option's center, 2.5 halfway to the fourth. Past
/// either end it carries on at the spacing of the last two.
double pickerPosition(List<double> centers, double at) {
  final last = centers.length - 1;
  if (last < 1) return 0;
  var low = 0, high = last - 1;
  while (low < high) {
    final middle = (low + high + 1) >> 1;
    if (centers[middle] <= at) {
      low = middle;
    } else {
      high = middle - 1;
    }
  }
  final span = centers[low + 1] - centers[low];
  return span > 0 ? low + (at - centers[low]) / span : low.toDouble();
}

/// The enabled index nearest [position], a fractional index from
/// [pickerPosition], or -1 when every option is disabled.
int nearestEnabled(
  double position,
  int count,
  bool Function(int index) isDisabled,
) {
  final start = math.min(math.max(_round(position), 0), count - 1);
  final lean = position >= start ? 1 : -1;
  for (var distance = 0; distance < count; distance++) {
    final near = start + distance * lean;
    if (near >= 0 && near < count && !isDisabled(near)) return near;
    final far = start - distance * lean;
    if (far >= 0 && far < count && !isDisabled(far)) return far;
  }
  return -1;
}
