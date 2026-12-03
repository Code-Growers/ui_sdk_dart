import 'dart:async';

/// Steps immediately, waits [delay], then steps every [interval] while held.
/// A false step or calling the returned release callback stops the timer.
void Function() repeatWhileHeld(
  bool Function() step, {
  Duration delay = const Duration(milliseconds: 400),
  Duration interval = const Duration(milliseconds: 60),
}) {
  Timer? timer;
  var released = false;
  void tick(Duration wait) {
    timer = Timer(wait, () {
      if (!released && step() && !released) tick(interval);
    });
  }

  if (step()) tick(delay);
  return () {
    released = true;
    timer?.cancel();
  };
}

/// Tracks one repeating press. A short touch or pen press steps on release.
/// Moving outside pauses repeats while the original press remains active.
class RepeatPress {
  RepeatPress({
    required this.deferTap,
    required this.step,
    this.disabled,
    this.onHold,
  });

  final bool deferTap;
  final bool Function() step;
  final bool Function()? disabled;
  final void Function()? onHold;
  bool get held => _held;
  bool inside = true;
  bool _started = false, _held = false, _ended = false;
  void Function()? _stop;

  void start() {
    if (_started || _ended) return;
    _started = true;
    var first = true, stopped = false;
    final stop = repeatWhileHeld(() {
      if (_ended || disabled?.call() == true) return false;
      if (first) {
        first = false;
        if (!deferTap) stopped = !step();
        return !_ended;
      } else if (!_held) {
        _held = true;
        onHold?.call();
      }
      return !_ended && (!inside || !stopped && step());
    });
    if (_ended) {
      stop();
    } else {
      _stop = stop;
    }
  }

  /// A tap may use release-time modifiers. A held press never steps on release.
  void end({bool cancelled = false, void Function()? tap}) {
    if (_ended) return;
    _ended = true;
    _stop?.call();
    _stop = null;
    if (_started &&
        deferTap &&
        !_held &&
        !cancelled &&
        inside &&
        disabled?.call() != true) {
      if (tap == null) {
        step();
      } else {
        tap();
      }
    }
  }
}
