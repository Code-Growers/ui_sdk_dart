import 'dart:async';

enum HoldInput { mouse, touch, pen, keyboard }

class HoldDetails<E> {
  const HoldDetails(this.event, this.input);
  final E event;
  final HoldInput input;
}

typedef HoldEndDetails<E> = ({
  E event,
  HoldInput input,
  bool held,
  bool cancelled,
});

/// Tracks one pointer or key from press to release. Adapters deliver the
/// release event and decide whether the platform should activate the element.
class HoldGesture<E> {
  HoldGesture({
    this.delay = const Duration(milliseconds: 500),
    this.repeat,
    this.tolerance = 10,
    this.disabled,
    this.onPress,
    this.onHold,
  });

  final Duration delay;
  final Duration? repeat;
  final double tolerance;
  final bool Function()? disabled;
  final bool? Function(HoldDetails<E>)? onPress;
  final bool? Function(HoldDetails<E>, int count)? onHold;
  HoldDetails<E>? _press;
  Timer? _timer;
  int _count = 0;
  bool _disposed = false;
  bool get active => _press != null;
  bool get held => _count != 0;
  HoldInput? get input => _press?.input;

  bool start(E event, HoldInput input) {
    if (_disposed || active || disabled?.call() == true) return false;
    final details = HoldDetails(event, input);
    _press = details;
    try {
      if (onPress?.call(details) == false) {
        if (identical(_press, details)) _clear();
        return false;
      }
    } catch (_) {
      if (identical(_press, details)) _clear();
      rethrow;
    }
    if (!identical(_press, details)) return false;
    void tick() {
      if (!identical(_press, details) || disabled?.call() == true) return;
      _count++;
      final again = onHold?.call(details, _count);
      final interval = repeat;
      if (identical(_press, details) &&
          again != false &&
          interval != null &&
          interval > Duration.zero) {
        _timer = Timer(interval, tick);
      }
    }

    _timer = Timer(delay, tick);
    return true;
  }

  /// Movement is measured from the press. Once held, the pointer may travel freely.
  bool exceedsTolerance(double dx, double dy) =>
      active && !held && dx * dx + dy * dy > tolerance * tolerance;

  HoldEndDetails<E>? end(E event, {bool cancelled = false}) {
    final current = _press;
    if (current == null) return null;
    final result = (
      event: event,
      input: current.input,
      held: held,
      cancelled: cancelled,
    );
    _clear();
    return result;
  }

  void _clear() {
    _timer?.cancel();
    _timer = null;
    _press = null;
    _count = 0;
  }

  void dispose() {
    _disposed = true;
    _clear();
  }
}
