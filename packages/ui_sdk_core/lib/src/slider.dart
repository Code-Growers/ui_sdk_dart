import 'number_format.dart';
import 'number_scale.dart' as scale;
import 'number_keys.dart';
import 'number_range.dart';
import 'number_input.dart' show NumberFormEvent;
import 'change_request.dart';
import 'controller.dart';
import 'change_source.dart';
import 'devtools.dart';

enum SliderReason {
  trackPress,
  drag,
  stepKey,
  accessibilityAdjust,
  reset,
  restore,
  imperative,
}

/// Which part of the thumb meets the track endpoint at minimum and maximum.
enum SliderThumbAlignment { center, edge }

/// The thumb center's travel along one axis, measured at pointer down.
class SliderTravel {
  SliderTravel({
    required double start,
    required double extent,
    required this.vertical,
    required this.rtl,
    double thumbExtent = 0,
  }) : _start = start + thumbExtent / 2,
       _extent = extent - thumbExtent;

  final double _start, _extent;
  final bool vertical, rtl;

  double fractionAt(double x, double y) {
    final point = vertical ? y : x;
    if (_extent <= 0) return 0;
    final fraction = (point - _start) / _extent;
    return vertical || rtl ? 1 - fraction : fraction;
  }
}

enum SliderKey {
  left('ArrowLeft'),
  right('ArrowRight'),
  up('ArrowUp'),
  down('ArrowDown'),
  home('Home'),
  end('End'),
  pageUp('PageUp'),
  pageDown('PageDown');

  const SliderKey(this.eventKey);
  final String eventKey;
}

class SliderChange extends ValueChange<List<double>, SliderReason> {
  SliderChange(super.value, super.reason, this.thumb);
  final int? thumb;
}

/// Owner values can sit between steps. User gestures move on the step grid.
class SliderController with ControllerNotifications {
  SliderController({
    this.min = 0,
    this.max = 100,
    this.step = 1,
    double? largeStep,
    this.minStepsBetweenThumbs = 0,
    List<double>? initial,
    List<double>? defaultValues,
    this.controlled = false,
    this.onChange,
    this.onCommit,
  }) : _hasResetDefault = defaultValues != null,
       largeStep = largeStep ?? step * 10 {
    if (!min.isFinite ||
        !max.isFinite ||
        max < min ||
        !step.isFinite ||
        step <= 0 ||
        !this.largeStep.isFinite ||
        this.largeStep <= 0 ||
        minStepsBetweenThumbs < 0) {
      throw ArgumentError('Invalid slider range or step.');
    }
    final span = (max - min) / step;
    if (!span.isFinite || span > 9007199254740991) {
      throw ArgumentError('Too many steps.');
    }
    final nearest = span.round();
    _end = (span - nearest).abs() < 1e-10 ? nearest : span.floor();
    final start = initial ?? defaultValues ?? [min];
    if (start.isEmpty) throw ArgumentError('Expected at least one thumb.');
    _values = _normalize(start);
    _initial = defaultValues == null
        ? values
        : List.unmodifiable(_normalize(defaultValues));
  }
  final double min, max, step, largeStep;
  late final _range = NumberRange(
    min: min,
    max: max,
    step: step,
    largeStep: largeStep,
  );
  final int minStepsBetweenThumbs;
  final void Function(SliderChange)? onChange, onCommit;
  late final int _end;
  final bool controlled;
  bool _hasResetDefault;
  final _changeRequest = ChangeRequest();
  late List<double> _values;
  late List<double> _initial;
  List<double> get defaultValues => _initial;

  /// Sets the range for subsequent form resets, preserving the current thumbs.
  void setDefault(List<double> values) {
    _initial = List.unmodifiable(_normalize(values));
    _hasResetDefault = true;
  }

  int get length => _values.length;
  int? _lastChangedThumb;
  int? get lastChangedThumb => _lastChangedThumb;

  List<double> _normalize(List<double> input) {
    if (input.isEmpty || input.any((x) => !x.isFinite)) {
      throw ArgumentError.value(input, 'values');
    }
    return input.map((v) => v.clamp(min, max).toDouble()).toList()..sort();
  }

  late final _latest = LatestValue<List<double>>(() => _values);
  bool matches(List<double> other) => _same(other, _values);

  /// Whether the last change in this tick, or the rendered value when none
  /// waits for its owner, differs from [start]. A commit follows only then.
  bool changedFrom(List<double> start) => !_same(start, _latest.value);
  static bool _same(List<double> a, List<double> b) =>
      a.length == b.length &&
      Iterable<int>.generate(a.length).every((i) => a[i] == b[i]);
  void syncValues(List<double> input) {
    final next = _normalize(input);
    _changeRequest.sync(() {
      _latest.clear();
      // A change of zero's sign still reaches the value text, as upstream's.
      if (matches(next) &&
          Iterable<int>.generate(
            length,
          ).every((i) => next[i].isNegative == _values[i].isNegative)) {
        return;
      }
      _values = next;
      if ((_lastChangedThumb ?? -1) >= length) _lastChangedThumb = null;
      notifyListeners();
    });
  }

  double _value(int tick) =>
      double.parse((min + tick * step).toStringAsPrecision(15));
  int _tick(double value) {
    if (!value.isFinite) throw ArgumentError.value(value, 'value');
    return ((value.clamp(min, max) - min) / step).round().clamp(0, _end);
  }

  String formatValue(
    double value, {
    String? locale,
    NumberInputFormat? formatOptions,
  }) => formatNumber(
    value,
    locale: locale,
    options: formatOptions ?? const NumberInputFormat(),
    step: step,
  );

  double valueAt(int index) => _values[index];
  List<double> get values => List.unmodifiable(_values);
  double fraction(int index) =>
      scale.fractionOf(valueAt(index), min: min, max: max);
  double valueForFraction(double fraction) =>
      scale.valueAt(fraction, min: min, max: max);
  (double, double) bounds(int index) => _bounds(_values, index);

  (double, double) _bounds(List<double> values, int index) {
    final end = _value(_end), gap = minStepsBetweenThumbs * step;
    double clean(double value) => double.parse(value.toStringAsPrecision(15));
    final lower = index == 0
        ? min
        : clean(values[index - 1] + gap).clamp(min, end).toDouble();
    final upper = index + 1 == values.length
        ? end
        : clean(values[index + 1] - gap).clamp(lower, end).toDouble();
    return (lower, upper);
  }

  bool _write(List<double> next, SliderReason reason, int? index) {
    if (_same(next, _latest.value)) return false;
    final change = SliderChange(List.unmodifiable(next), reason, index);
    final before = _values;
    final changedThumb = index != null && index != _lastChangedThumb;
    final accepted = _changeRequest.run(
      () {
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (changedThumb) _lastChangedThumb = index;
        if (controlled) {
          _latest.ask(next);
        } else {
          syncValues(next);
        }
      },
    );
    if (accepted && changedThumb && identical(before, _values)) {
      notifyListeners();
    }
    return accepted;
  }

  bool setValues(
    List<double> next, {
    SliderReason reason = SliderReason.imperative,
  }) {
    final sorted = _normalize(next);
    for (var i = 0; i < sorted.length; i++) {
      sorted[i] = _adjustedValue(sorted, i, sorted[i]);
    }
    return _write(sorted, reason, null);
  }

  String get formValue => _values
      .map((v) => v.toString().replaceFirst(RegExp(r'\.0$'), ''))
      .join('/');

  /// Restores every thumb as one change, using the same normalized values
  /// as an imperative write. A malformed entry leaves the entire range alone.
  bool restoreFormValue(String saved) {
    final values = <double>[];
    for (final part in saved.split('/')) {
      final number = double.tryParse(part);
      if (number == null || !number.isFinite) return false;
      values.add(number);
    }
    return setValues(values, reason: SliderReason.restore);
  }

  bool reset() =>
      (!controlled || _hasResetDefault) &&
      _write(_initial, SliderReason.reset, null);

  double adjustedValue(int index, double target) =>
      _adjustedValue(_values, index, target);

  double _adjustedValue(List<double> values, int index, double target) {
    final (lo, hi) = _bounds(values, index);
    return _value(_tick(target)).clamp(lo, hi).toDouble();
  }

  bool move(int index, double target, SliderReason reason) {
    final next = _latest.value.toList();
    next[index] = _adjustedValue(next, index, target);
    return _write(next, reason, index);
  }

  bool key(
    int index,
    SliderKey key, {
    bool rtl = false,
    bool vertical = false,
    bool shift = false,
    SliderReason reason = SliderReason.stepKey,
  }) {
    final latest = _latest.value;
    final (lo, hi) = _bounds(latest, index);
    final command = stepFromKey(
      key.eventKey,
      shift: shift,
      rtl: rtl,
      vertical: vertical,
    )!;
    final target = switch (command) {
      NumberBoundMove(:final bound) => bound == NumberBound.min ? lo : hi,
      NumberStepMove() => command.apply(latest[index], _range),
    };
    return move(index, target, reason);
  }

  /// Names this slider to the devtools.
  String? devId;

  void commit(int index, SliderReason reason) {
    // A controlled value arrives after the event that asked for it, so its
    // commit reports the value just asked for.
    final values = List<double>.unmodifiable(_latest.value);
    final change = SliderChange(values, reason, index);
    onCommit?.call(change);
    SdkDevtools.emit(
      DevEvent(
        type: 'commit',
        component: 'slider',
        id: devId,
        key: 'value',
        value: values,
        reason: devReason(reason),
        source: currentChangeSource,
      ),
    );
  }
}

/// Shared pointer interaction, including thumb choice when two handles overlap.
class SliderDrag {
  SliderDrag(this.controller, double target, {int? thumb, this.onFormEvent})
    : _start = List.unmodifiable(controller._latest.value) {
    var nearest = thumb ?? 0;
    if (thumb == null) {
      for (var i = 1; i < _start.length; i++) {
        if ((_start[i] - target).abs() < (_start[nearest] - target).abs()) {
          nearest = i;
        }
      }
    }
    _origin = _start[nearest];
    _first = _start.indexOf(_origin);
    _last = _start.lastIndexOf(_origin);
    _offset = thumb == null ? 0 : target - _origin;
    if (_first == _last) index = nearest;
    if (thumb == null) update(target, press: true);
  }
  final SliderController controller;

  /// Native form notifications belong to the surface where this gesture began.
  final void Function(NumberFormEvent)? onFormEvent;
  final List<double> _start;
  late final int _first, _last;
  late final double _origin, _offset;
  int? index;
  SliderReason? _changed;
  bool _ended = false;
  int get focusedIndex => index ?? _first;

  /// Restores the start of the gesture through the normal change policy.
  /// A later pointer release has nothing left to commit.
  void cancel() {
    if (_ended) return;
    _ended = true;
    if (controller.length == _start.length) {
      if (controller._write(
        _start,
        _changed ?? SliderReason.trackPress,
        index,
      )) {
        onFormEvent?.call(NumberFormEvent.input);
      }
    }
  }

  /// Keep travel beyond the track until [update] subtracts the grab offset.
  void updateFraction(double fraction) {
    final span = controller.max - controller.min;
    update(controller.min + (fraction.isFinite ? fraction : 0) * span);
  }

  void update(double target, {bool press = false}) {
    if (_ended || controller.length != _start.length) return;
    target -= _offset;
    if (index == null && target == _origin && _first != _last) return;
    final thumb = index ??= target > _origin ? _last : _first;
    final reason = press ? SliderReason.trackPress : SliderReason.drag;
    if (controller.move(thumb, target, reason)) {
      _changed = reason;
      onFormEvent?.call(NumberFormEvent.input);
    }
  }

  /// Ends the gesture now. Renderers rebuilding a locked slider can deliver
  /// its captured commit after the frame, when owners may rebuild again.
  void finish({void Function(void Function())? scheduleCommit}) {
    if (_ended) return;
    _ended = true;
    final notify = controller.onCommit;
    final values = List<double>.unmodifiable(controller._latest.value);
    if (_changed == null || SliderController._same(values, _start)) return;
    final change = SliderChange(values, _changed!, index);
    void deliver() {
      notify?.call(change);
      onFormEvent?.call(NumberFormEvent.change);
    }

    if (scheduleCommit == null) {
      deliver();
    } else {
      scheduleCommit(deliver);
    }
  }
}
