import 'dart:typed_data';

/// Fits the speed at the newest sample in ascending timestamp order.
/// The optional range uses an inclusive [start] and an exclusive [end].
double leastSquaresVelocity(
  List<double> times,
  List<double> positions, {
  int start = 0,
  int? end,
}) {
  final limit = RangeError.checkValidRange(start, end, times.length);
  RangeError.checkValidRange(start, limit, positions.length);
  return _fit(times, positions, start, limit - start);
}

double _fit(List<double> times, List<double> positions, int start, int count) {
  if (count < 2) return 0;
  final newest = (start + count - 1) % times.length;
  var time = 0.0, square = 0.0, cube = 0.0, fourth = 0.0;
  var position = 0.0, timePosition = 0.0, squarePosition = 0.0;
  var index = start;
  for (var i = 0; i < count; i++) {
    final t = times[index] - times[newest],
        x = positions[index] - positions[newest];
    final t2 = t * t;
    time += t;
    square += t2;
    cube += t2 * t;
    fourth += t2 * t2;
    position += x;
    timePosition += t * x;
    squarePosition += t2 * x;
    if (++index == times.length) index = 0;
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
      return (covariance * squareVariance - cross * squareCovariance) /
          determinant;
    }
  }
  // A straight line keeps the direction of a coarse, three-sample drag.
  return covariance / variance;
}

/// Estimates release speed in pixels per millisecond. [horizon] controls how
/// many milliseconds of motion contribute. [staleAfter] is the maximum time
/// since the last move before the pointer counts as stopped.
class PointerVelocity {
  PointerVelocity({
    this.horizon = 70,
    this.staleAfter = 40,
    this.maxSpeed = 8,
    int capacity = 20,
  }) : _times = Float64List(capacity),
       _positions = Float64List(capacity) {
    if (!(horizon >= 0 && staleAfter >= 0 && maxSpeed >= 0)) {
      throw ArgumentError('Velocity limits must be nonnegative.');
    }
  }
  final double horizon, staleAfter, maxSpeed;
  final Float64List _times, _positions;
  int _start = 0, _count = 0;
  int get capacity => _times.length;
  int get _newest => (_start + _count - 1) % capacity;

  void reset() {
    _start = 0;
    _count = 0;
  }

  void add(double time, double position) {
    if (capacity == 0 ||
        !time.isFinite ||
        !position.isFinite ||
        _count > 0 && time <= _times[_newest]) {
      return;
    }
    while (_count > 0 &&
        (time - _times[_start] > horizon || _count == capacity)) {
      _start = (_start + 1) % capacity;
      _count--;
    }
    final index = (_start + _count) % capacity;
    _times[index] = time;
    _positions[index] = position;
    _count++;
  }

  double velocity(double now) {
    if (_count < 2 || now - _times[_newest] > staleAfter) return 0;
    return _fit(_times, _positions, _start, _count).clamp(-maxSpeed, maxSpeed);
  }
}
