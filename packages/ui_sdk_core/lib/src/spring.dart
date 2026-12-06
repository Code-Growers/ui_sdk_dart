import 'dart:math' as math;

/// A damped spring, measured in pixels and milliseconds. The response is the
/// period of the undamped oscillator in seconds.
class SpringMotion {
  SpringMotion({
    required this.from,
    required this.to,
    required double response,
    required double dampingRatio,
    double initialVelocity = 0,
  }) {
    if (!response.isFinite ||
        response <= 0 ||
        !dampingRatio.isFinite ||
        dampingRatio < 0 ||
        !from.isFinite ||
        !to.isFinite ||
        !initialVelocity.isFinite) {
      throw ArgumentError(
        'Expected finite spring parameters and a positive response.',
      );
    }
    final omega = 2 * math.pi / (response * 1000),
        x = from - to,
        v = initialVelocity;
    if ((dampingRatio - 1).abs() < 1e-6) {
      final b = v + omega * x;
      _position = (t) => math.exp(-omega * t) * (x + b * t);
      _velocity = (t) => math.exp(-omega * t) * (b - omega * (x + b * t));
    } else if (dampingRatio < 1) {
      final decay = dampingRatio * omega,
          damped = omega * math.sqrt(1 - dampingRatio * dampingRatio);
      final b = (v + decay * x) / damped;
      _position = (t) =>
          math.exp(-decay * t) *
          (x * math.cos(damped * t) + b * math.sin(damped * t));
      _velocity = (t) =>
          math.exp(-decay * t) *
          ((b * damped - decay * x) * math.cos(damped * t) -
              (x * damped + decay * b) * math.sin(damped * t));
    } else {
      final root = math.sqrt(dampingRatio * dampingRatio - 1);
      final fast = -omega * (dampingRatio + root),
          slow = -omega * (dampingRatio - root);
      final slowWeight = (v - fast * x) / (slow - fast),
          fastWeight = x - slowWeight;
      _position = (t) =>
          slowWeight * math.exp(slow * t) + fastWeight * math.exp(fast * t);
      _velocity = (t) =>
          slowWeight * slow * math.exp(slow * t) +
          fastWeight * fast * math.exp(fast * t);
    }
  }
  final double from, to;
  late final double Function(double) _position, _velocity;
  double position(double milliseconds) => to + _position(milliseconds);
  double velocity(double milliseconds) => _velocity(milliseconds);
  late final Duration duration = _settle();
  Duration _settle() {
    for (var t = 0; t < 10000; t++) {
      if (_position(t.toDouble()).abs() <= .5 &&
          _velocity(t.toDouble()).abs() <= .02) {
        return Duration(milliseconds: t);
      }
    }
    return const Duration(seconds: 10);
  }

  double progress(double t) => t <= 0
      ? 0
      : t >= 1 || from == to
      ? 1
      : 1 + _position(t * duration.inMilliseconds) / (to - from);
  late final String cssEasing = _css();
  String _css() {
    // No distance, no progress to ease: callers sample positions instead.
    if ((to - from).abs() < 1e-6) return 'linear';
    final steps = math.max(1, (duration.inMilliseconds * 0.12).ceil());
    String stop(double value) {
      final rounded = (value * 10000).round() / 10000;
      return rounded == rounded.truncateToDouble()
          ? rounded.toInt().toString()
          : rounded.toString();
    }

    return 'linear(${[for (var i = 0; i <= steps; i++) stop(progress(i / steps))].join(', ')})';
  }
}

double rubberBand(
  double travel,
  double dimension, {
  double coefficient = .55,
}) => travel <= 0 || dimension <= 0 || coefficient <= 0
    ? 0
    : (1 - 1 / (travel * coefficient / dimension + 1)) * dimension;

/// Finger travel corresponding to a displayed rubber-band displacement.
double rubberBandInverse(
  double shown,
  double dimension, {
  double coefficient = .55,
}) {
  if (shown <= 0 || dimension <= 0 || coefficient <= 0) return 0;
  final ratio = math.min(shown / dimension, .999999);
  return (1 / (1 - ratio) - 1) * dimension / coefficient;
}

/// Fraction of the finger's velocity visible at this point in the band.
double rubberBandSlope(
  double travel,
  double dimension, {
  double coefficient = .55,
}) {
  if (travel <= 0) return 1;
  if (dimension <= 0 || coefficient <= 0) return 0;
  final base = 1 + travel * coefficient / dimension;
  return coefficient / (base * base);
}
