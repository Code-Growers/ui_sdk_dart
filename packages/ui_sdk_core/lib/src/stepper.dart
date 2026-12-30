import 'change_request.dart';
import 'change_source.dart';
import 'controller.dart';

enum StepperOrientation { horizontal, vertical }

enum StepperStatus { complete, current, upcoming }

enum StepperReason {
  itemPress,
  nextPress,
  previousPress,
  itemRemoved,
  imperative,
}

class StepperChange extends ValueChange<String?, StepperReason> {
  StepperChange(super.value, super.reason)
    : source = resolveChangeSource(
        programmatic: reason == StepperReason.imperative,
      );
  final ChangeSource source;
}

class StepperItem {
  const StepperItem(
    this.value,
    this.title, {
    this.description,
    this.disabled = false,
    this.completed = false,
    this.confirm,
  });
  final String value, title;
  final String? description;

  /// What a person must approve before an agent enters or leaves this step, like "Leaves the order review".
  final String? confirm;
  final bool disabled, completed;
}

/// Runs a sequence of steps. A controlled owner acknowledges changes with
/// [syncValue]. Call [updateItems] when the order or completion flags change.
class StepperController with ControllerNotifications {
  StepperController({
    required Iterable<StepperItem> items,
    String? initial,
    this.controlled = false,
    this.onValueChange,
    this.orientation = StepperOrientation.horizontal,
    this.linear = true,
    this.loop = true,
  }) : _items = _checked(items),
       _value = initial;

  static List<StepperItem> _checked(Iterable<StepperItem> items) {
    final list = List<StepperItem>.unmodifiable(items);
    if (list.map((i) => i.value).toSet().length != list.length) {
      throw ArgumentError('Step values must be unique');
    }
    return list;
  }

  final bool controlled, linear, loop;
  final StepperOrientation orientation;
  final void Function(StepperChange)? onValueChange;
  final _request = ChangeRequest();
  List<StepperItem> _items;
  List<StepperItem> get items => _items;
  String? _value, _fallback, _stop;

  /// Null selects the first step implicitly.
  String? get value => _value;
  int _index(String? key) => items.indexWhere((item) => item.value == key);
  late final _latest = LatestValue<String?>(() => _value);
  String? get current => _currentFor(value);
  String? _currentFor(String? value) => _index(value) >= 0
      ? value
      : _index(_fallback) >= 0
      ? _fallback
      : items.firstOrNull?.value;
  String? get tabStop => _index(_stop) >= 0 ? _stop : current;
  int _focusRequest = 0;
  int get focusRequest => _focusRequest;

  /// Requests focus on the rendered step that currently holds the tab stop.
  void focus() {
    if (tabStop == null) return;
    _focusRequest++;
    notifyListeners();
  }

  void focused(String? key) {
    if (key != null && _index(key) < 0) return;
    if (_stop == key) return;
    _stop = key;
    notifyListeners();
  }

  void updateItems(Iterable<StepperItem> next) {
    final before = items;
    final at = _index(value);
    _items = _checked(next);
    if (_index(_stop) < 0) _stop = null;
    if (at >= 0 && _index(value) < 0) {
      bool enabled(String key) {
        final index = _index(key);
        return index >= 0 && !items[index].disabled;
      }

      _fallback =
          before
              .take(at)
              .toList()
              .reversed
              .map((i) => i.value)
              .where(enabled)
              .firstOrNull ??
          items.where((i) => !i.disabled).firstOrNull?.value;
      _stop = null;
      if (!controlled && _change(_fallback, StepperReason.itemRemoved)) return;
    }
    notifyListeners();
  }

  StepperStatus status(String key) {
    if (key == current) return StepperStatus.current;
    final at = _index(key);
    return at >= 0 && (at < _index(current) || items[at].completed)
        ? StepperStatus.complete
        : StepperStatus.upcoming;
  }

  bool reachable(String key) => _reachable(key, current);
  bool _reachable(String key, String? current) {
    final at = _index(key);
    if (at < 0 || items[at].disabled) return false;
    if (linear) {
      for (var i = _index(current) + 1; i < at; i++) {
        if (!items[i].disabled && !items[i].completed) return false;
      }
    }
    return true;
  }

  String? _neighbor(int by, String? current) {
    for (var i = _index(current) + by; i >= 0 && i < items.length; i += by) {
      if (!items[i].disabled) return items[i].value;
    }
    return null;
  }

  bool get hasNext => _neighbor(1, current) != null;
  bool get hasPrevious => _neighbor(-1, current) != null;
  bool next({StepperReason reason = StepperReason.imperative}) =>
      _move(1, reason);
  bool previous({StepperReason reason = StepperReason.imperative}) =>
      _move(-1, reason);

  /// The step [next] (1) or [previous] (-1) would go to now, or null.
  String? toward(int by) => _neighbor(by, _currentFor(_latest.value));
  bool _move(int by, StepperReason reason) {
    final target = toward(by);
    return target != null && setValue(target, reason: reason);
  }

  bool setValue(
    String key, {
    StepperReason reason = StepperReason.imperative,
  }) =>
      key != _latest.value &&
      _reachable(key, _currentFor(_latest.value)) &&
      _change(key, reason);
  bool _change(String? key, StepperReason reason) => _request.run(
    () {
      final change = StepperChange(key, reason);
      withChangeSource(change.source, () => onValueChange?.call(change));
      return !change.cancelled;
    },
    () {
      if (controlled) {
        _latest.ask(key);
      } else {
        _place(key);
      }
    },
  );
  void syncValue(String? key) => _request.sync(() => _place(key));
  void _place(String? key) {
    _latest.clear();
    if (key == value) return;
    _value = key;
    _fallback = _stop = null;
    notifyListeners();
  }

  /// Arrow navigation includes disabled steps so their titles can be heard.
  String? focusTarget(String from, String key, {bool rtl = false}) {
    final index = _index(from);
    if (index < 0) return null;
    final horizontal = orientation == StepperOrientation.horizontal;
    final target = switch (key) {
      'Home' => 0,
      'End' => items.length - 1,
      'ArrowLeft' when horizontal => index + (rtl ? 1 : -1),
      'ArrowRight' when horizontal => index + (rtl ? -1 : 1),
      'ArrowUp' when !horizontal => index - 1,
      'ArrowDown' when !horizontal => index + 1,
      _ => null,
    };
    if (target == null || !loop && (target < 0 || target >= items.length)) {
      return null;
    }
    return items[target % items.length].value;
  }
}
