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
    if (isOpen(item) || isDisabled(item)) return false;
    return setValue([if (multiple) ...value, item], reason: reason);
  }

  bool close(
    String item, {
    AccordionReason reason = AccordionReason.imperative,
  }) {
    if (!isOpen(item) || !canToggle(item)) return false;
    return setValue(value.where((v) => v != item), reason: reason);
  }

  bool toggle(
    String item, {
    AccordionReason reason = AccordionReason.imperative,
  }) => isOpen(item) ? close(item, reason: reason) : open(item, reason: reason);
  Map<String, AgentMethod> observationActions() => {
    for (final (name, apply) in [
      ('open', open),
      ('close', close),
      ('toggle', toggle),
    ])
      name: (args) {
        if (args.length != 1 || args.single is! String) return false;
        final item = args.single as String, before = isOpen(item);
        return !isDisabled(item) && apply(item) && isOpen(item) != before;
      },
    'openAll': agentCommand(() => value, openAll),
    'closeAll': agentCommand(() => value, closeAll),
  };
  bool openAll() =>
      multiple &&
      !disabled &&
      setValue([...value, ...items.where((v) => !isDisabled(v))]);
  bool closeAll() =>
      !disabled &&
      (multiple || collapsible) &&
      setValue(value.where(isDisabled));
}
