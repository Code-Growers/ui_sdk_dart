import 'change_request.dart';
import 'controller.dart';
import 'observation.dart';

enum RadioReason { itemPress, listNavigation, reset, restore, imperative }

class RadioController<T extends Object> with ControllerNotifications {
  RadioController(
    Iterable<T> items, {
    T? initial,
    T? defaultValue,
    Set<T> disabledItems = const {},
    this.disabled = false,
    this.readOnly = false,
    this.loop = true,
    this.controlled = false,
    this.deselectable = false,
    this.onChange,
    this.acceptsUnlistedValue,
    this.parseRequestedValue,
  }) : items = List.unmodifiable(items),
       disabledItems = Set.unmodifiable(disabledItems),
       _initial = defaultValue ?? initial,
       _explicitDefault = defaultValue != null,
       _value = initial ?? (controlled ? null : defaultValue) {
    final known = this.items.toSet();
    if (defaultValue != null &&
        !known.contains(defaultValue) &&
        acceptsUnlistedValue?.call(defaultValue) != true) {
      throw ArgumentError.value(defaultValue);
    }
    if (known.length != this.items.length ||
        !known.containsAll(disabledItems) ||
        initial != null &&
            !known.contains(initial) &&
            acceptsUnlistedValue?.call(initial) != true) {
      throw ArgumentError('Expected unique items and known selection values.');
    }
  }
  final List<T> items;
  final Set<T> disabledItems;
  final bool disabled, readOnly, loop, deselectable, controlled;
  final void Function(ValueChange<T?, RadioReason>)? onChange;
  final bool Function(T)? acceptsUnlistedValue;

  /// Converts a non-null requested value to its selectable value. A null
  /// result refuses the request. Owner-supplied values still use [syncValue].
  final T? Function(Object)? parseRequestedValue;

  Object? normalizeObservationValue(Object? input) {
    final parse = parseRequestedValue;
    if (input == null || parse == null) return input;
    // Keep an invalid input distinct from an explicit request to clear.
    return parse(input) ?? (throw const FormatException('Unknown choice.'));
  }

  void bindObservation(
    ValueObservationBinding<T?> binding,
    ObservationRegistry? registry, {
    required String component,
    required String label,
    required Iterable<MapEntry<T, AgentItem>> Function() choices,
    required bool Function() locked,
    String? Function()? resolveLabel,
    List<String> Function()? resolveSections,
  }) {
    Object? resolve(Object? input) {
      if (input == null) return null;
      final rows = choices().toList();
      // Controls with an explicit input contract (such as numeric ratings)
      // must validate the original argument before any string lookup.
      if (parseRequestedValue == null &&
          input is String &&
          !(input is T && items.contains(input))) {
        final item = AgentItem.resolve(rows.map((row) => row.value), input);
        if (item != null) {
          if (item.disabled) throw const FormatException('Disabled choice.');
          return rows.firstWhere((row) => row.value == item).key;
        }
      }
      final parsed = normalizeObservationValue(input);
      if (parsed is T) {
        final row = rows.where((row) => row.key == parsed).firstOrNull;
        if (row != null && !row.value.disabled) return row.key;
        // A rating can also accept a selectable score outside its item list.
        if (!items.contains(parsed) &&
            acceptsUnlistedValue?.call(parsed) == true) {
          return parsed;
        }
      }
      throw const FormatException('Expected an available radio choice.');
    }

    binding.bind(
      registry,
      this,
      component: component,
      key: 'value',
      action: 'setValue',
      label: label,
      resolveLabel: resolveLabel,
      resolveSections: resolveSections,
      read: () => value,
      write: setValue,
      locked: locked,
      items: () => choices().map((row) => row.value),
      normalizeValue: resolve,
    );
  }

  T? _initial;
  bool _explicitDefault;
  T? get defaultValue => _initial;
  void setDefault(T? next) {
    if (next != null &&
        !items.contains(next) &&
        acceptsUnlistedValue?.call(next) != true) {
      throw ArgumentError.value(next);
    }
    _initial = next;
    _explicitDefault = true;
  }

  final _changeRequest = ChangeRequest();
  late final _latest = LatestValue<T?>(() => _value);
  T? _value;
  T? get value => _value;
  bool enabled(T item) =>
      !disabled && !disabledItems.contains(item) && items.contains(item);
  T? get tabStop => _value != null && enabled(_value!)
      ? _value
      : items.where(enabled).firstOrNull;
  bool setValue(T? next, {RadioReason reason = RadioReason.imperative}) {
    final restoring =
        reason == RadioReason.reset || reason == RadioReason.restore;
    if (!restoring && next != null && parseRequestedValue != null) {
      next = parseRequestedValue!(next);
      if (next == null) return false;
    }
    if (!restoring && (disabled || readOnly || disabledItems.contains(next))) {
      return false;
    }
    if (next != null &&
            !items.contains(next) &&
            acceptsUnlistedValue?.call(next) != true ||
        next == _latest.value) {
      return false;
    }
    final change = ValueChange<T?, RadioReason>(next, reason);
    return _changeRequest.run(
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

  /// Supplies the owner's committed value without requesting a user change.
  void syncValue(T? next) {
    if (next != null &&
        !items.contains(next) &&
        acceptsUnlistedValue?.call(next) != true) {
      throw ArgumentError.value(next);
    }
    _changeRequest.sync(() {
      _latest.clear();
      if (next == _value) return;
      _value = next;
      notifyListeners();
    });
  }

  int _focusRequest = 0;
  int get focusRequest => _focusRequest;
  void focus() {
    if (tabStop == null) return;
    _focusRequest++;
    notifyListeners();
  }

  bool press(T item) =>
      enabled(item) &&
      setValue(
        deselectable && _latest.value == item ? null : item,
        reason: RadioReason.itemPress,
      );
  bool reset() =>
      (!controlled || _explicitDefault) &&
      setValue(_initial, reason: RadioReason.reset);
  bool restore(T? value) => setValue(value, reason: RadioReason.restore);
  T? navigate(T from, int delta, {bool boundary = false}) {
    final choices = items.where(enabled).toList();
    if (choices.isEmpty) return null;
    final index = choices.indexOf(from);
    final raw = index + delta;
    final dest = boundary
        ? (delta < 0 ? 0 : choices.length - 1)
        : loop
        ? raw % choices.length
        : raw.clamp(0, choices.length - 1);
    final target = choices[dest];
    setValue(target, reason: RadioReason.listNavigation);
    return target;
  }
}

/// Segments share the single-choice state and navigation contract of radios.
typedef SegmentedControlController<T extends Object> = RadioController<T>;
