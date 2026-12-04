import 'number_range.dart';

enum NumberArrows { all, horizontal, vertical }

sealed class NumberMove {
  const NumberMove();

  /// Applies the move using the range's actual endpoints and step grid.
  double apply(double value, NumberRange range, {bool useSnap = true});
}

enum NumberBound { min, max }

class NumberBoundMove extends NumberMove {
  const NumberBoundMove(this.bound);
  final NumberBound bound;
  @override
  double apply(double value, NumberRange range, {bool useSnap = true}) =>
      bound == NumberBound.min ? range.min : range.maxOnGrid();
}

class NumberStepMove extends NumberMove {
  const NumberStepMove(this.direction, this.size)
    : assert(direction == 1 || direction == -1);
  final int direction;
  final NumberStep size;
  @override
  double apply(double value, NumberRange range, {bool useSnap = true}) =>
      range.stepBy(value, direction, size: size, useSnap: useSnap);
}

/// Interprets an arrow, page or bound key for a numeric control. Editors can
/// reserve one axis for the caret. Composing input is left to the input method.
NumberMove? stepFromKey(
  String key, {
  bool shift = false,
  bool alt = false,
  bool composing = false,
  bool rtl = false,
  bool vertical = false,
  NumberArrows arrows = NumberArrows.all,
}) {
  if (composing) return null;
  switch (key) {
    case 'Home':
      return const NumberBoundMove(NumberBound.min);
    case 'End':
      return const NumberBoundMove(NumberBound.max);
    case 'PageUp':
      return const NumberStepMove(1, NumberStep.large);
    case 'PageDown':
      return const NumberStepMove(-1, NumberStep.large);
  }
  final flip = rtl && !vertical ? -1 : 1;
  final direction = switch (key) {
    'ArrowLeft' when arrows != NumberArrows.vertical => -flip,
    'ArrowRight' when arrows != NumberArrows.vertical => flip,
    'ArrowUp' when arrows != NumberArrows.horizontal => 1,
    'ArrowDown' when arrows != NumberArrows.horizontal => -1,
    _ => 0,
  };
  if (direction == 0) return null;
  return NumberStepMove(
    direction,
    shift
        ? NumberStep.large
        : alt
        ? NumberStep.small
        : NumberStep.normal,
  );
}
