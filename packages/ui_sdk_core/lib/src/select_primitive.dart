import 'change_source.dart' show withChangeEvent;
import 'item_icons.dart';
import 'group_labels.dart';
import 'async_options.dart';
import 'controller.dart';
import 'dialog.dart';
import 'list_composition.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'select.dart';

class SdkSelectOptions {
  /// Renders [controller]'s options and selection.
  const SdkSelectOptions({
    required this.id,
    required SelectController this.controller,
    this.label = 'Select',
    this.placeholder = '',
    this.name,
    this.form,
  }) : items = const [],
       value = null,
       defaultValue = const [],
       onValueChange = null,
       multiple = false,
       open = null,
       defaultOpen = false,
       onOpenChange = null,
       emptyItems = null,
       query = null,
       defaultQuery = '',
       onQueryChange = null,
       filter = null,
       onHighlight = null,
       loop = true,
       disabled = false,
       readOnly = false,
       required = false,
       dismissible = true,
       onDismissAttempt = null,
       valueToLabel = null,
       selectAllLabel = null,
       groupSelectAllLabel = null;

  /// Non-null [value], [open] or [query] give ownership of that state to the
  /// caller.
  const SdkSelectOptions.declarative({
    required this.id,
    required this.items,
    this.label = 'Select',
    this.placeholder = '',
    this.value,
    this.defaultValue = const [],
    this.onValueChange,
    this.multiple = false,
    this.open,
    this.defaultOpen = false,
    this.onOpenChange,
    this.emptyItems,
    this.query,
    this.defaultQuery = '',
    this.onQueryChange,
    this.filter,
    this.onHighlight,
    this.loop = true,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.dismissible = true,
    this.onDismissAttempt,
    this.valueToLabel,
    this.selectAllLabel,
    this.groupSelectAllLabel,
  }) : controller = null;

  /// Prefixes the trigger, list and option ids.
  final String id;
  final SelectController? controller;
  final String label, placeholder;
  final String? name, form;
  final List<SelectOption> items;
  final List<SelectOption>? emptyItems;
  final List<String>? value;
  final List<String> defaultValue;
  final void Function(ValueChange<List<String>, SelectReason> change)?
  onValueChange;
  final bool multiple;
  final bool? open;
  final bool defaultOpen;
  final void Function(ValueChange<bool, PopupReason> change)? onOpenChange;
  final String? query;
  final String defaultQuery;
  final void Function(QueryChange<SelectReason> change)? onQueryChange;
  final bool Function(SelectOption option, String query)? filter;
  final void Function(String? value, int index)? onHighlight;
  final bool loop, disabled, readOnly, required, dismissible;
  final void Function(PopupReason reason)? onDismissAttempt;

  /// The label of a value outside [items], upstream's `itemToLabel` for a
  /// value whose item isn't in the list.
  final String Function(String value)? valueToLabel;

  /// With [multiple], adds a select-all row for the whole list, rendered by
  /// the select-all part, with this label.
  final String? selectAllLabel;

  /// With [multiple], adds a select-all row to each named group, with the
  /// label this returns for the group.
  final String Function(String group)? groupSelectAllLabel;
}

/// The trigger. Report keys with [key]; a handled key returns true.
typedef SelectTriggerState = ({
  String id,
  String listId,

  /// The label that names the trigger: its own until parts bind, then only
  /// while a label part is bound.
  String? labelledBy,
  bool open,
  bool disabled,
  bool invalid,
  String? activeId,
  void Function() press,
  bool Function(String key) key,
});
typedef SelectValueState = ({
  List<SelectOption> selected,
  String text,
  bool placeholder,
});
typedef SelectItemState = ({
  String id,
  String label,
  bool active,
  bool selected,
  bool disabled,
  void Function() press,
  void Function() highlight,
});
typedef SelectFormState = ({
  String? name,
  String? form,
  List<String> values,
  bool required,
  bool disabled,
});

/// A scroll arrow at an edge of the list: [direction] -1 scrolls up and 1
/// down while the pointer rests on it, except a touch. The renderer hides it
/// while the list [listId] can't scroll that way, so short lists never show
/// it. It is decoration, hidden from assistive technology.
typedef SelectScrollArrowState = ({int direction, String listId, bool open});

typedef SelectParts = ({
  PrimitiveSlot<void, ({bool open, bool disabled, bool multiple})> root,
  PrimitiveSlot<void, ({String id, String control})> label,
  PrimitiveSlot<void, SelectTriggerState> trigger,
  PrimitiveSlot<void, SelectValueState> value,
  PrimitiveSlot<void, ValueIconState> valueIcon,
  PrimitiveSlot<void, ({bool open, String id})> content,
  PrimitiveSlot<void, ({List<SelectOption> rows})> viewport,
  PrimitiveSlot<void, ({String id, String label, bool multiple})> list,
  PrimitiveSlot<void, ({String query, void Function(String) change})> input,
  PrimitiveSlot<String, SelectItemState> item,
  PrimitiveSlot<String, ({String id, String text})> itemText,
  PrimitiveSlot<ItemIconProps, ItemIconState> itemIcon,
  PrimitiveSlot<String, ({bool selected})> itemIndicator,
  PrimitiveSlot<String, ({String id, String? labelledBy})> group,
  PrimitiveSlot<String, ({String id})> groupLabel,
  PrimitiveSlot<void, ({String role})> separator,
  PrimitiveSlot<void, ({bool empty})> empty,
  PrimitiveSlot<void, ({AsyncOptionsStatus status, Object? error})> status,
  PrimitiveSlot<void, ({bool hidden, void Function() press})> clear,
  PrimitiveSlot<void, ({bool open})> arrow,
  PrimitiveSlot<void, SelectScrollArrowState> scrollUpArrow,
  PrimitiveSlot<void, SelectScrollArrowState> scrollDownArrow,
  PrimitiveSlot<String, ListSelectAllState> selectAll,
  PrimitiveSlot<void, SelectFormState> formInput,
  PrimitiveSlot<void, SelectFormState> valueInput,
});

class SelectApi {
  SelectApi._(this._context) {
    SdkSelectOptions? previous;
    void bind(SdkSelectOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          old.multiple != options.multiple ||
          (old.value == null) != (options.value == null) ||
          (old.open == null) != (options.open == null) ||
          (old.query == null) != (options.query == null) ||
          old.loop != options.loop ||
          old.disabled != options.disabled ||
          old.readOnly != options.readOnly ||
          old.required != options.required ||
          old.dismissible != options.dismissible ||
          old.filter != options.filter ||
          old.selectAllLabel != options.selectAllLabel ||
          (old.groupSelectAllLabel == null) !=
              (options.groupSelectAllLabel == null)) {
        _create(keep: old != null);
      } else {
        // A list edited in place arrives as the same object, so compare the
        // options it holds now with the ones the controller last received.
        if (!identical(old.items, options.items) ||
            !_sameOptions(_controller.options, options.items)) {
          _controller.replaceOptions(options.items);
        }
        if (!identical(old.emptyItems, options.emptyItems)) {
          _controller.replaceEmptyOptions(options.emptyItems);
        }
        _controller.updateValueLabels(options.valueToLabel);
        if (options.value case final value?) _controller.syncValues(value);
        if (options.open case final open?) _controller.syncOpen(open);
        if (options.query case final query?) _controller.syncQuery(query);
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      _detach?.call();
      if (_owned) _controller.dispose();
    });
  }

  final PrimitiveContext<SdkSelectOptions, List<String>> _context;
  late final _groupLabels = BoundGroupLabels(() {
    if (_context.mounted) _context.notifyListeners();
  });

  /// The icons of the items by value, for the value icon.
  late final icons = ItemIcons(() {
    if (_context.mounted) _context.notifyListeners();
  });
  late SelectController _controller;
  void Function()? _detach;
  bool _owned = false;

  SelectController get controller => _controller;
  SdkSelectOptions get options => _context.options;
  String get id => options.id;
  String get listId => '$id-listbox';
  String optionId(String value) => '$id-option-${Uri.encodeComponent(value)}';
  bool get disabled => _controller.disabled || _context.formDisabled;

  var _labels = 0, _triggers = 0;
  PrimitivePartBinding _count(void Function(int delta) change) {
    void notify() {
      if (_context.mounted) _context.notifyListeners();
    }

    change(1);
    Future.microtask(notify);
    var bound = true;
    return (
      update: (_) {},
      dispose: () {
        if (!bound) return;
        bound = false;
        change(-1);
        Future.microtask(notify);
      },
    );
  }

  /// Chooses [values]. The [event] behind the change reaches onValueChange.
  bool setValue(List<String> values, {Object? event}) =>
      _context.mounted &&
      !_controller.disabled &&
      withChangeEvent(event, () => _controller.setValues(values));

  /// Restores the default selection when the owning form resets.
  bool reset() => _context.mounted && _controller.reset();

  /// Takes the value the browser restored from the form state it saved, a
  /// JSON list of keys, as on going back to the page. It lands on a disabled
  /// or read-only select too, as on a native one, with the reason
  /// [SelectReason.restore]. Keys whose items haven't arrived are kept, and
  /// submitted, until they do. Returns whether the value changed.
  bool restoreFormState(String saved) =>
      _context.mounted &&
      _controller.restore(savedFormKeys(saved, multiple: _controller.multiple));

  void _use(SelectController next, {bool owned = false}) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    if (_owned) _controller.dispose();
    _owned = owned;
    _controller = next;
    _detach = _context.listenTo(next, () {
      if (!_context.setState(next.selectedValues)) _context.notifyListeners();
    });
    _context.setState(next.selectedValues);
  }

  void _create({required bool keep}) {
    final o = options;
    final before = keep ? _controller : null;
    _use(
      SelectController(
        o.items,
        initialValues: o.value ?? before?.selectedValues ?? o.defaultValue,
        // A form reset returns to the default; a controlled value with no
        // default stays, as it has nothing else to return to.
        resetValues: o.value != null && o.defaultValue.isEmpty
            ? null
            : o.defaultValue,
        multiple: o.multiple,
        disabled: o.disabled,
        readOnly: o.readOnly,
        required: o.required,
        loop: o.loop,
        controlled: o.value != null,
        controlledOpen: o.open,
        initialOpen: o.defaultOpen,
        controlledQuery: o.query,
        initialQuery: o.defaultQuery,
        emptyItems: o.emptyItems,
        filter: o.filter,
        dismissible: o.dismissible,
        valueToLabel: o.valueToLabel,
        selectAllLabel: o.selectAllLabel,
        groupSelectAllLabel: o.groupSelectAllLabel == null
            ? null
            : (group) => _context.options.groupSelectAllLabel!(group),
        onChange: (change) => _context.options.onValueChange?.call(change),
        onOpenChange: (change) => _context.options.onOpenChange?.call(change),
        onQueryChange: (change) => _context.options.onQueryChange?.call(change),
        onHighlight: (value, index) =>
            _context.options.onHighlight?.call(value, index),
        onDismissAttempt: (reason) =>
            _context.options.onDismissAttempt?.call(reason),
      ),
      owned: true,
    );
  }

  static bool _sameOptions(List<SelectOption> a, List<SelectOption> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  /// Times typeahead keys reported through the trigger.
  final _typeaheadClock = Stopwatch()..start();

  bool _key(String key) {
    final c = _controller;
    if (!_context.mounted || disabled) return false;
    if (key == 'Tab') {
      // Tab leaves the trigger; the list closes and focus moves on.
      if (c.isOpen) c.dismiss(reason: PopupReason.focusOut);
      return false;
    }
    if (key.runes.length == 1 && key != ' ') {
      return c.type(key, _typeaheadClock.elapsed);
    }
    switch (key) {
      case 'ArrowDown' when !c.isOpen:
      case 'ArrowUp' when !c.isOpen:
      case 'Enter' when !c.isOpen:
      case ' ' when !c.isOpen:
        c.open(reason: PopupReason.triggerPress);
        if (key == 'ArrowUp') c.boundary(last: true);
      case 'ArrowDown':
        c.step(1);
      case 'ArrowUp':
        c.step(-1);
      case 'Home' when c.isOpen:
        c.boundary(last: false);
      case 'End' when c.isOpen:
        c.boundary(last: true);
      case 'Enter' || ' ':
        c.chooseAndClose();
      case 'Escape' when c.isOpen:
        c.dismiss(reason: PopupReason.escapeKey);
      default:
        return false;
    }
    return true;
  }

  SelectFormState _form() => (
    name: options.name,
    form: options.form,
    values: _controller.selectedValues,
    required: _controller.required,
    disabled: disabled,
  );

  SelectItemState _item(String value) {
    final c = _controller;
    final option = c.listRows.where((o) => o.value == value).firstOrNull;
    final itemDisabled = disabled || (option?.disabled ?? true);
    return (
      id: optionId(value),
      label: option?.label ?? value,
      active: c.active == value,
      selected: c.isSelected(value),
      disabled: itemDisabled,
      press: () {
        if (!_context.mounted || itemDisabled) return;
        c.choose(value);
        if (!c.multiple) c.dismiss(reason: PopupReason.itemPress);
      },
      highlight: () {
        if (_context.mounted && !itemDisabled) c.highlight(value);
      },
    );
  }

  ListSelectAllState _selectAll(String key) {
    final c = _controller;
    final row = c.listRows
        .whereType<SelectAllOption>()
        .where((o) => o.value == key)
        .firstOrNull;
    final blocked = disabled || (row?.disabled ?? true);
    return (
      id: optionId(key),
      label: row?.label ?? '',
      group: row?.group,
      checked: row?.checked ?? false,
      indeterminate: row?.indeterminate ?? false,
      active: c.active == key,
      disabled: blocked,
      press: () {
        if (_context.mounted && !blocked) c.choose(key);
      },
      highlight: () {
        if (_context.mounted && !blocked) c.highlight(key);
      },
    );
  }

  SelectValueState _value() {
    final selected = _controller.selectedOptions;
    return (
      selected: selected,
      text: selected.isEmpty
          ? options.placeholder
          : selected.map((o) => o.label).join(', '),
      placeholder: selected.isEmpty,
    );
  }
}

final selectPrimitive =
    PrimitiveDefinition<SdkSelectOptions, List<String>, SelectApi, SelectParts>(
      name: 'select',
      schema: primitiveSchemas['select']!,
      initial: (options) =>
          options.controller?.selectedValues ??
          options.value ??
          options.defaultValue,
      api: SelectApi._,
      observedKey: 'value',
      restore: (api, value) => api.setValue(value),
      agentActions: (_, api) => api.disabled || api.controller.readOnly
          ? const {}
          : api.controller.observationActions(),
      bindings: (api) => {
        'group-label': api._groupLabels.bind,
        'label': (_) => api._count((delta) => api._labels += delta),
        'trigger': (_) => api._count((delta) => api._triggers += delta),
      },
      agentItems: (_, api) =>
          api.controller.formOptions.map((option) => option.agentItem),
      // Whether its list is open, which an agent opens to read its options.
      agentState: (_, api) => {'open': api.controller.isOpen},
      parts: (_, api) => (
        root: PrimitiveSlot<void, ({bool open, bool disabled, bool multiple})>(
          (_) => (
            open: api.controller.isOpen,
            disabled: api.disabled,
            multiple: api.controller.multiple,
          ),
        ),
        label: PrimitiveSlot<void, ({String id, String control})>(
          (_) => (id: '${api.id}-label', control: '${api.id}-trigger'),
        ),
        trigger: PrimitiveSlot<void, SelectTriggerState>(
          (_) => (
            id: '${api.id}-trigger',
            listId: api.listId,
            labelledBy: api._labels > 0 || api._triggers == 0
                ? '${api.id}-label'
                : null,
            open: api.controller.isOpen,
            disabled: api.disabled,
            invalid: api.controller.invalid,
            activeId: switch (api.controller.active) {
              final active? when api.controller.isOpen => api.optionId(active),
              _ => null,
            },
            press: () {
              if (!api._context.mounted || api.disabled) return;
              if (api.controller.latestOpen) {
                api.controller.dismiss(reason: PopupReason.triggerPress);
              } else {
                api.controller.open(reason: PopupReason.triggerPress);
              }
            },
            key: api._key,
          ),
        ),
        value: PrimitiveSlot<void, SelectValueState>((_) => api._value()),
        content: PrimitiveSlot<void, ({bool open, String id})>(
          (_) => (open: api.controller.isOpen, id: '${api.id}-content'),
        ),
        viewport: PrimitiveSlot<void, ({List<SelectOption> rows})>(
          (_) => (rows: api.controller.listRows),
        ),
        list: PrimitiveSlot<void, ({String id, String label, bool multiple})>(
          (_) => (
            id: api.listId,
            label: api.options.label,
            multiple: api.controller.multiple,
          ),
        ),
        input:
            PrimitiveSlot<void, ({String query, void Function(String) change})>(
              (_) => (
                query: api.controller.query,
                change: (query) {
                  if (api._context.mounted) api.controller.setQuery(query);
                },
              ),
            ),
        valueIcon: PrimitiveSlot<void, ValueIconState>((_) {
          final icon = api.icons.selected(api.controller.selectedValues);
          return (present: icon != null, icon: icon, hidden: true);
        }),
        item: PrimitiveSlot<String, SelectItemState>(api._item),
        itemIcon: PrimitiveSlot<ItemIconProps, ItemIconState>(
          (icon) => itemIconState(
            'select-item-icon',
            icon,
            active: api.controller.active == icon.item,
          ),
        ),
        itemText: PrimitiveSlot<String, ({String id, String text})>(
          (value) =>
              (id: '${api.optionId(value)}-text', text: api._item(value).label),
        ),
        itemIndicator: PrimitiveSlot<String, ({bool selected})>(
          (value) => (selected: api.controller.isSelected(value)),
        ),
        group: PrimitiveSlot<String, ({String id, String? labelledBy})>(
          (group) => (
            id: '${api.id}-group-$group',
            labelledBy: api._groupLabels.labelledBy(
              group,
              '${api.id}-group-$group-label',
            ),
          ),
        ),
        groupLabel: PrimitiveSlot<String, ({String id})>(
          (group) => (id: '${api.id}-group-$group-label'),
        ),
        separator: PrimitiveSlot<void, ({String role})>(
          (_) => (role: 'separator'),
        ),
        empty: PrimitiveSlot<void, ({bool empty})>(
          (_) => (
            empty:
                api.controller.status == AsyncOptionsStatus.idle &&
                api.controller.visible.isEmpty,
          ),
        ),
        status:
            PrimitiveSlot<void, ({AsyncOptionsStatus status, Object? error})>(
              (_) => (
                status: api.controller.status,
                error: api.controller.loadError,
              ),
            ),
        clear: PrimitiveSlot<void, ({bool hidden, void Function() press})>(
          (_) => (
            hidden: api.controller.selectedValues.isEmpty,
            press: () {
              if (api._context.mounted && !api.disabled) api.controller.clear();
            },
          ),
        ),
        arrow: PrimitiveSlot<void, ({bool open})>(
          (_) => (open: api.controller.isOpen),
        ),
        scrollUpArrow: PrimitiveSlot<void, SelectScrollArrowState>(
          (_) =>
              (direction: -1, listId: api.listId, open: api.controller.isOpen),
        ),
        scrollDownArrow: PrimitiveSlot<void, SelectScrollArrowState>(
          (_) =>
              (direction: 1, listId: api.listId, open: api.controller.isOpen),
        ),
        selectAll: PrimitiveSlot<String, ListSelectAllState>(api._selectAll),
        formInput: PrimitiveSlot<void, SelectFormState>((_) => api._form()),
        valueInput: PrimitiveSlot<void, SelectFormState>((_) => api._form()),
      ),
    );
