import 'hidden_options.dart';
import 'agent_string_list.dart';
import 'change_request.dart';
import 'controller.dart';
import 'observation.dart';
import 'select.dart';
import 'typeahead.dart';

enum ListboxReason {
  itemPress,
  navigation,
  reset,
  imperative,
  clearPress,
  inputChange,
  escapeKey,
  removePress,

  /// The browser restored the form state it saved, as on going back to the page.
  restore,
}

class ListboxController with ControllerNotifications, HiddenOptions {
  ListboxController(
    Iterable<SelectOption> options, {
    Iterable<String> initial = const [],
    this.multiple = false,
    this.preserveSelectionOrder = false,
    bool? automatic,
    this.deselectable = false,
    this.loop = true,
    this.disabled = false,
    this.readOnly = false,
    this.onChange,
    this.controlled = false,
    this.required = false,
    this.onHighlight,
    Iterable<String>? resetValues,
  }) : _options = List.unmodifiable(options),
       automatic = automatic ?? !multiple {
    final keys = this.options.map((o) => o.value).toSet();
    if (keys.length != this.options.length || keys.contains('')) {
      throw ArgumentError('Expected unique nonempty option values.');
    }
    _enabled = [
      for (final o in this.options)
        if (!o.disabled) o.value,
    ];
    _value = _normalize(initial);
    // Options can mount after the controller, so reset filters when it runs.
    _initial = resetValues == null
        ? _value
        : List.unmodifiable(resetValues.toSet());
    _active = _value.firstOrNull ?? _enabled.firstOrNull;
    _anchor = _value.firstOrNull;
  }
  List<SelectOption> _options;
  List<SelectOption> get options => _options;
  final bool controlled, required;

  /// Keep values in selection order for consumers such as removable chips.
  final bool preserveSelectionOrder;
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
  late final _latest = LatestValue<List<String>>(() => _value);

  /// The values the last controlled change in this tick asked for, and [value]
  /// otherwise. A command that builds on the current value reads it.
  List<String> get latestValue => _latest.pending
      ? List.unmodifiable(_latest.value.where(_enabled.contains))
      : _value;

  /// Follows focus that moved to an enabled option, without selecting it.
  void highlight(String key) {
    if (key == _active || !_enabled.contains(key)) return;
    _focus(key);
    notifyListeners();
  }

  void syncValue(Iterable<String> next) {
    final normalized = _normalize(next);
    _valueRequest.sync(() {
      _latest.clear();
      _applyValue(normalized);
    });
  }

  void _applyValue(List<String> values) {
    if (matchesValue(values)) return;
    _value = values;
    notifyListeners();
  }

  void replaceOptions(Iterable<SelectOption> next) {
    final items = List<SelectOption>.unmodifiable(next);
    final ids = items.map((o) => o.value).toSet();
    if (ids.contains('') || ids.length != items.length) {
      throw ArgumentError('Expected unique nonempty option values.');
    }
    _options = items;
    _enabled = [
      for (final o in items)
        if (!o.disabled) o.value,
    ];
    _value = _normalize(value.where(_enabled.contains));
    if (!_enabled.contains(active)) {
      _focus(value.firstOrNull ?? _enabled.firstOrNull);
    }
    if (!ids.contains(_anchor)) _anchor = null;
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
  final _typeahead = Typeahead();
  String? get active => _active;

  /// Where the next Shift range starts. Null starts it at the focused option.
  String? get anchor => _anchor;

  /// Starts the next range at [key] without changing the selection. A
  /// disabled option can be the anchor: the range then starts after it.
  void setAnchor(String? key) {
    if (key != null && !_options.any((o) => o.value == key)) return;
    _anchor = key;
    _rangeBase = null;
  }

  List<String> get value => _value;
  bool matchesValue(List<String> values) => _same(values, value);
  bool _same(List<String> values, List<String> value) =>
      values.length == value.length &&
      (preserveSelectionOrder
          ? values.indexed.every((entry) => value[entry.$1] == entry.$2)
          : values.every(value.contains));

  List<String> _normalize(Iterable<String> requested) {
    final keys = requested.toSet();
    if (!keys.every(_enabled.contains) || !multiple && keys.length > 1) {
      throw ArgumentError.value(keys, 'selection');
    }
    return List.unmodifiable(
      preserveSelectionOrder ? keys : _enabled.where(keys.contains),
    );
  }

  bool _select(Iterable<String> requested, ListboxReason reason) {
    if ((disabled || readOnly) && reason != ListboxReason.reset) return false;
    final next = _normalize(requested);
    if (_same(next, latestValue)) return false;
    final change = ValueChange(next, reason);
    return _valueRequest.run(
      () {
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlled) {
          _latest.ask(next);
        } else {
          _value = next;
        }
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

  /// Selects [keys] the browser restored into the form, as a native control
  /// takes them: a disabled or read-only list too. Each key has to be an
  /// enabled option. A write a change callback makes meanwhile wins over the
  /// restore. Returns whether the value changed.
  bool restore(Iterable<String> keys) {
    final requested = keys.toSet();
    if (!requested.every(_enabled.contains) ||
        !multiple && requested.length > 1) {
      return false;
    }
    final next = _normalize(requested);
    if (matchesValue(next)) return false;
    final before = _value;
    final change = ValueChange(next, ListboxReason.restore);
    onChange?.call(change);
    if (change.cancelled || !identical(before, _value)) return false;
    if (!controlled) _value = next;
    _anchor = value.firstOrNull;
    _rangeBase = null;
    _focus(_anchor ?? _enabled.firstOrNull);
    notifyListeners();
    return true;
  }

  /// Clears the selection. Returns whether it changed.
  bool clear() => setValue(const []);

  /// Selects every option that can be chosen, in a multiple list. Returns
  /// whether the selection changed.
  bool selectAll() => multiple && setValue(_enabled);

  /// The actions of an agent, which can't choose an option [hides] tells it
  /// may not see.
  Map<String, AgentMethod> observationActions({
    bool Function(String value)? hides,
  }) => {
    'setValue': (args) {
      if (args.length != 1) return false;
      final keys = agentChoiceValues(
        args.single,
        options
            .where(
              (o) => value.contains(o.value) || hides?.call(o.value) != true,
            )
            .map((option) => option.agentItem),
      );
      if (keys == null || !multiple && keys.length > 1) return false;
      return matchesValue(keys) || setValue(keys) && matchesValue(keys);
    },
    'clear': (args) =>
        args.isEmpty && (value.isEmpty || setValue([]) && value.isEmpty),
    if (multiple)
      'selectAll': (args) {
        if (args.isNotEmpty) return false;
        final all = [
          for (final key in _enabled)
            if (value.contains(key) || hides?.call(key) != true) key,
        ];
        return value.length == all.length ||
            setValue(all) && value.length == all.length;
      },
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
    _rangeBase ??= additive ? latestValue.toSet() : {};
    // The range runs over every option, and keeps only those that can be
    // chosen, so one from an anchor that can't be chosen starts after it.
    final all = [for (final o in _options) o.value];
    final a = all.indexOf(_anchor!), b = all.indexOf(key);
    if (a == -1 || b == -1) return false;
    final enabled = _enabled.toSet();
    return _select({
      ..._rangeBase!,
      ...all
          .sublist(a < b ? a : b, (a > b ? a : b) + 1)
          .where(enabled.contains),
    }, reason);
  }

  void press(
    String key, {
    bool shift = false,
    bool modifier = false,
    bool touch = false,
  }) {
    if (disabled || !_enabled.contains(key)) return;
    _typeahead.reset();
    _focus(key);
    if (multiple && shift && !touch) {
      _extend(key, key, !automatic || modifier, ListboxReason.itemPress);
    } else {
      _rangeBase = null;
      _anchor = key;
      // A press toggles in a multiple list; activation only decides whether
      // keyboard focus selects.
      final latest = latestValue;
      if (multiple) {
        _select(
          latest.contains(key)
              ? latest.where((v) => v != key)
              : [...latest, key],
          ListboxReason.itemPress,
        );
      } else {
        _select(
          !multiple && deselectable && latest.contains(key) ? [] : [key],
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
    Duration? elapsed,
    String Function(SelectOption option)? labelForSearch,
  }) {
    if (disabled || _enabled.isEmpty) return false;
    final stops = reachableOptions(_enabled, (value) => value, active);
    if (modifier && key.toLowerCase() == 'a' && !shift && multiple) {
      setValue(
        latestValue.length == _enabled.length ? [] : _enabled,
        reason: ListboxReason.navigation,
      );
      return true;
    }
    final current = stops.indexOf(active ?? '');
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
      if (stops.isEmpty) return false;
      _typeahead.reset();
      final raw = current + delta;
      final next = switch (key) {
        'Home' => 0,
        'End' => stops.length - 1,
        _ =>
          loop && !(shift && multiple) && delta.abs() == 1
              ? raw % stops.length
              : raw.clamp(0, stops.length - 1),
      };
      _highlight(stops[next], shift: shift, modifier: modifier);
      return true;
    }
    final now = _typeahead.time(elapsed);
    if (!modifier &&
        key.runes.length == 1 &&
        (key != ' ' || _typeahead.active(now))) {
      final match = _typeahead.search<SelectOption>(
        key,
        options.where((o) => stops.contains(o.value)).toList(),
        current,
        labelForSearch ?? (o) => o.label,
        now,
      );
      if (match != null) {
        _highlight(match.value, shift: false, modifier: false);
        return true;
      }
    }
    if (key == 'Enter' || key == ' ') {
      press(_active!, shift: shift, modifier: modifier);
      return true;
    }
    return false;
  }
}
