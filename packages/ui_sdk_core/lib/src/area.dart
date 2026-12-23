import 'change_request.dart';
import 'controller.dart';
import 'number_range.dart';

typedef AreaValue = ({double x, double y});

enum AreaReason { trackPress, drag, stepKey, imperative }

class AreaAxis extends NumberRange {
  const AreaAxis({super.min = 0, super.max = 1, super.step = .01, this.label});
  final String? label;

  double fraction(double n) => max == min ? 0 : (n - min) / (max - min);
  double at(double fraction) => min + fraction.clamp(0, 1) * (max - min);
}

class AreaChange extends ValueChange<AreaValue, AreaReason> {
  AreaChange(super.value, super.reason, this.event);
  final Object? event;
}

/// A two-dimensional slider. Each axis has its own bounds and step. Positive
/// y runs upwards, and positive x follows the reading direction.
class AreaController with ControllerNotifications {
  AreaController({
    this.x = const AreaAxis(),
    this.y = const AreaAxis(),
    AreaValue? initial,
    bool disabled = false,
    this.controlled = false,
    this.valueText,
    this.onChange,
    this.onCommit,
  }) : _disabled = disabled {
    if (![
          x.min,
          x.max,
          x.step,
          y.min,
          y.max,
          y.step,
        ].every((v) => v.isFinite) ||
        x.min > x.max ||
        y.min > y.max ||
        x.step < 0 ||
        y.step < 0) {
      throw ArgumentError('Area axes require finite bounds and steps.');
    }
    _value = _bounded(initial ?? (x: x.min, y: y.min));
  }

  final AreaAxis x, y;
  final bool controlled;
  final String Function(AreaValue)? valueText;
  final void Function(AreaChange)? onChange, onCommit;
  final _request = ChangeRequest();
  late AreaValue _value;
  AreaValue get value => _value;
  late final _latest = LatestValue<AreaValue>(() => _value);
  AreaValue get fractions => (x: x.fraction(value.x), y: y.fraction(value.y));
  String get description => describe(value);
  String describe(AreaValue value) {
    final f = (x: x.fraction(value.x), y: y.fraction(value.y));
    return valueText?.call(value) ??
        '${x.label ?? "X"} ${(f.x * 100).round()}%, ${y.label ?? "Y"} ${(f.y * 100).round()}%';
  }

  bool _disabled;
  bool get disabled => _disabled;
  set disabled(bool next) {
    if (next == _disabled) return;
    _disabled = next;
    if (next) _drag?.end();
    notifyListeners();
  }

  AreaValue _bounded(AreaValue next) {
    if (!next.x.isFinite || !next.y.isFinite) throw ArgumentError.value(next);
    return (x: next.x.clamp(x.min, x.max), y: next.y.clamp(y.min, y.max));
  }

  void syncValue(AreaValue next) {
    final bounded = _bounded(next);
    _request.sync(() {
      _latest.clear();
      if (_value == bounded) return;
      _value = bounded;
      notifyListeners();
    });
  }

  bool setValue(AreaValue next) => _set(next, AreaReason.imperative, null);

  bool _set(AreaValue point, AreaReason reason, Object? event) {
    final bounded = _bounded(point);
    final next = (x: x.snapToStep(bounded.x), y: y.snapToStep(bounded.y));
    if (next == _latest.value) return false;
    final change = AreaChange(next, reason, event);
    return _request.run(
      () {
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlled) {
          _latest.ask(next);
        } else {
          syncValue(next);
        }
      },
    );
  }

  AreaValue pointAt(
    double left,
    double top,
    double width,
    double height, {
    bool rtl = false,
  }) {
    final fx = width > 0 ? left / width : 0.0;
    return (
      x: x.at(rtl ? 1 - fx : fx),
      y: y.at(height > 0 ? 1 - top / height : 0),
    );
  }

  AreaDrag? _drag;
  AreaDrag? beginDrag(AreaValue point, {Object? event}) {
    if (disabled || _drag != null) return null;
    final drag = _drag = AreaDrag._(this);
    try {
      _set(point, AreaReason.trackPress, event);
    } catch (_) {
      drag.detach();
      rethrow;
    }
    return drag;
  }

  bool key(
    String key, {
    bool shift = false,
    bool rtl = false,
    bool modified = false,
    Object? event,
  }) {
    if (disabled || modified) return false;
    final factor = shift ? 10 : 1, value = _latest.value;
    final dx = x.step * factor * (rtl ? -1 : 1);
    final dy = y.step * factor;
    final next = switch (key) {
      'ArrowRight' => (x: value.x + dx, y: value.y),
      'ArrowLeft' => (x: value.x - dx, y: value.y),
      'ArrowUp' => (x: value.x, y: value.y + dy),
      'ArrowDown' => (x: value.x, y: value.y - dy),
      'Home' => (x: x.min, y: value.y),
      'End' => (x: x.max, y: value.y),
      'PageUp' => (x: value.x, y: value.y + (y.max - y.min) / 10),
      'PageDown' => (x: value.x, y: value.y - (y.max - y.min) / 10),
      _ => null,
    };
    if (next == null) return false;
    if (_set(next, AreaReason.stepKey, event)) {
      onCommit?.call(AreaChange(_latest.value, AreaReason.stepKey, event));
    }
    return true;
  }
}

/// One pointer press, including a press that stays in place. A release
/// commits the current value and names the last accepted input.
class AreaDrag {
  AreaDrag._(this._owner);
  final AreaController _owner;
  AreaReason _reason = AreaReason.trackPress;
  bool get active => identical(this, _owner._drag);
  bool move(AreaValue next, {Object? event}) {
    if (!active || !_owner._set(next, AreaReason.drag, event)) return false;
    _reason = AreaReason.drag;
    return true;
  }

  void end({Object? event}) {
    if (!active) return;
    detach();
    _owner.onCommit?.call(AreaChange(_owner._latest.value, _reason, event));
  }

  void detach() {
    if (active) _owner._drag = null;
  }
}
