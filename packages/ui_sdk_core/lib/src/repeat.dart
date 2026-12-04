import 'hold.dart';

enum RepeatInput { mouse, touch, pen, keyboard, click }

typedef RepeatDetails<E> = ({E event, RepeatInput input, int count});

/// Counts the steps of one press. A mouse or key acts immediately, while a
/// short touch or pen press acts on release. Holding outside pauses the steps.
class RepeatSequence<E> {
  RepeatSequence(HoldInput input, this.onStep)
    : input = RepeatInput.values.byName(input.name);

  final RepeatInput input;
  final bool? Function(RepeatDetails<E>)? onStep;
  bool inside = true;
  bool _started = false, _stopped = false, _ended = false;
  int _count = 0;
  bool get _deferTap => input == RepeatInput.touch || input == RepeatInput.pen;
  void press(E event) {
    if (_started || _ended) return;
    _started = true;
    if (!_deferTap) _step(event);
  }

  bool hold(E event) => _started && !_ended && (!inside || _step(event));

  bool _step(E event) {
    if (_stopped) return false;
    _count++;
    _stopped =
        onStep?.call((event: event, input: input, count: _count)) == false;
    return !_stopped;
  }

  RepeatDetails<E> end(
    E event, {
    required bool held,
    required bool cancelled,
    required bool disabled,
  }) {
    final tap =
        _started &&
        !_ended &&
        _deferTap &&
        inside &&
        !held &&
        !cancelled &&
        !disabled;
    _ended = true;
    if (tap) _step(event);
    return (event: event, input: input, count: _count);
  }
}
