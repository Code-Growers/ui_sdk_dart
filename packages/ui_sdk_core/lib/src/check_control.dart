import 'agent_string_list.dart';
import 'change_request.dart';
import 'observation.dart';
import 'controller.dart';
import 'toggle.dart';

enum CheckReason { press, reset, restore, imperative }

Object? _observedCheck(Object? value) => switch (value) {
  CheckState.checked => true,
  CheckState.unchecked => false,
  CheckState.mixed => 'indeterminate',
  _ => value,
};

class CheckController<T> with ControllerNotifications {
  CheckController({
    required T initial,
    required this.next,
    this.controlled = false,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.onChange,
    T Function()? latest,
  }) : _value = initial,
       _initial = initial,
       _readLatest = latest;
  final T Function(T) next;

  // A grouped checkbox's state follows its group, which other checkboxes can
  // change in the same tick, so it can pass `latest` with the state the group
  // last asked for.
  final T Function()? _readLatest;
  T get _current {
    final read = _readLatest;
    return read == null ? _latest.value : read();
  }

  final bool controlled, required;
  bool disabled, readOnly;
  bool _formDisabled = false;
  bool get locked => disabled || _formDisabled || readOnly;

  void bindObservation(
    ValueObservationBinding<Object?> binding,
    ObservationRegistry? registry, {
    required String component,
    required bool Function() rendererLocked,
    String? label,
    String? Function()? resolveLabel,
    bool Function()? resolveSecret,
    List<String> Function()? resolveSections,
  }) {
    binding.bind(
      registry,
      this,
      component: component,
      key: 'checked',
      action: 'setChecked',
      label: label,
      resolveLabel: resolveLabel,
      resolveSecret: resolveSecret,
      resolveSections: resolveSections,
      read: () => _observedCheck(value),
      normalizeValue: value is CheckState ? _observedCheck : null,
      write: (input) {
        final next = value is CheckState
            ? switch (input) {
                true => CheckState.checked,
                false => CheckState.unchecked,
                'indeterminate' => CheckState.mixed,
                _ => null,
              }
            : input;
        return next is T && setChecked(next);
      },
      locked: () => locked || rendererLocked(),
    );
  }

  final void Function(ValueChange<T, CheckReason>)? onChange;
  T _value, _initial;
  T get value => _value;
  int _focusRequest = 0;
  int get focusRequest => _focusRequest;
  void focus() {
    if (disabled || _formDisabled) return;
    _focusRequest++;
    notifyListeners();
  }

  void formDisabled(bool flag) {
    if (_formDisabled != flag) {
      _formDisabled = flag;
      notifyListeners();
    }
  }

  final _request = ChangeRequest();
  late final _latest = LatestValue<T>(() => _value);
  void sync(T next) => _request.sync(() {
    _latest.clear();
    if (_value == next) return;
    _value = next;
    notifyListeners();
  });

  void setDefault(T initial) => _initial = initial;
  bool setChecked(T next, {CheckReason reason = CheckReason.imperative}) {
    if (next == _current ||
        locked &&
            reason != CheckReason.reset &&
            reason != CheckReason.restore) {
      return false;
    }
    return _request.run(
      () {
        final change = ValueChange(next, reason);
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlled) {
          _latest.ask(next);
        } else {
          sync(next);
        }
      },
    );
  }

  bool toggle() => setChecked(next(_current), reason: CheckReason.press);
  bool reset() => setChecked(_initial, reason: CheckReason.reset);
}

class CheckboxController extends CheckController<CheckState> {
  CheckboxController({
    super.initial = CheckState.unchecked,
    super.disabled,
    super.readOnly,
    super.required,
    super.controlled,
    super.onChange,
  }) : super(next: toggleCheck);
}

class SwitchController extends CheckController<bool> {
  SwitchController({
    super.initial = false,
    super.disabled,
    super.readOnly,
    super.required,
    super.controlled,
    super.onChange,
  }) : super(next: _toggle);
  static bool _toggle(bool value) => !value;
}

class CheckboxChoice {
  const CheckboxChoice(this.value, this.label, {this.disabled = false});
  final String value, label;
  final bool disabled;
}

class CheckboxGroupController with ControllerNotifications {
  CheckboxGroupController(
    Iterable<CheckboxChoice> items, {
    Iterable<String> initial = const [],
    Iterable<String>? allValues,
    this.disabled = false,
    this.secret = false,
    this.readOnly = false,
    this.required = false,
    this.controlled = false,
    this.onChange,
  }) : items = List.unmodifiable(items),
       allValues = List.unmodifiable(allValues ?? items.map((i) => i.value)) {
    _initial = _ordered(initial);
    _value = _initial;
  }
  final List<CheckboxChoice> items;
  final List<String> allValues;
  final bool disabled, readOnly, required, controlled, secret;
  final void Function(ValueChange<List<String>, CheckReason>)? onChange;
  late final List<String> _initial;
  late List<String> _value;
  List<String> get value => _value;
  bool checked(String id) => value.contains(id);
  bool _locked(String id) => items.any((i) => i.value == id && i.disabled);
  List<String> _ordered(Iterable<String> next) {
    final ids = next.toSet();
    return List.unmodifiable({...allValues.where(ids.contains), ...ids});
  }

  CheckState get parentState {
    final count = allValues.where(checked).length;
    return count == 0
        ? CheckState.unchecked
        : count == allValues.length
        ? CheckState.checked
        : CheckState.mixed;
  }

  void bindObservation(
    ValueObservationBinding<List<String>> binding,
    ObservationRegistry? registry, {
    required String label,
    String? Function()? resolveLabel,
    List<String> Function()? resolveSections,
    bool Function()? inheritedDisabled,
    bool Function()? resolveSecret,
    bool Function(String)? itemDisabled,
  }) {
    bool isSecret() => secret || resolveSecret?.call() == true;
    bool lockedChoice(CheckboxChoice i) =>
        i.disabled || itemDisabled?.call(i.value) == true;
    binding.bind(
      registry,
      this,
      component: 'checkbox-group',
      key: 'value',
      label: label,
      resolveLabel: resolveLabel,
      resolveSections: resolveSections,
      resolveSecret: isSecret,
      canReplaceSecretSelection: () => !items.any(lockedChoice),
      // A person can't release a disabled checkbox that's on.
      explainRefusal: (step, name, secret) {
        if (secret || step.action != 'setValue' || step.arguments.length != 1) {
          return null;
        }
        final keys = agentStringList(step.arguments.single);
        if (keys == null) return null;
        for (final item in items) {
          if (lockedChoice(item) &&
              checked(item.value) &&
              !keys.contains(item.value)) {
            return '"${item.label}" in $name is disabled now.';
          }
        }
        return null;
      },
      action: 'setValue',
      read: () => value,
      // Whether a private group took it says what it held before.
      write: (next) => setValue(next) || isSecret(),
      normalizeValue: (input) {
        final keys = agentStringList(input);
        if (keys == null ||
            keys.toSet().length != keys.length ||
            keys.any(
              (id) => !allValues.contains(id) && (isSecret() || !checked(id)),
            ) ||
            items.any(
              (i) =>
                  lockedChoice(i) && keys.contains(i.value) != checked(i.value),
            )) {
          throw const FormatException('Invalid checkbox group selection.');
        }
        return _ordered(keys);
      },
      locked: () =>
          disabled || readOnly || (inheritedDisabled?.call() ?? false),
      extraActions: () => {
        'setAll': (args) =>
            args.length == 1 &&
            args.single is bool &&
            setAll(args.single as bool, itemDisabled: itemDisabled) &&
            allValues
                .where((id) => !_locked(id) && itemDisabled?.call(id) != true)
                .every((id) => checked(id) == args.single),
      },
    );
  }

  final _request = ChangeRequest();
  late final _latest = LatestValue<List<String>>(() => _value);

  /// The value the last controlled change in this tick asked for, and [value]
  /// otherwise. A command that builds on the current value reads it.
  List<String> get latestValue => _latest.value;
  void sync(Iterable<String> next) => _request.sync(() {
    _latest.clear();
    _value = _ordered(next);
    notifyListeners();
  });

  bool setValue(
    Iterable<String> next, {
    CheckReason reason = CheckReason.imperative,
  }) {
    if ((disabled || readOnly) &&
        reason != CheckReason.reset &&
        reason != CheckReason.restore) {
      return false;
    }
    final ordered = _ordered(next), latest = _latest.value;
    if (ordered.length == latest.length &&
        ordered.indexed.every((e) => e.$2 == latest[e.$1])) {
      return false;
    }
    return _request.run(
      () {
        final change = ValueChange(ordered, reason);
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlled) {
          _latest.ask(ordered);
        } else {
          sync(ordered);
        }
      },
    );
  }

  bool press(String id) {
    final latest = _latest.value;
    return !_locked(id) &&
        setValue(
          latest.contains(id) ? latest.where((v) => v != id) : [...latest, id],
          reason: CheckReason.press,
        );
  }

  bool setAll(
    bool checked, {
    CheckReason reason = CheckReason.imperative,
    bool Function(String)? itemDisabled,
  }) {
    bool locked(String id) => _locked(id) || itemDisabled?.call(id) == true;
    // Values outside [allValues] drop out either way.
    final kept = _latest.value.where(locked);
    return setValue(
      checked ? [...kept, ...allValues.where((id) => !locked(id))] : kept,
      reason: reason,
    );
  }

  bool toggleAll() => setAll(
    !allValues.where((id) => !_locked(id)).every(_latest.value.contains),
    reason: CheckReason.press,
  );
  bool reset() => setValue(_initial, reason: CheckReason.reset);
}
