import 'dart:async';

import 'agent_string_list.dart';
import 'change_request.dart';
import 'change_source.dart';
import 'observation.dart';
import 'controller.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'toolbar.dart';
import 'toggle_primitive.dart';

part 'toggle_group_primitive.dart';

enum ToggleGroupReason { itemPress, imperative }

class ToggleGroupChange extends ValueChange<List<String>, ToggleGroupReason> {
  ToggleGroupChange(super.value, super.reason, {this.event})
    : source = resolveChangeSource(
        programmatic: reason == ToggleGroupReason.imperative,
      );
  final Object? event;
  final ChangeSource source;
}

class ToggleItem {
  const ToggleItem(
    this.value,
    this.label, {
    this.disabled = false,
    this.onChange,
    this.confirm,
  });
  final String value, label;
  final bool disabled;

  /// What a person must approve before an agent presses or releases this toggle, like "Makes it public".
  final String? confirm;
  final void Function(ToggleChange)? onChange;
}

class ToggleGroupController with ControllerNotifications, MountedFieldsets {
  ToggleGroupController(
    Iterable<ToggleItem> items, {
    Iterable<String> initial = const [],
    bool multiple = false,
    bool deselectable = true,
    bool disabled = false,
    bool secret = false,
    bool controlled = false,
    bool vertical = false,
    bool loop = true,
    void Function(ToggleGroupChange)? onChange,
  }) : this._(
         List.unmodifiable(items),
         ToggleGroupOptions.declarative(
           value: controlled ? const [] : null,
           multiple: multiple,
           deselectable: deselectable,
           disabled: disabled,
           orientation: vertical
               ? ToggleGroupOrientation.vertical
               : ToggleGroupOrientation.horizontal,
           loop: loop,
           onValueChange: onChange,
         ),
         initial,
         secret,
       );

  ToggleGroupController._(
    this._declared,
    this._settings,
    Iterable<String> initial,
    this.secret, {
    bool ownerValue = false,
  }) {
    roving = _ToggleGroupRoving(this);
    _value = ownerValue ? List.unmodifiable(initial) : _ordered(initial);
    _preferSelected();
    roving.addListener(notifyListeners);
  }

  final List<ToggleItem> _declared;
  final _members = <ToggleGroupItemBinding>{};
  List<ToggleItem> get items {
    if (_members.isEmpty) return _declared;
    return List.unmodifiable(
      {
        for (final item in _declared) item.value: item,
        for (final member in _members) member._item.value: member._item,
      }.values,
    );
  }

  Iterable<ToolbarItem> get _toolbarItems => items.map(
    (item) =>
        ToolbarItem.button(item.value, item.label, disabled: item.disabled),
  );

  bool _refreshPending = false;
  void _refreshMembers() {
    if (_refreshPending) return;
    _refreshPending = true;
    // Children register while their renderer is building the group.
    scheduleMicrotask(() {
      _refreshPending = false;
      roving.replaceParts(_toolbarItems);
      _preferSelected();
    });
  }

  ToggleGroupOptions _settings;
  bool get multiple => _settings.multiple;
  bool get deselectable => _settings.deselectable;
  bool get disabled => _settings.disabled;
  bool get controlled => _settings.value != null;
  void Function(ToggleGroupChange)? get onChange => _settings.onValueChange;
  final bool secret;
  late final ToolbarController roving;
  late List<String> _value;
  List<String> get value => _value;
  String? get active => roving.active;
  bool _focused = false;

  /// Gives the enclosing toolbar one roving focus order across these toggles
  /// and its other controls. This controller continues to own selection.
  ToolbarGroup asToolbarGroup(String label) => ToolbarGroup(
    label,
    [
      for (final item in items)
        ToolbarItem.button(
          item.value,
          item.label,
          disabled: item.disabled,
          pressed: () => pressed(item.value),
          changes: this,
          onActivate: () => press(item.value),
        ),
    ],
    disabled: disabled,
    secret: secret,
  );
  bool pressed(String id) => value.contains(id);
  final _orderReaders = <Object, Iterable<String> Function()>{};

  /// Uses the mounted buttons' order for selection and the initial tab stop.
  void Function() bindItemOrder(Iterable<String> Function() read) {
    final token = Object();
    _orderReaders[token] = read;
    return () => _orderReaders.remove(token);
  }

  Iterable<String> get _itemOrder {
    for (final read in _orderReaders.values) {
      final keys = read().toSet();
      if (keys.isNotEmpty) return keys;
    }
    return items.map((item) => item.value);
  }

  String? _preferred(Iterable<String> order) {
    final enabled = {
      for (final item in items)
        if (!disabled && !item.disabled) item.value,
    };
    return order
            .where((key) => enabled.contains(key) && pressed(key))
            .firstOrNull ??
        order.where(enabled.contains).firstOrNull ??
        order.firstOrNull;
  }

  void _preferSelected() {
    if (_focused) return;
    final preferred = _preferred(_itemOrder);
    if (preferred != null) roving.didFocus(preferred);
  }

  void focus([String? key]) {
    final order = _itemOrder;
    final target =
        key ??
        (_focused && order.contains(active) ? active : _preferred(order));
    if (target != null && order.contains(target)) roving.focus(target);
  }

  List<String> _ordered(Iterable<String> selected) {
    if (!multiple) return List.unmodifiable(selected.take(1));
    final ids = selected.toSet(), present = _itemOrder.toSet();
    final sorted = [
      ...present.where(ids.contains),
      ...ids.where((id) => !present.contains(id)),
    ];
    return List.unmodifiable(sorted);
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

    /// The mark on a rendered toggle, beside its item's own.
    String? Function(String)? itemConfirm,
  }) {
    binding.bind(
      registry,
      this,
      component: 'toggle-group',
      key: 'value',
      label: label,
      resolveLabel: resolveLabel,
      resolveSections: resolveSections,
      resolveSecret: () => secret || resolveSecret?.call() == true,
      canReplaceSecretSelection: () =>
          !items.any((i) => i.disabled || itemDisabled?.call(i.value) == true),
      explainRefusal: (step, name, secret) =>
          step.action == 'setValue' && step.arguments.length == 1
          ? _agentRefusal(
              step.arguments.single,
              name,
              secret,
              itemDisabled: itemDisabled,
            )
          : null,
      action: 'setValue',
      read: () => value,
      reads: () => {'multiple': () => multiple},
      stepConfirms: (step) => [
        for (final key in _agentChanges(
          step,
          secret: secret || resolveSecret?.call() == true,
        ))
          for (final item in items)
            if (item.value == key) ...[item.confirm, itemConfirm?.call(key)],
      ],
      write: (next) => _setAgentValue(
        next,
        itemDisabled: itemDisabled,
        secret: secret || resolveSecret?.call() == true,
      ),
      locked: () =>
          disabled ||
          ToolbarController.disables(this) ||
          (inheritedDisabled?.call() ?? false),
      extraActions: () => _agentActions(
        itemDisabled: itemDisabled,
        secret: secret || resolveSecret?.call() == true,
      ),
    );
  }

  bool _sameValue(List<String> next, [List<String>? other]) {
    final current = other ?? value;
    return next.length == current.length &&
        next.indexed.every((entry) => entry.$2 == current[entry.$1]);
  }

  // Why an agent's replacement didn't take: a group that keeps one toggle
  // pressed can't be emptied, and a person can't release a disabled toggle
  // except by pressing another in a single group. A secret group says only
  // the first, whatever it holds.
  String? _agentRefusal(
    Object? asked,
    String name,
    bool secret, {
    bool Function(String)? itemDisabled,
  }) {
    final keys = agentStringList(asked);
    if (keys == null) return null;
    if (!multiple &&
        !deselectable &&
        keys.isEmpty &&
        (secret || value.isNotEmpty)) {
      return '$name keeps one toggle pressed. Choose another instead.';
    }
    if (secret || !multiple && keys.length == 1) return null;
    for (final item in items) {
      if (pressed(item.value) &&
          !keys.contains(item.value) &&
          (item.disabled || itemDisabled?.call(item.value) == true)) {
        return '"${item.label}" in $name is disabled now.';
      }
    }
    return null;
  }

  /// Whether a [secret] group took [next] says what it held before, so any
  /// selection it could have counts as done.
  bool _setAgentValue(
    List<String> next, {
    bool Function(String)? itemDisabled,
    bool secret = false,
  }) {
    bool lockedItem(ToggleItem i) =>
        i.disabled || itemDisabled?.call(i.value) == true;
    final ids = next.toSet();
    // Choosing another single-select toggle releases the old one as part of
    // pressing the new item. Clearing it or removing a multi-select item is
    // a direct release and still respects that item's disabled state.
    final replacesSingle = !multiple && ids.length == 1;
    if (ids.length != next.length ||
        (!multiple && ids.length > 1) ||
        (!multiple && !deselectable && ids.isEmpty) ||
        !ids.every((id) => items.any((item) => item.value == id)) ||
        items.any(
          (item) =>
              lockedItem(item) &&
              (ids.contains(item.value)
                  ? !pressed(item.value)
                  : pressed(item.value) && !replacesSingle),
        )) {
      return false;
    }
    final ordered = _ordered(next);
    return _sameValue(ordered) ||
        _setValue(ordered, notifyItems: true) && _sameValue(ordered) ||
        secret;
  }

  /// The toggles an agent's [step] presses or releases. Which ones a [secret]
  /// group holds is never said, so a step on it counts them all.
  Iterable<String> _agentChanges(AgentStep step, {required bool secret}) {
    final input = step.arguments.firstOrNull;
    final asked = switch (step.action) {
      'setValue' => agentStringList(input)?.toSet(),
      'toggle' when input is String => {input},
      _ => null,
    };
    if (asked == null) return const [];
    if (secret) return items.map((item) => item.value);
    final toggles = step.action == 'toggle';
    return {
      for (final key in {...value, ...asked})
        if (toggles
            ? asked.contains(key) || !multiple
            : asked.contains(key) != value.contains(key))
          key,
    };
  }

  Map<String, AgentMethod> _agentActions({
    bool Function(String)? itemDisabled,
    required bool secret,
  }) => {
    'setValue': (args) {
      final keys = args.length == 1 ? agentStringList(args.single) : null;
      return keys != null &&
          _setAgentValue(keys, itemDisabled: itemDisabled, secret: secret);
    },
    'toggle': (args) {
      if (args.length != 1 || args.single is! String) return false;
      final key = args.single as String, next = !pressed(key);
      if (!items.any((item) => item.value == key)) return false;
      return _setAgentValue([
        if (multiple) ...value.where((id) => id != key),
        if (next) key,
      ], itemDisabled: itemDisabled);
    },
  };

  final _request = ChangeRequest();
  late final _latest = LatestValue<List<String>>(() => _value);

  /// Whether [id] is pressed once a controlled change asked for in this tick
  /// applies. The next toggle builds on it; [pressed] reads what's rendered.
  bool pressedNow(String id) => _latest.value.contains(id);
  void sync(Iterable<String> next) => _request.sync(() {
    _latest.clear();
    _value = _ordered(next);
    _preferSelected();
    notifyListeners();
  });

  void didFocus(String key) {
    _focused = true;
    roving.didFocus(key);
  }

  bool setValue(
    Iterable<String> next, {
    ToggleGroupReason reason = ToggleGroupReason.imperative,
    Object? event,
  }) => _setValue(
    next,
    reason: reason,
    event: event,
    notifyItems: currentChangeSource == ChangeSource.agent,
  );

  bool _setValue(
    Iterable<String> next, {
    ToggleGroupReason reason = ToggleGroupReason.imperative,
    Object? event,
    bool notifyItems = false,
    ToggleItem? pressedItem,
  }) {
    if ((disabled || disabledByForm) &&
        currentChangeSource == ChangeSource.agent) {
      return false;
    }
    final ordered = _ordered(next), latest = _latest.value;
    if (_sameValue(ordered, latest)) return false;
    final change = ToggleGroupChange(ordered, reason, event: event);
    final itemReason = reason == ToggleGroupReason.itemPress
        ? PressReason.press
        : PressReason.imperative;
    bool heard(ToggleItem item) {
      final details = ToggleChange(
        ordered.contains(item.value),
        itemReason,
        event: event,
      );
      item.onChange?.call(details);
      return !details.cancelled;
    }

    return withChangeSource(
      change.source,
      () => _request.run(
        () {
          if (pressedItem != null && !heard(pressedItem)) return false;
          if (notifyItems) {
            for (final id in [
              ...ordered.where((id) => !latest.contains(id)),
              ...latest.where((id) => !ordered.contains(id)),
            ]) {
              final item = items.where((item) => item.value == id).firstOrNull;
              if (item != null && !heard(item)) return false;
            }
          }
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
      ),
    );
  }

  bool _setItemPressed(
    String key,
    bool next, {
    required ToggleGroupReason reason,
    required bool hearItem,
    ToggleItem? sourceItem,
    Object? event,
  }) {
    final item = sourceItem ?? items.where((i) => i.value == key).firstOrNull;
    if (disabled ||
        disabledByForm ||
        item?.disabled == true ||
        next && item == null && items.isNotEmpty ||
        pressedNow(key) == next ||
        !next && !multiple && !deselectable) {
      return false;
    }
    return _setValue(
      [if (multiple) ..._latest.value.where((v) => v != key), if (next) key],
      reason: reason,
      event: event,
      pressedItem: hearItem ? item : null,
    );
  }

  /// Changes the group selection through its controller. Mounted item actions
  /// use [setPressed] so the item also gets its own change callback.
  bool toggle(
    String key, {
    ToggleGroupReason reason = ToggleGroupReason.imperative,
    Object? event,
  }) => _setItemPressed(
    key,
    !pressedNow(key),
    reason: reason,
    event: event,
    hearItem: currentChangeSource == ChangeSource.agent,
  );

  bool setPressed(
    String key,
    bool next, {
    PressReason reason = PressReason.imperative,
    Object? event,
  }) => _setItemPressed(
    key,
    next,
    reason: reason == PressReason.press
        ? ToggleGroupReason.itemPress
        : ToggleGroupReason.imperative,
    event: event,
    hearItem: true,
  );

  bool press(String key, {Object? event}) => setPressed(
    key,
    !pressedNow(key),
    reason: PressReason.press,
    event: event,
  );
  void dispose() => roving.removeListener(notifyListeners);
}

class _ToggleGroupRoving extends ToolbarController {
  _ToggleGroupRoving(this.group) : super(group._toolbarItems);
  final ToggleGroupController group;
  @override
  bool get vertical =>
      group._settings.orientation == ToggleGroupOrientation.vertical;
  @override
  bool get loop => group._settings.loop;
  @override
  bool get disabled => group.disabled;
}
