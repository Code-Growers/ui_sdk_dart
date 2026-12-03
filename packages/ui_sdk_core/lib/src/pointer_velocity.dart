import 'dart:collection';

/// Estimates release speed in pixels per millisecond from recent pointer samples.
class PointerVelocity {
  final _samples = ListQueue<({double time, double position})>();

  void reset() => _samples.clear();

  void add(double time, double position) {
    if (_samples.isNotEmpty && time <= _samples.last.time) return;
    while (_samples.isNotEmpty &&
        (time - _samples.first.time > 70 || _samples.length >= 20)) {
      _samples.removeFirst();
    }
    _samples.add((time: time, position: position));
  }

  double velocity(double now) {
    final count = _samples.length;
    if (count < 2 || now - _samples.last.time > 40) return 0;
    final newest = _samples.last;
    var time = 0.0, square = 0.0, cube = 0.0, fourth = 0.0;
    var position = 0.0, timePosition = 0.0, squarePosition = 0.0;
    for (final sample in _samples) {
      final t = sample.time - newest.time,
          x = sample.position - newest.position;
      final t2 = t * t;
      time += t;
      square += t2;
      cube += t2 * t;
      fourth += t2 * t2;
      position += x;
      timePosition += t * x;
      squarePosition += t2 * x;
    }
    // Fit x = a + b*t + c*t² with t = 0 at release. The speed there is b.
    final variance = square - time * time / count;
    if (variance <= 0) return 0;
    final covariance = timePosition - time * position / count;
    if (count >= 4) {
      final cross = cube - time * square / count;
      final squareVariance = fourth - square * square / count;
      final determinant = variance * squareVariance - cross * cross;
      if (determinant * count > 1e-9) {
        final squareCovariance = squarePosition - square * position / count;
        return ((covariance * squareVariance - cross * squareCovariance) /
                determinant)
            .clamp(-8, 8);
      }
    }
    // A straight line keeps the direction of a coarse, three-sample drag.
    return (covariance / variance).clamp(-8, 8);
  }
}
