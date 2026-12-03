import 'dart:math' as math;
import 'package:intl/intl.dart';
import 'change_request.dart';
import 'controller.dart';
import 'observation.dart';

enum NumberInputReason {
  inputChange,
  inputCommit,
  stepKey,
  incrementPress,
  decrementPress,
  wheel,
  scrub,
  reset,
  restore,
  imperative,
}

enum NumberInputMode { text, numeric, decimal }

enum NumberStep { normal, large, small }

class NumberInputController with ControllerNotifications {
  NumberInputController({
    double? initial,
    this.min = double.negativeInfinity,
    this.max = double.infinity,
    double? step,
    double? largeStep,
    double? smallStep,
    String locale = 'en',
    NumberFormat? format,
    this.wheel = false,
    this.disabled = false,
    this.readOnly = false,
    this.controlled = false,
    this.onChange,
    this.onCommit,
  }) : _explicitFormat = format != null,
       format = format ?? NumberFormat.decimalPattern(locale) {
    final percent = this.format.multiplier == 100;
    this.step =
        step ??
        (percent
            ? math.pow(10, -2 - this.format.maximumFractionDigits).toDouble()
            : 1);
    this.largeStep = largeStep ?? this.step * 10;
    this.smallStep = smallStep ?? this.step / 10;
    if (min.isNaN ||
        max.isNaN ||
        min == double.infinity ||
        max == double.negativeInfinity ||
        min > max ||
        [
          this.step,
          this.largeStep,
          this.smallStep,
        ].any((s) => !s.isFinite || s <= 0) ||
        initial != null && !initial.isFinite)
      throw ArgumentError('Invalid numeric range, value or step.');
    _initial = initial == null ? null : _snap(initial, this.step);
    _value = _initial;
    _text = display(value);
  }
  final double min, max;
  late final double step, largeStep, smallStep;
  final NumberFormat format;
  final bool _explicitFormat;
  bool get fractionalInput =>
      step % 1 != 0 || _explicitFormat && format.maximumFractionDigits > 0;

  /// iOS number pads lack a minus key. Android numeric pads support signed numbers.
  NumberInputMode inputMode({bool ios = false, bool android = false}) {
    if (min < 0 && ios) return NumberInputMode.text;
    if (min < 0 && android) return NumberInputMode.numeric;
    return fractionalInput ? NumberInputMode.decimal : NumberInputMode.numeric;
  }

  final bool wheel, disabled, readOnly, controlled;
  final void Function(ValueChange<double?, NumberInputReason>)? onChange;
  final void Function(double?, NumberInputReason)? onCommit;
  late final double? _initial;
  double? _value, _start, _requested;
  String _text = '';
  bool _edited = false;
  NumberInputReason? _pending;
  double? get defaultValue => _initial;
  double? get value => _value;
  String get text => _text;
  bool get locked => disabled || readOnly;
  bool get editing => _edited;
  NumberScrubSession? _scrub;
  bool get scrubbing => _scrub != null;
  NumberScrubSession? beginScrub({double pixelsPerStep = 2}) {
    if (locked || scrubbing) return null;
    if (!pixelsPerStep.isFinite || pixelsPerStep <= 0)
      throw ArgumentError.value(pixelsPerStep);
    final session = _scrub = NumberScrubSession._(this, pixelsPerStep);
    notifyListeners();
    return session;
  }

  String display(double? value) => value == null ? '' : format.format(value);
  String get formValue =>
      value == null ? '' : value!.toString().replaceFirst(RegExp(r'\.0$'), '');
  int _focusRequest = 0;
  int get focusRequest => _focusRequest;
  void focus() {
    if (!disabled) {
      _focusRequest++;
      notifyListeners();
    }
  }

  double get _base => min.isFinite ? min : 0;
  double _precise(double value) => double.parse(value.toStringAsPrecision(15));
  double _upper(double grid) => max.isInfinite
      ? max
      : _precise(_base + _precise((max - _base) / grid).floorToDouble() * grid);
  double _snap(double value, double grid) {
    final bounded = value.clamp(min, max);
    final position = _precise((bounded - _base) / grid);
    return _precise(
      (_base + (position + 0.5).floorToDouble() * grid).clamp(
        min,
        _upper(grid),
      ),
    );
  }

  bool atBound(int direction, {NumberStep size = NumberStep.normal}) {
    final current = value;
    if (current == null || direction == 0) return false;
    return direction > 0
        ? current >= _upper(size == NumberStep.small ? smallStep : step)
        : current <= min;
  }

  bool canStep(int direction, {NumberStep size = NumberStep.normal}) =>
      direction != 0 && !locked && !atBound(direction, size: size);
  String _normalized(String raw) {
    final s = format.symbols;
    var text = raw.trim();
    for (final literal in [
      if (format.positivePrefix.contains(format.currencySymbol) ||
          format.positiveSuffix.contains(format.currencySymbol))
        format.currencySymbol,
      format.positivePrefix,
      format.positiveSuffix,
      if (format.multiplier == 100) s.PERCENT,
      s.GROUP_SEP,
    ]) {
      if (literal.isNotEmpty && literal != s.MINUS_SIGN)
        text = text.replaceAll(literal, '');
    }
    text = text
        .replaceAll(s.DECIMAL_SEP, '.')
        .replaceAll(s.MINUS_SIGN, '-')
        .replaceAll(s.PLUS_SIGN, '+')
        .trim();
    final zero = s.ZERO_DIGIT.runes.first;
    if (zero != 48)
      text = String.fromCharCodes(
        text.runes.map((r) => r >= zero && r < zero + 10 ? r - zero + 48 : r),
      );
    return text;
  }

  bool acceptsDraft(String raw) {
    final text = _normalized(raw);
    if (min >= 0 && text.startsWith('-')) return false;
    return RegExp(r'^[+-]?\d*(?:\.\d*)?$').hasMatch(text);
  }

  double? parse(String raw) {
    final text = _normalized(raw);
    if (!RegExp(r'^[+-]?(?:\d+(?:\.\d*)?|\.\d+)$').hasMatch(text)) return null;
    final result = double.tryParse(text);
    return result != null && result.isFinite
        ? result / format.multiplier
        : null;
  }

  final _valueRequest = ChangeRequest();

  bool _change(
    double? next,
    NumberInputReason reason, {
    required bool interaction,
  }) {
    if (next == value) return false;
    final before = value, event = ValueChange(next, reason);
    return _valueRequest.run(
      () {
        onChange?.call(event);
        return !event.cancelled;
      },
      () {
        if (interaction) {
          if (_pending == null) _start = before;
          _pending = reason;
          _requested = next;
        }
        if (!controlled) _value = next;
      },
    );
  }

  void syncValue(double? next) {
    if (next != null && !next.isFinite) throw ArgumentError.value(next);
    _valueRequest.sync(() {
      _value = next;
      if (!_edited) _text = display(next);
      notifyListeners();
    });
  }

  bool setValue(
    double? next, {
    NumberInputReason reason = NumberInputReason.imperative,
  }) {
    if (next != null && !next.isFinite) return false;
    final changed = _change(
      next == null ? null : _snap(next, step),
      reason,
      interaction: false,
    );
    _edited = false;
    _text = display(value);
    notifyListeners();
    return changed;
  }

  bool reset() {
    _pending = null;
    return setValue(_initial, reason: NumberInputReason.reset);
  }

  void type(String next) {
    if (locked) return;
    _edited = true;
    _text = next;
    final parsed = parse(next);
    if (next.trim().isEmpty || parsed != null && parsed >= min && parsed <= max)
      _change(parsed, NumberInputReason.inputChange, interaction: true);
    notifyListeners();
  }

  void endInteraction({NumberInputReason? only}) {
    final reason = _pending;
    if (reason == null || only != null && only != reason) return;
    _pending = null;
    final end = controlled ? _requested : value;
    if (_start != end) onCommit?.call(end, reason);
  }

  void commitText() {
    if (locked) return;
    if (_edited) {
      final parsed = parse(text);
      if (parsed != null || text.trim().isEmpty)
        _change(
          parsed == null ? null : _snap(parsed, step),
          NumberInputReason.inputCommit,
          interaction: true,
        );
    }
    _edited = false;
    _text = display(value);
    notifyListeners();
    endInteraction();
  }

  Map<String, AgentMethod> observationActions() => {
    'increment': agentCommand(() => value, () => stepBy(1)),
    'decrement': agentCommand(() => value, () => stepBy(-1)),
  };

  bool stepBy(
    int steps, {
    NumberStep size = NumberStep.normal,
    NumberInputReason reason = NumberInputReason.imperative,
  }) {
    if (!canStep(steps, size: size)) return false;
    final from = (_edited ? parse(text) ?? value : value) ?? 0;
    final grid = size == NumberStep.small ? smallStep : step;
    final position = _precise((from - _base) / grid);
    final fromGrid = steps > 0
        ? position.floorToDouble()
        : position.ceilToDouble();
    final next = size == NumberStep.large
        ? _snap(from + steps * largeStep, step)
        : _snap(_base + (fromGrid + steps) * grid, grid);
    final changed = _change(
      next,
      reason,
      interaction: reason != NumberInputReason.imperative,
    );
    _edited = false;
    _text = display(value);
    notifyListeners();
    return changed;
  }

  bool key(String key, {bool shift = false, bool alt = false}) {
    if (locked) return false;
    if (key == 'Enter') {
      commitText();
      return false;
    }
    if (alt && !key.startsWith('Arrow')) return false;
    if (key == 'Home' || key == 'End') {
      final bound = key == 'Home' ? min : _upper(step);
      if (!bound.isFinite) return false;
      _change(bound, NumberInputReason.stepKey, interaction: true);
      _edited = false;
      _text = display(value);
      notifyListeners();
      return true;
    }
    final direction = switch (key) {
      'ArrowUp' || 'PageUp' => 1,
      'ArrowDown' || 'PageDown' => -1,
      _ => 0,
    };
    if (direction == 0) return false;
    stepBy(
      direction,
      size: shift || key.startsWith('Page')
          ? NumberStep.large
          : alt
          ? NumberStep.small
          : NumberStep.normal,
      reason: NumberInputReason.stepKey,
    );
    return true;
  }
}

class NumberScrubSession {
  NumberScrubSession._(this.controller, this.pixelsPerStep);
  final NumberInputController controller;
  final double pixelsPerStep;
  double _remainder = 0;
  bool moved = false;
  void move(double delta, {NumberStep size = NumberStep.normal}) {
    if (controller._scrub != this || !delta.isFinite) return;
    _remainder += delta;
    final steps = (_remainder / pixelsPerStep).truncate();
    if (steps == 0) return;
    moved = true;
    _remainder -= steps * pixelsPerStep;
    controller.stepBy(steps, size: size, reason: NumberInputReason.scrub);
  }

  void finish({bool focusOnClick = false}) {
    if (controller._scrub != this) return;
    controller._scrub = null;
    controller.endInteraction(only: NumberInputReason.scrub);
    if (!moved && focusOnClick)
      controller.focus();
    else
      controller.notifyListeners();
  }
}
