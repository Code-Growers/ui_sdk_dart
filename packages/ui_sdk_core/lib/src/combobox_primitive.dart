import 'item_icons.dart';
import 'group_labels.dart';
import 'async_options.dart';
import 'combobox.dart';
import 'controller.dart';
import 'listbox.dart';
import 'list_composition.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'select.dart';

class SdkComboboxOptions {
  /// Renders [controller]'s suggestions and selection.
  const SdkComboboxOptions({
    required this.id,
    required ComboboxController this.controller,
    this.label = 'Combobox',
    this.placeholder,
    this.name,
    this.form,
    this.required = false,
  }) : items = const [],
       value = null,
       defaultValue = const [],
       onValueChange = null,
       multiple = false,
       maxSelected = null,
       query = null,
       defaultQuery = null,
       onQueryChange = null,
       open = null,
       defaultOpen = false,
       onOpenChange = null,
       emptyItems = null,
       filter = SuggestionFilter.contains,
       autoHighlight = ComboboxAutoHighlight.none,
       keepQuery = false,
       allowCustomValue = false,
       onHighlight = null,
       loop = true,
       disabled = false,
       readOnly = false,
       dismissible = true,
       onDismissAttempt = null;

  /// Non-null [value], [query] or [open] give ownership of that state to the
  /// caller.
  const SdkComboboxOptions.declarative({
    required this.id,
    required this.items,
    this.label = 'Combobox',
    this.placeholder,
    this.value,
    this.defaultValue = const [],
    this.onValueChange,
    this.multiple = false,
    this.maxSelected,
    this.query,
    this.defaultQuery,
    this.onQueryChange,
    this.open,
    this.defaultOpen = false,
    this.onOpenChange,
    this.emptyItems,
    this.filter = SuggestionFilter.contains,
    this.autoHighlight = ComboboxAutoHighlight.none,
    this.keepQuery = false,
    this.allowCustomValue = false,
    this.onHighlight,
    this.loop = true,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.dismissible = true,
    this.onDismissAttempt,
  }) : controller = null;

  /// Prefixes the input, list and option ids.
  final String id;
  final ComboboxController? controller;
  final String label;
  final String? placeholder, name, form;
  final List<SelectOption> items;
  final List<SelectOption>? emptyItems;
  final List<String>? value;
  final List<String> defaultValue;
  final void Function(ValueChange<List<String>, ListboxReason> change)?
  onValueChange;
  final bool multiple;
  final int? maxSelected;
  final String? query, defaultQuery;
  final void Function(QueryChange<SuggestionReason> change)? onQueryChange;
  final bool? open;
  final bool defaultOpen;
  final void Function(ValueChange<bool, SuggestionReason> change)? onOpenChange;
  final SuggestionFilter filter;
  final ComboboxAutoHighlight autoHighlight;
  final bool keepQuery, allowCustomValue;
  final void Function(String? value, int index)? onHighlight;
  final bool loop, disabled, readOnly, required, dismissible;
  final void Function(SuggestionReason reason)? onDismissAttempt;
}

class SdkAutocompleteOptions {
  /// Renders [controller]'s suggestions and text.
  const SdkAutocompleteOptions({
    required this.id,
    required AutocompleteController this.controller,
    this.label = 'Autocomplete',
    this.placeholder,
    this.name,
    this.form,
    this.required = false,
  }) : items = const [],
       value = null,
       defaultValue = '',
       onValueChange = null,
       open = null,
       defaultOpen = false,
       onOpenChange = null,
       onSubmit = null,
       emptyItems = null,
       filter = SuggestionFilter.contains,
       inlineComplete = false,
       autoHighlight = false,
       openOnFocus = false,
       submitOnSelect = false,
       onHighlight = null,
       loop = true,
       disabled = false,
       readOnly = false,
       dismissible = true,
       onDismissAttempt = null;

  /// Non-null [value] or [open] give ownership of that state to the caller.
  const SdkAutocompleteOptions.declarative({
    required this.id,
    required this.items,
    this.label = 'Autocomplete',
    this.placeholder,
    this.value,
    this.defaultValue = '',
    this.onValueChange,
    this.open,
    this.defaultOpen = false,
    this.onOpenChange,
    this.onSubmit,
    this.emptyItems,
    this.filter = SuggestionFilter.contains,
    this.inlineComplete = false,
    this.autoHighlight = false,
    this.openOnFocus = false,
    this.submitOnSelect = false,
    this.onHighlight,
    this.loop = true,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.dismissible = true,
    this.onDismissAttempt,
  }) : controller = null;

  /// Prefixes the input, list and option ids.
  final String id;
  final AutocompleteController? controller;
  final String label;
  final String? placeholder, name, form;
  final List<SelectOption> items;
  final List<SelectOption>? emptyItems;
  final String? value;
  final String defaultValue;
  final void Function(QueryChange<SuggestionReason> change)? onValueChange;
  final bool? open;
  final bool defaultOpen;
  final void Function(ValueChange<bool, SuggestionReason> change)? onOpenChange;
  final void Function(String text)? onSubmit;
  final SuggestionFilter filter;
  final bool inlineComplete, autoHighlight, openOnFocus, submitOnSelect;
  final void Function(String? value, int index)? onHighlight;
  final bool loop, disabled, readOnly, required, dismissible;
  final void Function(SuggestionReason reason)? onDismissAttempt;
}

/// The text input. Report edits with [edit] and keys with [key].
typedef SuggestionsInputState = ({
  String id,
  String listId,
  String text,
  bool open,
  bool disabled,
  bool readOnly,
  String? activeId,

  /// Edits the text. Pass `searching` when the input searches instead of
  /// showing the value, like one in the popup: deleting its text then keeps
  /// a combobox's selection.
  void Function(String text, {bool composing, bool searching}) edit,
  bool Function(
    String key, {
    bool alt,
    bool meta,
    bool control,
    bool shift,
    bool apple,
  })
  key,
});
typedef SuggestionsItemState = ({
  String id,
  String label,
  bool active,
  bool selected,
  bool disabled,
  void Function() press,
  void Function() highlight,
});
typedef SuggestionsFormState = ({
  String? name,
  String? form,
  List<String> values,
  bool required,
  bool disabled,
});
typedef _Press = ({bool open, void Function() press});
typedef _Status = ({AsyncOptionsStatus status, Object? error});

typedef ComboboxParts = ({
  PrimitiveSlot<void, ({bool open, bool disabled, bool multiple})> root,
  PrimitiveSlot<void, ({String id, String control})> label,
  PrimitiveSlot<void, SuggestionsInputState> input,
  PrimitiveSlot<void, _Press> trigger,
  PrimitiveSlot<void, ({bool open, String id})> content,
  PrimitiveSlot<void, ({List<SelectOption> rows})> viewport,
  PrimitiveSlot<void, ({String query})> header,
  PrimitiveSlot<void, ({String id, String label, bool multiple})> list,
  PrimitiveSlot<String, SuggestionsItemState> item,
  PrimitiveSlot<String, ({String id, String text})> itemText,
  PrimitiveSlot<ItemIconProps, ItemIconState> itemIcon,
  PrimitiveSlot<String, ({bool selected})> itemIndicator,
  PrimitiveSlot<String, ({String id, String? labelledBy})> group,
  PrimitiveSlot<String, ({String id})> groupLabel,
  PrimitiveSlot<void, ({String role})> separator,
  PrimitiveSlot<void, ({bool empty})> empty,
  PrimitiveSlot<void, _Status> status,
  PrimitiveSlot<void, ({bool hidden, void Function() press})> clear,
  PrimitiveSlot<void, ({List<SelectOption> selected, String text})> value,
  PrimitiveSlot<void, ValueIconState> valueIcon,
  PrimitiveSlot<void, ({bool open})> arrow,
  PrimitiveSlot<void, SuggestionsFormState> formInput,
  PrimitiveSlot<void, SuggestionsFormState> valueInput,
});

typedef AutocompleteParts = ({
  PrimitiveSlot<void, ({String id, String control})> label,
  PrimitiveSlot<void, SuggestionsInputState> input,
  PrimitiveSlot<void, _Press> trigger,
  PrimitiveSlot<void, ({bool hidden, void Function() press})> clear,
  PrimitiveSlot<void, ({bool open, String id})> content,
  PrimitiveSlot<void, ({List<SelectOption> rows})> viewport,
  PrimitiveSlot<void, ({String query})> header,
  PrimitiveSlot<void, ({String id, String label, bool multiple})> list,
  PrimitiveSlot<String, SuggestionsItemState> item,
  PrimitiveSlot<String, ({String id, String text})> itemText,
  PrimitiveSlot<ItemIconProps, ItemIconState> itemIcon,
  PrimitiveSlot<String, ({String id, String? labelledBy})> group,
  PrimitiveSlot<String, ({String id})> groupLabel,
  PrimitiveSlot<void, ({String role})> separator,
  PrimitiveSlot<void, ({bool empty})> empty,
  PrimitiveSlot<void, _Status> status,
  PrimitiveSlot<void, ({bool open})> arrow,
});

/// The shared state of a typed combobox or autocomplete.
abstract class SuggestionsApi<O, S, C extends SuggestionsController> {
  SuggestionsApi._(this._context) {
    O? previous;
    void bind(O options) {
      final old = previous;
      previous = options;
      if (_supplied(options) case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          _supplied(old) != null ||
          _recreate(old, options)) {
        _use(_build(keep: old != null), owned: true);
      } else {
        _sync(old, options);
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

  final PrimitiveContext<O, S> _context;
  late final _groupLabels = BoundGroupLabels(() {
    if (_context.mounted) _context.notifyListeners();
  });

  /// The icons of the items by value, for the value icon.
  late final icons = ItemIcons(() {
    if (_context.mounted) _context.notifyListeners();
  });
  late C _controller;
  void Function()? _detach;
  bool _owned = false;

  C get controller => _controller;
  O get options => _context.options;
  String get id;
  String get label;
  String get listId => '$id-listbox';
  String optionId(String value) => '$id-option-${Uri.encodeComponent(value)}';
  bool get disabled => _controller.disabled || _context.formDisabled;

  C? _supplied(O options);
  bool _recreate(O old, O next);
  void _sync(O old, O next);
  C _build({required bool keep});
  S _state();

  bool setOpen(bool open) {
    if (!_context.mounted) return false;
    open ? _controller.show() : _controller.dismiss();
    return _controller.isOpen == open;
  }

  void _use(C next, {bool owned = false}) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    if (_owned) _controller.dispose();
    _owned = owned;
    _controller = next;
    _detach = _context.listenTo(next, () {
      if (!_context.setState(_state())) _context.notifyListeners();
    });
    _context.setState(_state());
  }

  SuggestionsInputState _input() => (
    id: '$id-input',
    listId: listId,
    text: _controller.query,
    open: _controller.isOpen,
    disabled: disabled,
    readOnly: _controller.readOnly,
    activeId: switch (_controller.active) {
      final active? when _controller.isOpen => optionId(active),
      _ => null,
    },
    edit: (text, {composing = false, searching = false}) {
      if (!_context.mounted || disabled) return;
      switch (_controller) {
        case final ComboboxController c:
          c.edit(text, composing: composing, searching: searching);
        case final c:
          c.edit(text, composing: composing);
      }
    },
    key:
        (
          key, {
          alt = false,
          meta = false,
          control = false,
          shift = false,
          apple = false,
        }) =>
            _context.mounted &&
            !disabled &&
            _controller.handleKey(
              key,
              alt: alt,
              meta: meta,
              control: control,
              shift: shift,
              apple: apple,
            ),
  );

  SuggestionsItemState _item(String value) {
    final c = _controller;
    final option = c.listRows.where((o) => o.value == value).firstOrNull;
    final blocked = disabled || option == null || c.blocked(option);
    return (
      id: optionId(value),
      label: option?.label ?? value,
      active: c.active == value,
      selected: c.selected.contains(value),
      disabled: blocked,
      press: () {
        if (_context.mounted && !blocked) c.choose(value);
      },
      highlight: () {
        if (_context.mounted && !blocked) c.hover(value);
      },
    );
  }

  _Press _trigger() => (
    open: _controller.isOpen,
    press: () {
      if (_context.mounted && !disabled) _controller.pressTrigger();
    },
  );

  ({bool hidden, void Function() press}) _clear() => (
    hidden: !_controller.showClearButton,
    press: () {
      if (_context.mounted && !disabled) _controller.pressClear();
    },
  );

  Map<String, AgentMethod> _agentActions() {
    final c = _controller;
    if (disabled || c.readOnly) return const {};
    return {
      'setOpen': (args) =>
          args.length == 1 &&
          args.single is bool &&
          setOpen(args.single as bool),
      'setValue': (args) => args.length == 1 && c.applyAgentValue(args.single),
      'clear': (args) => args.isEmpty && (!c.hasValue || c.clear()),
      if (c is ComboboxController)
        'setQuery': (args) =>
            args.length == 1 &&
            args.single is String &&
            (c.query == args.single ||
                c.setQuery(args.single as String) && c.query == args.single),
    };
  }

  ({String id, String control}) _label() =>
      (id: '$id-label', control: '$id-input');
  ({bool open, String id}) _content() =>
      (open: _controller.isOpen, id: '$id-content');
  ({List<SelectOption> rows}) _viewport() => (rows: _controller.listRows);
  ({String query}) _header() => (query: _controller.query);
  ({String id, String label, bool multiple}) _list() =>
      (id: listId, label: label, multiple: _controller.multiple);
  ({String id, String text}) _itemText(String value) =>
      (id: '${optionId(value)}-text', text: _item(value).label);
  ({String id, String? labelledBy}) _group(String group) => (
    id: '$id-group-$group',
    labelledBy: _groupLabels.labelledBy(group, '$id-group-$group-label'),
  );
  ({String id}) _groupLabel(String group) => (id: '$id-group-$group-label');
  ({bool empty}) _empty() =>
      (empty: _controller.isOpen && _controller.listRows.isEmpty);
  _Status _status() =>
      (status: _controller.status, error: _controller.loadError);
}

class ComboboxApi
    extends
        SuggestionsApi<SdkComboboxOptions, List<String>, ComboboxController> {
  ComboboxApi._(super.context) : super._();

  @override
  String get id => options.id;
  @override
  String get label => options.label;

  bool setValue(List<String> values) =>
      _context.mounted && !disabled && _controller.applyValue(values);

  /// Restores the default selection when the owning form resets.
  void reset() {
    if (_context.mounted) _controller.reset();
  }

  /// Takes the value the browser restored from the form state it saved, a
  /// JSON list of keys, as on going back to the page. It lands on a disabled
  /// or read-only combobox too, as on a native control, with the reason
  /// [ListboxReason.restore]. Keys whose items haven't arrived are kept, and
  /// submitted, until they do. Returns whether the value changed.
  bool restoreFormState(String saved) =>
      _context.mounted &&
      _controller.restore(savedFormKeys(saved, multiple: _controller.multiple));

  @override
  ComboboxController? _supplied(SdkComboboxOptions options) =>
      options.controller;

  @override
  bool _recreate(SdkComboboxOptions old, SdkComboboxOptions next) =>
      old.multiple != next.multiple ||
      old.maxSelected != next.maxSelected ||
      (old.value == null) != (next.value == null) ||
      (old.query == null) != (next.query == null) ||
      (old.open == null) != (next.open == null) ||
      old.filter != next.filter ||
      old.keepQuery != next.keepQuery ||
      old.allowCustomValue != next.allowCustomValue ||
      old.loop != next.loop ||
      old.disabled != next.disabled ||
      old.readOnly != next.readOnly ||
      old.dismissible != next.dismissible;

  @override
  void _sync(SdkComboboxOptions old, SdkComboboxOptions next) {
    final c = _controller;
    if (!identical(old.items, next.items)) c.replaceOptions(next.items);
    if (!identical(old.emptyItems, next.emptyItems)) {
      c.replaceEmptyOptions(next.emptyItems);
    }
    c.autoHighlightMode = next.autoHighlight;
    if (next.value case final value?) c.syncValue(value);
    if (next.query case final query?) c.syncQuery(query);
    if (next.open case final open?) c.syncOpen(open);
  }

  @override
  ComboboxController _build({required bool keep}) {
    final o = options;
    return ComboboxController(
      o.items,
      initial: o.value ?? (keep ? _controller.selected : o.defaultValue),
      // A form reset returns to the default; a controlled value with no
      // default stays, as it has nothing else to return to.
      resetValues: o.value != null && o.defaultValue.isEmpty
          ? null
          : o.defaultValue,
      multiple: o.multiple,
      maxSelected: o.maxSelected,
      keepQuery: o.keepQuery,
      allowCustomValue: o.allowCustomValue,
      controlled: o.value != null,
      initialQuery: o.defaultQuery,
      controlledQuery: o.query,
      autoHighlightMode: o.autoHighlight,
      loop: o.loop,
      initialOpen: o.defaultOpen,
      controlledOpen: o.open,
      dismissible: o.dismissible,
      emptyItems: o.emptyItems,
      filter: o.filter,
      disabled: o.disabled,
      readOnly: o.readOnly,
      onChange: (change) => _context.options.onValueChange?.call(change),
      onQueryChange: (change) => _context.options.onQueryChange?.call(change),
      onOpenChange: (change) => _context.options.onOpenChange?.call(change),
      onHighlight: (value, index) =>
          _context.options.onHighlight?.call(value, index),
      onDismissAttempt: (reason) =>
          _context.options.onDismissAttempt?.call(reason),
    );
  }

  @override
  List<String> _state() => _controller.selected;

  SuggestionsFormState _form() => (
    name: options.name,
    form: options.form,
    values: _controller.selected,
    required: options.required,
    disabled: disabled,
  );
}

class AutocompleteApi
    extends
        SuggestionsApi<SdkAutocompleteOptions, String, AutocompleteController> {
  AutocompleteApi._(super.context) : super._();

  @override
  String get id => options.id;
  @override
  String get label => options.label;

  bool setValue(String text) =>
      _context.mounted && _controller.applyValue(text);

  /// Restores the default text when the owning form resets.
  void reset() {
    if (_context.mounted) _controller.reset();
  }

  @override
  AutocompleteController? _supplied(SdkAutocompleteOptions options) =>
      options.controller;

  @override
  bool _recreate(SdkAutocompleteOptions old, SdkAutocompleteOptions next) =>
      (old.value == null) != (next.value == null) ||
      (old.open == null) != (next.open == null) ||
      old.filter != next.filter ||
      old.inlineComplete != next.inlineComplete ||
      old.autoHighlight != next.autoHighlight ||
      old.openOnFocus != next.openOnFocus ||
      old.submitOnSelect != next.submitOnSelect ||
      old.loop != next.loop ||
      old.disabled != next.disabled ||
      old.readOnly != next.readOnly ||
      old.dismissible != next.dismissible;

  @override
  void _sync(SdkAutocompleteOptions old, SdkAutocompleteOptions next) {
    final c = _controller;
    if (!identical(old.items, next.items)) c.replaceOptions(next.items);
    if (!identical(old.emptyItems, next.emptyItems)) {
      c.replaceEmptyOptions(next.emptyItems);
    }
    if (next.value case final value?) c.syncValue(value);
    if (next.open case final open?) c.syncOpen(open);
  }

  @override
  AutocompleteController _build({required bool keep}) {
    final o = options;
    return AutocompleteController(
      o.items,
      initial: keep ? _controller.query : o.defaultValue,
      controlledValue: o.value,
      inlineComplete: o.inlineComplete,
      openOnFocus: o.openOnFocus,
      submitOnSelect: o.submitOnSelect,
      autoHighlight: o.autoHighlight,
      loop: o.loop,
      initialOpen: o.defaultOpen,
      controlledOpen: o.open,
      dismissible: o.dismissible,
      emptyItems: o.emptyItems,
      filter: o.filter,
      disabled: o.disabled,
      readOnly: o.readOnly,
      onQueryChange: (change) => _context.options.onValueChange?.call(change),
      onOpenChange: (change) => _context.options.onOpenChange?.call(change),
      onSubmit: (text) => _context.options.onSubmit?.call(text),
      onHighlight: (value, index) =>
          _context.options.onHighlight?.call(value, index),
      onDismissAttempt: (reason) =>
          _context.options.onDismissAttempt?.call(reason),
    );
  }

  @override
  String _state() => _controller.query;
}

final comboboxPrimitive =
    PrimitiveDefinition<
      SdkComboboxOptions,
      List<String>,
      ComboboxApi,
      ComboboxParts
    >(
      name: 'combobox',
      schema: primitiveSchemas['combobox']!,
      initial: (options) =>
          options.controller?.selected ?? options.value ?? options.defaultValue,
      api: ComboboxApi._,
      observedKey: 'value',
      restore: (api, value) => api.setValue(value),
      agentActions: (_, api) => api._agentActions(),
      agentItems: (_, api) => api._controller.agentItems,
      // Whether its list is open, which an agent opens to read its options.
      agentState: (_, api) => {'open': api.controller.isOpen},
      bindings: (api) => {'group-label': api._groupLabels.bind},
      parts: (_, api) => (
        root: PrimitiveSlot<void, ({bool open, bool disabled, bool multiple})>(
          (_) => (
            open: api.controller.isOpen,
            disabled: api.disabled,
            multiple: api.controller.multiple,
          ),
        ),
        label: PrimitiveSlot((_) => api._label()),
        input: PrimitiveSlot((_) => api._input()),
        trigger: PrimitiveSlot((_) => api._trigger()),
        content: PrimitiveSlot((_) => api._content()),
        viewport: PrimitiveSlot((_) => api._viewport()),
        header: PrimitiveSlot((_) => api._header()),
        list: PrimitiveSlot((_) => api._list()),
        item: PrimitiveSlot(api._item),
        itemText: PrimitiveSlot(api._itemText),
        itemIcon: PrimitiveSlot(
          (icon) => itemIconState(
            'combobox-item-icon',
            icon,
            active: api.controller.active == icon.item,
          ),
        ),
        itemIndicator: PrimitiveSlot(
          (value) => (selected: api.controller.selected.contains(value)),
        ),
        group: PrimitiveSlot(api._group),
        groupLabel: PrimitiveSlot(api._groupLabel),
        separator: PrimitiveSlot((_) => (role: 'separator')),
        empty: PrimitiveSlot((_) => api._empty()),
        status: PrimitiveSlot((_) => api._status()),
        clear: PrimitiveSlot((_) => api._clear()),
        value: PrimitiveSlot(
          (_) => (
            selected: api.controller.selectedOptions,
            text: api.controller.selectedOptions.map((o) => o.label).join(', '),
          ),
        ),
        valueIcon: PrimitiveSlot((_) {
          final icon = api.icons.selected(api.controller.selected);
          return (present: icon != null, icon: icon, hidden: true);
        }),
        arrow: PrimitiveSlot((_) => (open: api.controller.isOpen)),
        formInput: PrimitiveSlot((_) => api._form()),
        valueInput: PrimitiveSlot((_) => api._form()),
      ),
    );

final autocompletePrimitive =
    PrimitiveDefinition<
      SdkAutocompleteOptions,
      String,
      AutocompleteApi,
      AutocompleteParts
    >(
      name: 'autocomplete',
      schema: primitiveSchemas['autocomplete']!,
      initial: (options) =>
          options.controller?.query ?? options.value ?? options.defaultValue,
      api: AutocompleteApi._,
      observedKey: 'value',
      restore: (api, value) => api.setValue(value),
      agentActions: (_, api) => api._agentActions(),
      agentItems: (_, api) => api._controller.agentItems,
      // Whether its list is open, which an agent opens to read its options.
      agentState: (_, api) => {'open': api.controller.isOpen},
      bindings: (api) => {'group-label': api._groupLabels.bind},
      parts: (_, api) => (
        label: PrimitiveSlot((_) => api._label()),
        input: PrimitiveSlot((_) => api._input()),
        trigger: PrimitiveSlot((_) => api._trigger()),
        clear: PrimitiveSlot((_) => api._clear()),
        content: PrimitiveSlot((_) => api._content()),
        viewport: PrimitiveSlot((_) => api._viewport()),
        header: PrimitiveSlot((_) => api._header()),
        list: PrimitiveSlot((_) => api._list()),
        item: PrimitiveSlot(api._item),
        itemText: PrimitiveSlot(api._itemText),
        itemIcon: PrimitiveSlot(
          (icon) => itemIconState(
            'autocomplete-item-icon',
            icon,
            active: api.controller.active == icon.item,
          ),
        ),
        group: PrimitiveSlot(api._group),
        groupLabel: PrimitiveSlot(api._groupLabel),
        separator: PrimitiveSlot((_) => (role: 'separator')),
        empty: PrimitiveSlot((_) => api._empty()),
        status: PrimitiveSlot((_) => api._status()),
        arrow: PrimitiveSlot((_) => (open: api.controller.isOpen)),
      ),
    );
