import 'dart:async';

import 'agent_string_list.dart';
import 'change_request.dart';
import 'change_source.dart';
import 'controller.dart';
import 'observation.dart';
import 'panel_opening.dart';
import 'primitive.dart';

part 'accordion_primitive.dart';

enum AccordionReason { triggerPress, findInPage, imperative }

/// Details of an item or group change, including the interaction that caused it.
class AccordionChange<T> extends ValueChange<T, AccordionReason> {
  AccordionChange(super.value, super.reason, {this.event})
    : source = resolveChangeSource(
        programmatic: reason == AccordionReason.imperative,
      );
  final Object? event;
  final ChangeSource source;
}

class AccordionController with ControllerNotifications, MountedFieldsets {
  AccordionController(
    Iterable<String> items, {
    Iterable<String> initial = const [],
    Set<String> disabledItems = const {},
    this.multiple = false,
    this.collapsible = true,
    this.disabled = false,
    this.onChange,
    this.controlled = false,
    this.onItemChange,
  }) : _declaredItems = List.unmodifiable(items),
       disabledItems = Set.unmodifiable(disabledItems) {
    if (this.items.toSet().length != this.items.length ||
        this.items.contains('') ||
        !this.items.toSet().containsAll(disabledItems)) {
      throw ArgumentError(
        'Accordion values must be unique and disabled items must exist.',
      );
    }
    _value = _normalize(initial);
  }
  final _focusHandlers =
      <
        void Function(String),
        ({Iterable<String> Function()? order, void Function()? first})
      >{};
  void addFocusHandler(
    void Function(String) handler, {
    Iterable<String> Function()? itemOrder,
    void Function()? focusFirst,
  }) => _focusHandlers[handler] = (order: itemOrder, first: focusFirst);
  void removeFocusHandler(void Function(String) handler) =>
      _focusHandlers.remove(handler);
  void focus([String? value]) {
    if (value != null && !items.contains(value)) return;
    for (final entry in _focusHandlers.entries.toList()) {
      if (value == null && entry.value.first != null) {
        entry.value.first!();
        continue;
      }
      final item =
          value ?? entry.value.order?.call().firstOrNull ?? items.firstOrNull;
      if (item != null) entry.key(item);
    }
  }

  Iterable<String> get _orderedItems {
    for (final order
        in _focusHandlers.values.map((entry) => entry.order).nonNulls) {
      final registered = items.toSet();
      final mounted = order().where(registered.contains).toSet();
      if (mounted.isNotEmpty) return mounted..addAll(registered);
    }
    return items;
  }

  final List<String> _declaredItems;
  final _itemSources = <Map<String, List<AccordionItemBinding>>>{};

  List<String> get items {
    if (_itemSources.every((source) => source.isEmpty)) return _declaredItems;
    return List.unmodifiable({
      ..._declaredItems,
      for (final source in _itemSources) ...source.keys,
    });
  }

  AccordionItemProps? _propsOf(String key) {
    for (final source in _itemSources) {
      final item = source[key]?.lastOrNull;
      if (item != null) return item._props;
    }
    return null;
  }

  bool _acceptsValue(String key) =>
      _declaredItems.contains(key) || _propsOf(key) != null;

  bool _itemUpdatePending = false;
  void _itemsChanged() {
    if (_itemUpdatePending) return;
    _itemUpdatePending = true;
    // A renderer can mount several items while their parent is building.
    scheduleMicrotask(() {
      _itemUpdatePending = false;
      notifyListeners();
    });
  }

  final Set<String> disabledItems;
  final bool multiple, collapsible, disabled, controlled;
  final void Function(String value, AccordionChange<bool> event)? onItemChange;
  final _changeRequest = ChangeRequest();

  final _opening = <String, PanelOpening>{};
  PanelOpeningRequest? _request;
  PanelOpening opening(String item) => _opening[item] ?? PanelOpening.mount;
  void settled(String item, bool open) {
    if (isOpen(item) != open) return;
    _opening.remove(item);
    _propsOf(item)?.onOpenChangeComplete?.call(open);
  }

  late final _latest = LatestValue<List<String>>(() => _value);
  bool _sameValue(List<String> next, [List<String>? other]) {
    final current = other ?? _value;
    return next.length == current.length &&
        next.indexed.every((entry) => entry.$2 == current[entry.$1]);
  }

  void syncValue(Iterable<String> requested) {
    final next = _normalize(requested);
    _changeRequest.sync(() {
      _latest.clear();
      if (!_sameValue(next)) {
        final remaining = next.toSet();
        final added = remaining.difference(_value.toSet());
        final opening = _request?.opening ?? PanelOpening.animate;
        _request = null;
        _opening.removeWhere((key, _) => !remaining.contains(key));
        for (final key in added) {
          _opening[key] = opening;
        }
      }
      _value = next;
      notifyListeners();
    });
  }

  final void Function(AccordionChange<List<String>>)? onChange;
  late List<String> _value;
  List<String> get value => _value;
  bool isOpen(String item) => value.contains(item);
  bool isDisabled(String item) =>
      disabled ||
      disabledItems.contains(item) ||
      (_propsOf(item)?.disabled ?? false) ||
      !_acceptsValue(item);
  bool canToggle(String item) =>
      !isDisabled(item) && (multiple || collapsible || !isOpen(item));
  static List<String> _selection(Iterable<String> keys, bool multiple) {
    final unique = keys.toSet();
    return List.unmodifiable(multiple ? unique : unique.take(1));
  }

  List<String> _normalize(Iterable<String> requested) =>
      _selection(requested.where(_acceptsValue), multiple);

  bool setValue(
    Iterable<String> requested, {
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) {
    final next = _normalize(requested);
    final latest = _latest.value;
    if (_sameValue(next, latest)) return false;
    final change = AccordionChange(next, reason, event: event);
    return withChangeSource(
      change.source,
      () => _changeRequest.run(
        () {
          for (final key in {...latest, ...next}) {
            final open = next.contains(key);
            if (latest.contains(key) == open) continue;
            final itemChange = AccordionChange(open, reason, event: event);
            _propsOf(key)?.onOpenChange?.call(itemChange);
            if (itemChange.cancelled) return false;
            onItemChange?.call(key, itemChange);
            if (itemChange.cancelled) return false;
          }
          _request = PanelOpeningRequest(
            findInPage: reason == AccordionReason.findInPage,
          );
          onChange?.call(change);
          if (change.cancelled) _request = null;
          return !change.cancelled;
        },
        () {
          if (controlled) {
            _latest.ask(next);
          } else {
            syncValue(next);
          }
        },
      ),
    );
  }

  bool open(
    String item, {
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) {
    if (_latest.value.contains(item) || !_acceptsValue(item)) return false;
    return setValue(
      [if (multiple) ..._latest.value, item],
      reason: reason,
      event: event,
    );
  }

  bool close(
    String item, {
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) {
    if (!_latest.value.contains(item) || (!multiple && !collapsible)) {
      return false;
    }
    return setValue(
      _latest.value.where((v) => v != item),
      reason: reason,
      event: event,
    );
  }

  bool toggle(
    String item, {
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) => _latest.value.contains(item)
      ? close(item, reason: reason, event: event)
      : open(item, reason: reason, event: event);
  void bindObservation(
    ValueObservationBinding<List<String>> binding,
    ObservationRegistry? registry, {
    String? label,
    String? Function()? resolveLabel,
    List<String> Function()? resolveSections,
    required Iterable<AgentItem> Function() choices,
    required bool Function() locked,
  }) {
    binding.bind(
      registry,
      this,
      component: 'accordion',
      key: 'value',
      action: 'setValue',
      label: label,
      resolveLabel: resolveLabel,
      resolveSections: resolveSections,
      read: () => value,
      reads: () => {'multiple': () => multiple},
      write: setValue,
      locked: locked,
      items: choices,
      normalizeValue: (input) => _resolveAgentValue(input, choices().toList()),
      extraActions: () => observationActions(choices: choices),
      places: () => locked() || disabled ? null : _places(choices),
    );
  }

  /// The closed sections an agent can open to look behind.
  AgentPlaces _places(Iterable<AgentItem> Function() choices) =>
      AgentPlaces.choices(
        action: 'open',
        items: choices(),
        read: () => value,
        open: (key) => open(key),
        restore: (saved) =>
            saved is List<String> && (_sameValue(saved) || setValue(saved)),
      );

  List<String> _resolveAgentValue(Object? input, Iterable<AgentItem> rows) {
    final names = agentStringList(input);
    if (names == null || !multiple && names.length > 1) {
      throw const FormatException('Expected accordion section names.');
    }
    final visibleKeys = rows.map((row) => row.value).toSet();
    // An open section can stay in the set when its trigger is unavailable.
    final matches = AgentItem.resolveAll([
      ...rows,
      for (final key in value)
        if (!visibleKeys.contains(key)) AgentItem(key, '', disabled: true),
    ], names);
    if (matches == null) {
      throw const FormatException('Unknown accordion section.');
    }
    final next = matches.map((row) => row.value).toSet();
    if (next.length != names.length) {
      throw const FormatException('Repeated accordion section.');
    }
    final available = {
      for (final item in rows)
        if (!item.disabled) item.value,
    };
    if ({...value, ...next}.any(
      (key) => isOpen(key) != next.contains(key) && !available.contains(key),
    )) {
      throw const FormatException('Unavailable accordion section.');
    }
    return next.toList();
  }

  Map<String, AgentMethod> observationActions({
    Iterable<AgentItem> Function()? choices,
  }) {
    Iterable<AgentItem> rows() =>
        choices?.call() ??
        items.map((key) => AgentItem(key, key, disabled: isDisabled(key)));
    return {
      for (final (name, apply) in [
        ('open', open),
        ('close', close),
        ('toggle', toggle),
      ])
        name: (args) {
          if (args.length != 1 || args.single is! String) return false;
          final available = rows().toList();
          final item = AgentItem.resolve(available, args.single as String);
          if (item == null || item.disabled) return false;
          final before = isOpen(item.value);
          // An open of an open section, or a close of a closed one, already
          // did as asked.
          if (name != 'toggle' && before == (name == 'open')) return true;
          // Opening a different section in single mode also closes the old one.
          if (!multiple &&
              !before &&
              value.any(
                (key) =>
                    !available.any((row) => row.value == key && !row.disabled),
              )) {
            return false;
          }
          return apply(item.value) && isOpen(item.value) != before;
        },
      'openAll': agentCommand(
        () => value,
        () => _openAll(
          rows().where((row) => !row.disabled).map((row) => row.value),
        ),
      ),
      'closeAll': agentCommand(() => value, () {
        final enabled = {
          for (final row in rows())
            if (!row.disabled) row.value,
        };
        return _closeAll((key) => !enabled.contains(key));
      }),
    };
  }

  bool get _bulkDisabled => disabled || disabledByForm;

  bool _openAll(
    Iterable<String> enabled, {
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) =>
      multiple &&
      !_bulkDisabled &&
      setValue({..._latest.value, ...enabled}, reason: reason, event: event);
  bool openAll({
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) => _openAll(
    _orderedItems.where((key) => !isDisabled(key)),
    reason: reason,
    event: event,
  );
  bool _closeAll(
    bool Function(String) keep, {
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) =>
      !_bulkDisabled &&
      (multiple || collapsible) &&
      setValue(_latest.value.where(keep), reason: reason, event: event);
  bool closeAll({
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) => _closeAll(isDisabled, reason: reason, event: event);
}
