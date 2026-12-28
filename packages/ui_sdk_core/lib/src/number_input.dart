import 'dart:math' as math;
import 'package:intl/intl.dart';
import 'change_request.dart';
import 'controller.dart';
import 'observation.dart';
import 'number_parse.dart';
import 'number_format.dart';
import 'number_precision.dart';
import 'number_keys.dart';
import 'number_range.dart';

export 'number_format.dart' show NumberInputStyle, NumberInputFormat;
export 'number_range.dart' show NumberStep;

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

enum NumberFormEvent { input, change }

enum NumberInputMode { text, numeric, decimal }

class NumberInputController with ControllerNotifications {
  NumberInputController({
    double? initial,
    // NaN is outside the value domain, leaving null available for an empty default.
    double? defaultValue = double.nan,
    this.min = double.negativeInfinity,
    this.max = double.infinity,
    double? step,
    double? largeStep,
    double? smallStep,
    this.locale,
    NumberFormat? format,
    this.formatOptions,
    this.wheel = false,
    this.disabled = false,
    this.readOnly = false,
    this.controlled = false,
    this.onChange,
    this.onCommit,
  }) : _explicitFormat = format != null,
       _hasDefault = defaultValue?.isNaN != true,
       _format =
           format ??
           (formatOptions ?? const NumberInputFormat()).createFormatter(
             numberDataLocale(locale ?? 'en'),
           ) {
    if (format != null && formatOptions != null) {
      throw ArgumentError('Supply either format or formatOptions.');
    }
    _configuredFractionDigits = this.format.maximumFractionDigits;
    final percent = this.format.multiplier == 100;
    this.step =
        step ??
        (percent
            ? math.pow(10, -2 - this.format.maximumFractionDigits).toDouble()
            : 1);
    this.largeStep = largeStep ?? this.step * 10;
    // A tenth of the step, without binary noise such as 0.7 / 10.
    this.smallStep =
        smallStep ?? double.parse((this.step / 10).toStringAsPrecision(15));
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
        initial != null && !initial.isFinite ||
        defaultValue?.isInfinite == true) {
      throw ArgumentError('Invalid numeric range, value or step.');
    }
    if (!_explicitFormat) {
      _setPrecision();
    }
    _initial = _hasDefault ? defaultValue : initial;
    _value = initial ?? (controlled ? null : _initial);
    _text = _shown(value);
  }
  final double min, max;
  late final double step, largeStep, smallStep;
  final String? locale;
  String _inheritedLocale = 'en';
  String get _displayLocale =>
      locale ?? (_explicitFormat ? format.locale : _inheritedLocale);
  bool get inheritsLocale => locale == null && !_explicitFormat;
  final NumberInputFormat? formatOptions;
  late int _configuredFractionDigits;
  NumberFormat _format;
  NumberFormat get format => _format;

  void _setPrecision() {
    if (format.significantDigitsInUse ||
        formatOptions?.maximumFractionDigits != null ||
        formatOptions?.maximumSignificantDigits != null) {
      return;
    }
    showStepPrecision(format, step);
    showStepPrecision(format, smallStep);
  }

  /// Uses the surrounding language for the default formatter. A locale or
  /// formatter supplied by the caller always takes precedence.
  void setInheritedLocale(String? language) {
    if (!inheritsLocale) return;
    final next = language == null || language.isEmpty ? 'en' : language;
    if (_inheritedLocale == next) return;
    _inheritedLocale = next;
    final resolved = numberDataLocale(next);
    if (format.locale != resolved) {
      _format = (formatOptions ?? const NumberInputFormat()).createFormatter(
        resolved,
      );
      _configuredFractionDigits = format.maximumFractionDigits;
      _setPrecision();
    }
    if (!_edited) _text = _shown(value);
    notifyListeners();
  }

  final bool _explicitFormat;
  bool get fractionalInput =>
      step % 1 != 0 ||
      (_explicitFormat
          ? format.maximumFractionDigits > 0
          : formatOptions != null &&
                !format.significantDigitsInUse &&
                _configuredFractionDigits > 0);

  /// iOS number pads lack a minus key. Android numeric pads support signed numbers.
  NumberInputMode inputMode({bool ios = false, bool android = false}) {
    if (min < 0 && ios) return NumberInputMode.text;
    if (min < 0 && android) return NumberInputMode.numeric;
    return fractionalInput ? NumberInputMode.decimal : NumberInputMode.numeric;
  }

  final bool wheel, disabled, readOnly, controlled;
  final void Function(ValueChange<double?, NumberInputReason>)? onChange;
  final void Function(double?, NumberInputReason)? onCommit;
  bool _hasDefault;
  double? _initial;
  double? _value, _start;
  String _text = '';
  bool _edited = false;
  NumberInputReason? _pending;
  late final _latest = LatestValue<double?>(() => _value);
  double? get defaultValue => _initial;

  /// Sets the value for subsequent form resets, including an empty field.
  void setDefault(double? value) {
    if (value != null && !value.isFinite) {
      throw ArgumentError.value(value, 'value');
    }
    _initial = value;
    _hasDefault = true;
  }

  double? get value => _value;
  String get text => _text;
  final _disabledForms = <Object>{};
  bool get isDisabled => disabled || _disabledForms.isNotEmpty;
  bool get locked => isDisabled || readOnly;

  /// Tracks each mounted field so external scrub handles see the same state
  /// as the editor. A renderer releases its entry when it detaches.
  void setFormDisabled(Object field, bool disabled) {
    final wasDisabled = isDisabled;
    if (disabled) {
      _disabledForms.add(field);
    } else {
      _disabledForms.remove(field);
    }
    if (wasDisabled != isDisabled) notifyListeners();
  }

  bool get editing => _edited;
  NumberScrubSession? _scrub;
  bool get scrubbing => _scrub != null;
  NumberScrubSession? beginScrub({double pixelsPerStep = 2}) {
    if (locked || scrubbing) return null;
    if (!pixelsPerStep.isFinite || pixelsPerStep <= 0) {
      throw ArgumentError.value(pixelsPerStep);
    }
    final session = _scrub = NumberScrubSession._(this, pixelsPerStep);
    notifyListeners();
    return session;
  }

  double get _displayStep =>
      decimalsOf(smallStep) > decimalsOf(step) ? smallStep : step;

  String display(double? value) {
    if (_explicitFormat ||
        formatOptions != null &&
            formatOptions.runtimeType != NumberInputFormat) {
      return formatNumber(value, format: format.format);
    }
    return formatNumber(
      value,
      locale: _displayLocale,
      options: formatOptions ?? const NumberInputFormat(),
      step: _displayStep,
    );
  }

  bool _focused = false;

  /// Shows the value without group separators while the editor has focus, so
  /// typing or deleting a digit leaves none where the locale wouldn't write it.
  /// Text being edited stays as it is. Renderers call this as focus moves.
  void setFocused(bool focused) {
    if (_focused == focused) return;
    _focused = focused;
    if (!_edited) _text = _shown(value);
    notifyListeners();
  }

  String _shown(double? value) =>
      _focused ? displayUngrouped(value) : display(value);

  /// The text of [value] without group separators, as a focused editor shows it.
  String displayUngrouped(double? value) {
    final text = display(value);
    if (value == null) return text;
    if (_parseOptions case final options?
        when options.runtimeType == NumberInputFormat) {
      final parts = formatNumberToParts(
        value,
        locale: _displayLocale,
        options: options,
        step: _displayStep,
      );
      return parts.any((part) => part.type == 'group')
          ? parts.where((p) => p.type != 'group').map((p) => p.value).join()
          : text;
    }
    final group = RegExp.escape(format.symbols.GROUP_SEP);
    return text.replaceAll(
      RegExp('(?<=\\p{Nd})$group(?=\\p{Nd})', unicode: true),
      '',
    );
  }

  String get formValue =>
      value == null ? '' : value!.toString().replaceFirst(RegExp(r'\.0$'), '');
  int _focusRequest = 0;
  int get focusRequest => _focusRequest;
  void focus() {
    if (!isDisabled) {
      _focusRequest++;
      notifyListeners();
    }
  }

  late final _range = NumberRange(
    min: min,
    max: max,
    step: step,
    largeStep: largeStep,
    smallStep: smallStep,
  );

  bool atBound(int direction, {NumberStep size = NumberStep.normal}) =>
      _atBound(value, direction, size);
  bool _atBound(double? current, int direction, NumberStep size) {
    if (current == null || direction == 0) return false;
    return direction > 0
        ? current >=
              _range.maxOnGrid(
                grid: size == NumberStep.small ? smallStep : step,
              )
        : current <= min;
  }

  bool canStep(int direction, {NumberStep size = NumberStep.normal}) =>
      direction != 0 && !locked && !atBound(direction, size: size);
  NumberInputFormat? get _parseOptions =>
      _explicitFormat ? null : formatOptions ?? const NumberInputFormat();

  bool acceptsDraft(String raw) => isPartialNumber(
    raw,
    locale: _displayLocale,
    format: format,
    options: _parseOptions,
    allowNegative: min < 0,
  );
  double? parse(String raw) => parseNumber(
    raw,
    locale: _displayLocale,
    format: format,
    options: _parseOptions,
  );

  final _formListeners = <void Function(NumberFormEvent)>{};

  /// Mirrors native input on each accepted edit and change on a net commit.
  void Function() listenFormEvents(void Function(NumberFormEvent) callback) {
    _formListeners.add(callback);
    return () => _formListeners.remove(callback);
  }

  void _formEvent(NumberFormEvent event) {
    for (final listener in _formListeners.toList()) {
      if (_formListeners.contains(listener)) listener(event);
    }
  }

  final _valueRequest = SupersedingChangeRequest<double?>((a, b) => a == b);

  bool _change(
    double? next,
    NumberInputReason reason, {
    required bool interaction,
  }) {
    final before = _latest.value, event = ValueChange(next, reason);
    final done = _valueRequest.run(
      next,
      () {
        onChange?.call(event);
        return !event.cancelled;
      },
      () {
        if (controlled) {
          _latest.ask(next);
        } else {
          _value = next;
        }
      },
      unchanged: next == before,
    );
    // A replacement inside onChange can supply the final value. The original
    // user interaction still owns the eventual release or blur.
    if (done && interaction) {
      if (_pending == null) _start = before;
      _pending = reason;
      _formEvent(NumberFormEvent.input);
    }
    return done;
  }

  void syncValue(double? next) {
    if (next != null && !next.isFinite) throw ArgumentError.value(next);
    _valueRequest.sync(() {
      _latest.clear();
      if (next == _value) return;
      _value = next;
      if (!_edited || parse(_text) != next) {
        _edited = false;
        _text = _shown(next);
      }
      notifyListeners();
    });
  }

  bool setValue(
    double? next, {
    NumberInputReason reason = NumberInputReason.imperative,
  }) {
    if (next != null && !next.isFinite) return false;
    final changed = _change(
      next == null ? null : _range.snapToStep(next),
      reason,
      interaction: false,
    );
    _edited = false;
    _text = _shown(value);
    notifyListeners();
    return changed;
  }

  /// Restores the serialized numeric form value. The empty string clears the
  /// field. Keep the saved number independent of the current display locale.
  bool restoreFormValue(String saved) {
    final number = double.tryParse(saved);
    if (saved.isNotEmpty && (number == null || !number.isFinite)) return false;
    return setValue(number, reason: NumberInputReason.restore);
  }

  bool reset() {
    if (controlled && !_hasDefault) return false;
    _edited = false;
    _pending = null;
    final changed = _change(
      _initial,
      NumberInputReason.reset,
      interaction: false,
    );
    _text = _shown(value);
    notifyListeners();
    return changed;
  }

  void type(String next) {
    if (locked) return;
    _edited = true;
    _text = next;
    final parsed = parse(next);
    if (next.trim().isEmpty ||
        parsed != null && parsed >= min && parsed <= max) {
      _change(parsed, NumberInputReason.inputChange, interaction: true);
    }
    notifyListeners();
  }

  void endInteraction({NumberInputReason? only}) =>
      _commit(_latest.value, only: only);

  /// Ends a step button press, like [endInteraction]. A controlled value
  /// arrives after the event that asked for it, so a press that steps and
  /// ends in one event, like a key's press or a tap, commits what it asked
  /// for.
  void endPress(NumberInputReason reason) =>
      _commit(_latest.value, only: reason);

  void _commit(double? end, {NumberInputReason? only}) {
    final reason = _pending;
    if (reason == null || only != null && only != reason) return;
    _pending = null;
    if (_start != end) {
      onCommit?.call(end, reason);
      _formEvent(NumberFormEvent.change);
    }
  }

  void commitText() {
    if (locked) return;
    var asked = _latest.value;
    if (_edited) {
      _edited = false;
      final parsed = parse(text);
      if (parsed != null || text.trim().isEmpty) {
        final next = parsed == null ? null : _range.snapToStep(parsed);
        if (next != asked &&
            _change(next, NumberInputReason.inputCommit, interaction: true)) {
          asked = next;
        }
      }
    }
    _text = _shown(value);
    notifyListeners();
    _commit(controlled ? asked : value);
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
    final latest = _latest.value;
    if (steps == 0 || locked || _atBound(latest, steps, size)) return false;
    final from =
        (!_edited
            ? latest
            : text.trim().isEmpty
            ? null
            : parse(text) ?? latest) ??
        0.0;
    final next = _range.stepBy(from, steps, size: size);
    final changed = _change(
      next,
      reason,
      interaction: reason != NumberInputReason.imperative,
    );
    if (changed && reason == NumberInputReason.imperative) {
      _formEvent(NumberFormEvent.input);
    }
    _edited = false;
    _text = _shown(value);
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
    final move = stepFromKey(
      key,
      shift: shift,
      alt: alt,
      arrows: NumberArrows.vertical,
    );
    if (move == null) return false;
    if (move is NumberBoundMove) {
      final bound = move.apply(value ?? 0, _range);
      if (!bound.isFinite) return false;
      _change(bound, NumberInputReason.stepKey, interaction: true);
      _edited = false;
      _text = _shown(value);
      notifyListeners();
      return true;
    }
    if (move is NumberStepMove) {
      stepBy(
        move.direction,
        size: move.size,
        reason: NumberInputReason.stepKey,
      );
    }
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

  void finish({bool focusOnClick = false, bool? dragged}) {
    if (controller._scrub != this) return;
    controller._scrub = null;
    controller.endInteraction(only: NumberInputReason.scrub);
    if (focusOnClick && !(dragged ?? moved)) {
      controller.focus();
    } else {
      controller.notifyListeners();
    }
  }
}
