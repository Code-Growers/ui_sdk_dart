import 'agent_string_list.dart';
import 'change_request.dart';
import 'controller.dart';
import 'observation.dart';

enum AccordionReason { triggerPress, findInPage, imperative }

class AccordionController with ControllerNotifications {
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
  }) : items = List.unmodifiable(items),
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
  final _focusHandlers = <void Function(String)>{};
  void addFocusHandler(void Function(String) handler) =>
      _focusHandlers.add(handler);
  void removeFocusHandler(void Function(String) handler) =>
      _focusHandlers.remove(handler);
  void focus([String? value]) {
    final item = value ?? items.firstOrNull;
    if (item == null || !items.contains(item)) return;
    for (final handler in _focusHandlers.toList()) {
      handler(item);
    }
  }

  final List<String> items;
  final Set<String> disabledItems;
  final bool multiple, collapsible, disabled, controlled;
  final void Function(String value, ValueChange<bool, AccordionReason> event)?
  onItemChange;
  final _changeRequest = ChangeRequest();

  void syncValue(Iterable<String> requested) {
    final next = _normalize(requested);
    _changeRequest.sync(() {
      _value = next;
      notifyListeners();
    });
  }

  final void Function(ValueChange<List<String>, AccordionReason>)? onChange;
  late List<String> _value;
  List<String> get value => _value;
  bool isOpen(String item) => value.contains(item);
  bool isDisabled(String item) =>
      disabled || disabledItems.contains(item) || !items.contains(item);
  bool canToggle(String item) =>
      !isDisabled(item) && (multiple || collapsible || !isOpen(item));
  List<String> _normalize(Iterable<String> requested) {
    final known = requested.where(items.contains).toSet();
    return List.unmodifiable(multiple ? known : known.take(1));
  }

  bool setValue(
    Iterable<String> requested, {
    AccordionReason reason = AccordionReason.imperative,
  }) {
    final next = _normalize(requested);
    if (next.length == _value.length &&
        Iterable<int>.generate(next.length).every((i) => next[i] == _value[i]))
      return false;
    return _changeRequest.run(
      () {
        for (final key in {...value, ...next}) {
          final open = next.contains(key);
          if (isOpen(key) == open) continue;
          final itemChange = ValueChange(open, reason);
          onItemChange?.call(key, itemChange);
          if (itemChange.cancelled) return false;
        }
        final change = ValueChange(next, reason);
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (!controlled) syncValue(next);
      },
    );
  }

  bool open(
    String item, {
    AccordionReason reason = AccordionReason.imperative,
  }) {
    if (isOpen(item) || !items.contains(item)) return false;
    return setValue([if (multiple) ...value, item], reason: reason);
  }

  bool close(
    String item, {
    AccordionReason reason = AccordionReason.imperative,
  }) {
    if (!isOpen(item) || (!multiple && !collapsible)) return false;
    return setValue(value.where((v) => v != item), reason: reason);
  }

  bool toggle(
    String item, {
    AccordionReason reason = AccordionReason.imperative,
  }) => isOpen(item) ? close(item, reason: reason) : open(item, reason: reason);
  void bindObservation(
    ValueObservationBinding<List<String>> binding,
    ObservationRegistry? registry, {
    String? label,
    String? Function()? resolveLabel,
    List<String> Function()? resolveSections,
    required Iterable<AgentItem> Function() choices,
    required bool Function() locked,
  }) {
    List<String> resolve(Object? input) {
      final names = agentStringList(input);
      if (names == null || !multiple && names.length > 1) {
        throw const FormatException('Expected accordion section names.');
      }
      final rows = choices().toList();
      final visibleKeys = rows.map((row) => row.value).toSet();
      // An open section can stay in the set when its trigger is unavailable.
      final matches = AgentItem.resolveAll([
        ...rows,
        for (final key in value)
          if (!visibleKeys.contains(key)) AgentItem(key, '', disabled: true),
      ], names);
      if (matches == null)
        throw const FormatException('Unknown accordion section.');
      final next = matches.map((row) => row.value).toSet();
      if (next.length != names.length)
        throw const FormatException('Repeated accordion section.');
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
      write: setValue,
      locked: locked,
      items: choices,
      normalizeValue: resolve,
      extraActions: () => observationActions(choices: choices),
    );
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
          // Opening a different section in single mode also closes the old one.
          if (!multiple &&
              !before &&
              value.any(
                (key) =>
                    !available.any((row) => row.value == key && !row.disabled),
              ))
            return false;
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

  bool _openAll(Iterable<String> enabled) =>
      multiple && !disabled && setValue({...value, ...enabled});
  bool openAll() => _openAll(items.where((key) => !isDisabled(key)));
  bool _closeAll(bool Function(String) keep) =>
      !disabled && (multiple || collapsible) && setValue(value.where(keep));
  bool closeAll() => _closeAll(isDisabled);
}
