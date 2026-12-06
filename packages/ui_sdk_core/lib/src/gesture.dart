import 'dart:math' as math;

/// Distance in pixels after a release at [velocity] pixels per millisecond,
/// decelerating by [rate] each millisecond.
double projectDistance(double velocity, double rate) =>
    velocity * rate / (1 - rate);

/// Closest resting point for a release. [candidates] are sorted from the
/// smallest to the largest extent. A fling can advance past a midpoint even
/// when its projection would leave it at the current snap point.
int chooseSnapTarget(
  List<double> candidates,
  double extent,
  double velocity, {
  required double rate,
  required double minFlingVelocity,
  required bool skipSnapPoints,
}) {
  final flinging = velocity.abs() >= minFlingVelocity && velocity != 0;
  final projected = extent + (flinging ? projectDistance(velocity, rate) : 0);
  var best = 0;
  for (var i = 1; i < candidates.length; i++) {
    if ((candidates[i] - projected).abs() <
        (candidates[best] - projected).abs()) {
      best = i;
    }
  }
  if (!flinging) return best;
  final beyond = velocity > 0
      ? candidates.indexWhere((point) => point > extent + .5)
      : candidates.lastIndexWhere((point) => point < extent - .5);
  if (beyond < 0) return best;
  if (!skipSnapPoints ||
      (velocity > 0
          ? candidates[best] <= extent + .5
          : candidates[best] >= extent - .5)) {
    return beyond;
  }
  return best;
}

/// Clockwise sector of a stroke, centered on up for sector zero. [start]
/// rotates the directions in turns. A stroke inside [deadZone] returns -1.
int sectorOf(
  double dx,
  double dy,
  int count, {
  double deadZone = 18,
  double start = 0,
}) {
  if (count < 1 || dx.isNaN || dy.isNaN || !start.isFinite) return -1;
  if (deadZone > 0 && dx.abs() < deadZone && dy.abs() < deadZone) {
    final x = dx / deadZone, y = dy / deadZone;
    if (x * x + y * y < 1) return -1;
  }
  final turn = (math.atan2(dx, -dy) / (2 * math.pi) - start) % 1;
  return (turn * count).round() % count;
}
