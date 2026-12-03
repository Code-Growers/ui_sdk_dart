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
