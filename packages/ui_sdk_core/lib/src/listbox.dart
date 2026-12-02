import 'agent_string_list.dart';
import 'change_request.dart';
import 'controller.dart';
import 'observation.dart';
import 'select.dart';

enum ListboxReason { itemPress, navigation, reset, imperative }

class ListboxController with ControllerNotifications {
  ListboxController(
    Iterable<SelectOption> options, {
    Iterable<String> initial = const [],
    this.multiple = false,
    bool? automatic,
    this.deselectable = false,
    this.loop = true,
    this.disabled = false,
    this.readOnly = false,
    this.onChange,
    this.controlled = false,
    this.required = false,
    this.onHighlight,
  }) : _options = List.unmodifiable(options),
       automatic = automatic ?? !multiple {
    final keys = this.options.map((o) => o.value).toSet();
    if (keys.length != this.options.length || keys.contains(''))
      throw ArgumentError('Expected unique nonempty option values.');
    _enabled = [
      for (final o in this.options)
        if (!o.disabled) o.value,
    ];
    _initial = _normalize(initial);
    _value = _initial;
    _active = _initial.firstOrNull ?? _enabled.firstOrNull;
    _anchor = _initial.firstOrNull;
  }
  List<SelectOption> _options;
  List<SelectOption> get options => _options;
  final bool controlled, required;
  final void Function(String? value, int index)? onHighlight;
  void _focus(String? next) {
    if (next == _active) return;
    _active = next;
    onHighlight?.call(
      next,
      options.indexWhere((option) => option.value == next),
    );
  }

  final _valueRequest = ChangeRequest();
  void syncValue(Iterable<String> next) {
    final normalized = _normalize(next);
    _valueRequest.sync(() => _applyValue(normalized));
  }

  void _applyValue(List<String> values) {
    if (values.length == value.length && values.every(value.contains)) return;
    _value = values;
    notifyListeners();
  }

  void replaceOptions(Iterable<SelectOption> next) {
    final items = List<SelectOption>.unmodifiable(next);
    final ids = items.map((o) => o.value).toSet();
    if (ids.contains('') || ids.length != items.length)
      throw ArgumentError('Expected unique nonempty option values.');
    _options = items;
    _enabled = [
      for (final o in items)
        if (!o.disabled) o.value,
    ];
    _value = _normalize(value.where(_enabled.contains));
    if (!_enabled.contains(active))
      _focus(value.firstOrNull ?? _enabled.firstOrNull);
    if (!_enabled.contains(_anchor)) _anchor = null;
    _rangeBase = null;
    notifyListeners();
  }

  final bool multiple, automatic, deselectable, loop, disabled, readOnly;
  final void Function(ValueChange<List<String>, ListboxReason>)? onChange;
  late List<String> _enabled;
  late final List<String> _initial;
  late List<String> _value;
  String? _active, _anchor;
  Set<String>? _rangeBase;
  String _prefix = '';
  Duration? _lastKey;
  String? get active => _active;
  List<String> get value => _value;
  List<String> _normalize(Iterable<String> requested) {
    final keys = requested.toSet();
    if (!keys.every(_enabled.contains) || !multiple && keys.length > 1)
      throw ArgumentError.value(keys, 'selection');
    return List.unmodifiable(_enabled.where(keys.contains));
  }

  bool _select(Iterable<String> requested, ListboxReason reason) {
    if ((disabled || readOnly) && reason != ListboxReason.reset) return false;
    final next = _normalize(requested);
    if (next.length == value.length && next.every(value.contains)) return false;
    final change = ValueChange(next, reason);
    return _valueRequest.run(
      () {
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (!controlled) _value = next;
      },
    );
  }

  bool setValue(
    Iterable<String> next, {
    ListboxReason reason = ListboxReason.imperative,
  }) {
    if (!_select(next, reason)) return false;
    _anchor = value.firstOrNull;
    _rangeBase = null;
    _focus(_anchor ?? _enabled.firstOrNull);
    notifyListeners();
    return true;
  }

  Map<String, AgentMethod> observationActions() => {
    'setValue': (args) {
      final keys = args.length == 1 ? agentStringList(args.single) : null;
      if (keys == null ||
          keys.toSet().length != keys.length ||
          !keys.every(_enabled.contains) ||
          !multiple && keys.length > 1)
        return false;
      bool applied() =>
          keys.length == value.length && keys.every(value.contains);
      return applied() || setValue(keys) && applied();
    },
    'clear': (args) =>
        args.isEmpty && (value.isEmpty || setValue([]) && value.isEmpty),
    if (multiple)
      'selectAll': (args) =>
          args.isEmpty &&
          (value.length == _enabled.length ||
              setValue(_enabled) && value.length == _enabled.length),
  };

  bool reset() =>
      setValue(_initial.where(_enabled.contains), reason: ListboxReason.reset);
  bool _extend(
    String key,
    String fallback,
    bool additive,
    ListboxReason reason,
  ) {
    _anchor ??= fallback;
    _rangeBase ??= additive ? value.toSet() : {};
    final a = _enabled.indexOf(_anchor!), b = _enabled.indexOf(key);
    return _select({
      ..._rangeBase!,
      ..._enabled.sublist(a < b ? a : b, (a > b ? a : b) + 1),
    }, reason);
  }

  void _resetTyping() {
    _prefix = '';
    _lastKey = null;
  }

  void press(
    String key, {
    bool shift = false,
    bool modifier = false,
    bool touch = false,
  }) {
    if (disabled || !_enabled.contains(key)) return;
    _resetTyping();
    _focus(key);
    if (multiple && shift && !touch) {
      _extend(key, key, !automatic || modifier, ListboxReason.itemPress);
    } else {
      _rangeBase = null;
      _anchor = key;
      if (multiple && (!automatic || modifier || touch)) {
        _select(
          value.contains(key) ? value.where((v) => v != key) : [...value, key],
          ListboxReason.itemPress,
        );
      } else {
        _select(
          !multiple && deselectable && value.contains(key) ? [] : [key],
          ListboxReason.itemPress,
        );
      }
    }
    notifyListeners();
  }

  void _highlight(String key, {required bool shift, required bool modifier}) {
    final old = _active;
    _focus(key);
    if (shift && multiple) {
      _extend(
        key,
        old ?? key,
        !automatic || modifier,
        ListboxReason.navigation,
      );
    } else {
      _rangeBase = null;
      if (automatic && !modifier) {
        _select([key], ListboxReason.navigation);
        _anchor = key;
      }
    }
    notifyListeners();
  }

  bool handleKey(
    String key, {
    bool shift = false,
    bool modifier = false,
    bool horizontal = false,
    bool rtl = false,
    Duration elapsed = Duration.zero,
  }) {
    if (disabled || _enabled.isEmpty) return false;
    if (modifier && key.toLowerCase() == 'a' && !shift && multiple) {
      setValue(
        value.length == _enabled.length ? [] : _enabled,
        reason: ListboxReason.navigation,
      );
      return true;
    }
    final current = _enabled.indexOf(active ?? '');
    final delta = switch (key) {
      'PageDown' => 10,
      'PageUp' => -10,
      'ArrowDown' when !horizontal => 1,
      'ArrowUp' when !horizontal => -1,
      'ArrowRight' when horizontal => rtl ? -1 : 1,
      'ArrowLeft' when horizontal => rtl ? 1 : -1,
      _ => 0,
    };
    if (key == 'Home' || key == 'End' || delta != 0) {
      _resetTyping();
      final raw = current + delta;
      final next = switch (key) {
        'Home' => 0,
        'End' => _enabled.length - 1,
        _ =>
          loop && !(shift && multiple) && delta.abs() == 1
              ? raw % _enabled.length
              : raw.clamp(0, _enabled.length - 1),
      };
      _highlight(_enabled[next], shift: shift, modifier: modifier);
      return true;
    }
    final continuing =
        _lastKey != null &&
        elapsed - _lastKey! < const Duration(milliseconds: 700);
    if (!modifier && key.runes.length == 1 && (key != ' ' || continuing)) {
      final letter = key.toLowerCase();
      final cycle = continuing && _prefix == letter;
      final prefix = continuing && !cycle ? _prefix + letter : letter;
      final start = current + (continuing && !cycle ? 0 : 1);
      for (var i = 0; i < _enabled.length; i++) {
        final candidate = _enabled[(start + i) % _enabled.length];
        if (options
            .firstWhere((o) => o.value == candidate)
            .label
            .toLowerCase()
            .startsWith(prefix)) {
          _lastKey = elapsed;
          _prefix = prefix;
          _highlight(candidate, shift: false, modifier: false);
          return true;
        }
      }
    }
    if (key == 'Enter' || key == ' ') {
      press(_active!, shift: shift, modifier: modifier);
      return true;
    }
    return false;
  }
}
