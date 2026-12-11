import 'controller.dart';
import 'radio.dart';

int _partsPerStar(double step) => (1 / step).clamp(1, 10000).round();

List<double> ratingItemValues(int index, {double step = 1}) {
  if (index < 1 || !step.isFinite || step <= 0) {
    throw ArgumentError('Expected a positive star index and step.');
  }
  final parts = _partsPerStar(step);
  return [
    for (var part = 1; part <= parts; part++)
      double.parse((index - 1 + part / parts).toStringAsFixed(4)),
  ];
}

typedef RatingItemState = ({
  int index,
  double fill,
  bool checked,
  bool highlighted,
  bool disabled,
  bool readOnly,
});

/// One radio per selectable score. Static averages may fall between scores.
class RatingController with ControllerNotifications {
  RatingController({
    this.max = 5,
    double step = 1,
    double? initial,
    this.readOnly = false,
    bool disabled = false,
    bool deselectable = false,
    bool controlled = false,
    bool loop = false,
    this.previewOnHover = true,
    void Function(ValueChange<double?, RadioReason>)? onChange,
  }) {
    if (max < 1 || !step.isFinite || step <= 0) {
      throw ArgumentError('Expected a positive maximum and step.');
    }
    this.step = step;
    final scores = <double>[
      for (var i = 1; i <= max; i++) ...ratingItemValues(i, step: step),
    ];
    if (initial != null &&
        (!initial.isFinite || initial < 0 || initial > max)) {
      throw ArgumentError.value(initial, 'initial');
    }
    _average = readOnly ? initial : null;
    radio = RadioController(
      scores,
      initial: readOnly ? null : initial,
      readOnly: readOnly,
      disabled: disabled,
      controlled: controlled,
      acceptsUnlistedValue: (value) =>
          value.isFinite && value >= 0 && value <= max,
      parseRequestedValue: _requestedScore,
      deselectable: deselectable,
      loop: loop,
      onChange: onChange,
    )..addListener(notifyListeners);
  }
  final int max;
  late final double step;
  final bool readOnly;
  bool previewOnHover;
  late final RadioController<double> radio;
  List<double> get scores => radio.items;
  double? _average, _highlight;
  double? get value => readOnly ? _average : radio.value;
  double? get highlighted => _highlight;
  double? _requestedScore(Object input) {
    if (input is! num ||
        !input.isFinite ||
        input < -1e-4 ||
        input > max + 1e-4) {
      return null;
    }
    final parts = _partsPerStar(step);
    final score = double.parse(
      ((input * parts).round() / parts).toStringAsFixed(4),
    );
    return (score - input).abs() < 1e-4 && score >= 0 && score <= max
        ? score
        : null;
  }

  double fill(int star) =>
      ((highlighted ?? value ?? 0) - (star - 1)).clamp(0, 1).toDouble();
  RatingItemState itemState(int index) => (
    index: index,
    fill: fill(index),
    checked: value?.ceil() == index,
    highlighted: highlighted != null && index <= highlighted!.ceil(),
    disabled: radio.disabled,
    readOnly: readOnly,
  );
  bool setValue(double? value) => radio.setValue(value);
  void syncValue(double? next) {
    if (!readOnly) {
      radio.syncValue(next);
      return;
    }
    if (next != null && (!next.isFinite || next < 0 || next > max)) {
      throw ArgumentError.value(next);
    }
    if (next == _average) return;
    _average = next;
    notifyListeners();
  }

  void focus() => radio.focus();
  void preview(double? value) {
    if (readOnly ||
        radio.disabled ||
        (value != null && !previewOnHover) ||
        _highlight == value ||
        value != null && !radio.items.contains(value)) {
      return;
    }
    _highlight = value;
    notifyListeners();
  }
}

String defaultRatingLabel(double value, int max) {
  final text = value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
  return '$text ${value == 1 ? 'star' : 'stars'}';
}
