import 'group_labels.dart';
import 'dart:async';

import 'controller.dart';
import 'listbox.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'select.dart';

class SdkListboxOptions {
  /// Renders [controller]'s options and selection.
  const SdkListboxOptions({
    required ListboxController this.controller,
    this.horizontal = false,
    this.virtualFocus = false,
    this.name,
    this.form,
  }) : value = null,
       defaultValue = const [],
       onValueChange = null,
       multiple = false,
       automatic = null,
       deselectable = false,
       loop = true,
       disabled = false,
       readOnly = false,
       required = false,
       onHighlight = null;

  /// The item parts are the options. A non-null [value] gives ownership of
  /// the selection to the caller.
  const SdkListboxOptions.declarative({
    this.value,
    this.defaultValue = const [],
    this.onValueChange,
    this.multiple = false,
    this.automatic,
    this.deselectable = false,
    this.horizontal = false,
    this.loop = true,
    this.virtualFocus = false,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.onHighlight,
  }) : controller = null;

  final ListboxController? controller;
  final List<String>? value;
  final List<String> defaultValue;
  final void Function(ValueChange<List<String>, ListboxReason> change)?
  onValueChange;
  final bool multiple, deselectable, loop, disabled, readOnly, required;

  /// Whether moving the highlight selects. Defaults to single selection.
  final bool? automatic;
  final bool horizontal;

  /// Keeps focus on the root and points at the highlighted item.
  final bool virtualFocus;
  final String? name, form;
  final void Function(String? value, int index)? onHighlight;
}

class ListboxItemProps {
  const ListboxItemProps(
    this.value, {
    this.label,
    this.disabled = false,
    this.confirm,
  });
  final String value;
  final String? label;
  final bool disabled;

  /// What a person must approve before an agent selects or drops this item, like "Gives full access".
  final String? confirm;
}

/// The list. Report keys with [key]; a handled key returns true.
typedef ListboxRootState = ({
  bool multiple,
  bool horizontal,
  bool disabled,
  bool readOnly,
  bool required,
  bool virtualFocus,
  String? active,
  List<String> value,
  bool Function(String key, {bool shift, bool modifier, bool rtl}) key,
});
typedef ListboxItemState = ({
  String value,
  bool selected,
  bool active,
  bool disabled,
  int index,
  int count,
  void Function({bool shift, bool modifier, bool touch}) press,
  void Function() focused,
});
typedef ListboxFormState = ({
  String? name,
  String? form,
  List<String> values,
  bool required,
  bool disabled,
});
typedef ListboxParts = ({
  PrimitiveSlot<void, ListboxRootState> root,
  PrimitiveSlot<ListboxItemProps, ListboxItemState> item,
  PrimitiveSlot<String, ({bool selected})> itemIndicator,
  PrimitiveSlot<String, ({bool selected})> itemIcon,
  PrimitiveSlot<String, ({String id, String? labelledBy})> group,
  PrimitiveSlot<String, ({String id})> groupLabel,
  PrimitiveSlot<void, ({bool horizontal})> separator,
  PrimitiveSlot<void, ListboxFormState> formInput,
  PrimitiveSlot<void, ListboxFormState> valueInput,
});

class _Registered {
  _Registered(this.option);
  SelectOption option;
}

class ListboxApi {
  ListboxApi._(this._context) {
    SdkListboxOptions? previous;
    void bind(SdkListboxOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          (old.value == null) != (options.value == null) ||
          old.multiple != options.multiple ||
          old.automatic != options.automatic ||
          old.deselectable != options.deselectable ||
          old.loop != options.loop ||
          old.disabled != options.disabled ||
          old.readOnly != options.readOnly ||
          old.required != options.required) {
        _create(keep: old != null);
      } else if (options.value case final value?) {
        _stopRestoring();
        _controller.syncValue(value);
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() => _detach?.call());
  }

  final PrimitiveContext<SdkListboxOptions, List<String>> _context;
  late final _groupLabels = BoundGroupLabels(() {
    if (_context.mounted) _context.notifyListeners();
  });
  late ListboxController _controller;
  void Function()? _detach;
  final _registered = <_Registered>[];
  bool _syncing = false;
  List<String> Function()? _order;
  void Function(String value)? _focus;

  ListboxController get controller => _controller;
  SdkListboxOptions get options => _context.options;
  bool get disabled => _controller.disabled || _context.formDisabled;
  bool get owned => options.controller == null;

  /// Reads the values of the rendered items in display order.
  void bindOrder(List<String> Function() order) => _order = order;

  bool Function(String value)? _hides;

  /// Tells which mounted options the page hides, which the keys skip.
  void bindHidden(bool Function(String value) hides) {
    _hides = hides;
    _controller.hidesOption = hides;
  }

  /// Moves focus to the rendered item with a value after keyboard moves.
  void bindFocusHandler(void Function(String value) focus) => _focus = focus;

  bool setValue(List<String> value) {
    if (!_context.mounted || disabled) return false;
    final held = _restoring;
    if (held != null) {
      // The list already holds the restored keys.
      if (value.toSet().length == held.length && held.every(value.contains)) {
        return false;
      }
      _restoring = null;
    }
    if (_controller.setValue(value)) {
      if (held != null) _stopRestoring();
      return true;
    }
    _restoring = held;
    return false;
  }

  /// Restores the default selection when the owning form resets.
  bool reset() {
    if (!_context.mounted) return false;
    _stopRestoring();
    return _controller.reset();
  }

  /// Saved keys the browser restored before their items mounted. The list
  /// holds and submits them until the items arrive, unless a write comes first.
  List<String>? _restoring;

  void _stopRestoring() {
    if (_restoring == null) return;
    _restoring = null;
    _desired = _controller.value;
    _complete = true;
    _context.setState(_controller.value);
  }

  /// Takes the value the browser restored from the form state it saved, a
  /// JSON list of keys, as on going back to the page. It lands on a disabled
  /// or read-only list too, as on a native one, with the reason
  /// [ListboxReason.restore]. Keys whose items haven't mounted are held, and
  /// submitted, until they do. Returns whether the value changed.
  bool restoreFormState(String saved) {
    if (!_context.mounted) return false;
    _stopRestoring();
    final keys = savedFormKeys(saved, multiple: _controller.multiple);
    final enabled = {
      for (final option in _controller.options)
        if (!option.disabled) option.value,
    };
    if (!owned || keys.every(enabled.contains)) {
      return _controller.restore(keys);
    }
    final controller = _controller, before = controller.value;
    final change = ValueChange(keys, ListboxReason.restore);
    options.onValueChange?.call(change);
    // A callback may have canceled the restore, or set a value of its own.
    if (!_context.mounted ||
        change.cancelled ||
        options.value != null ||
        !identical(controller, _controller) ||
        !identical(before, controller.value)) {
      return false;
    }
    _restoring = keys;
    _desired = keys;
    _complete = false;
    _context.setState(keys);
    return true;
  }

  void _use(ListboxController next) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    _controller = next;
    if (_hides case final hides?) next.hidesOption = hides;
    _detach = _context.listenTo(next, () {
      if (!_context.setState(_restoring ?? next.value)) {
        _context.notifyListeners();
      }
    });
    _context.setState(_restoring ?? next.value);
  }

  List<SelectOption> _options() {
    final byValue = {for (final r in _registered) r.option.value: r.option};
    final order = _order?.call().where(byValue.containsKey).toSet();
    return [
      for (final value in order ?? const <String>{}) byValue[value]!,
      for (final r in _registered)
        if (order == null || !order.contains(r.option.value)) r.option,
    ];
  }

  /// The selection an owned controller should start with, kept until its
  /// options have mounted.
  List<String> _desired = const [];
  bool _complete = true;

  void _create({required bool keep, List<String>? desired}) {
    final o = options;
    final before = keep ? _controller : null;
    final options_ = _options();
    final enabled = {
      for (final option in options_)
        if (!option.disabled) option.value,
    };
    if (o.value != null) _restoring = null;
    _desired =
        desired ?? o.value ?? _restoring ?? before?.value ?? o.defaultValue;
    var initial = _desired.where(enabled.contains).toList();
    if (!o.multiple && initial.length > 1) initial = [initial.first];
    _complete = initial.length == _desired.length;
    // Restored keys whose items have all arrived become the value.
    if (_complete) _restoring = null;
    _use(
      ListboxController(
        options_,
        initial: initial,
        // A form reset returns to the default; a controlled value with no
        // default stays, as it has nothing else to return to.
        resetValues: o.value != null && o.defaultValue.isEmpty
            ? null
            : o.defaultValue,
        multiple: o.multiple,
        automatic: o.automatic,
        deselectable: o.deselectable,
        loop: o.loop,
        disabled: o.disabled,
        readOnly: o.readOnly,
        required: o.required,
        controlled: o.value != null,
        onChange: (change) => _context.options.onValueChange?.call(change),
        onHighlight: (value, index) =>
            _context.options.onHighlight?.call(value, index),
      ),
    );
  }

  /// Rebuilds an owned controller's options from the mounted item parts.
  void syncItems() {
    if (!_context.mounted || !owned) return;
    final next = _options();
    if (next.map((o) => o.value).toSet().length != next.length ||
        next.any((o) => o.value.isEmpty)) {
      return;
    }
    final current = _controller.options;
    if (current.length == next.length &&
        [
          for (var i = 0; i < next.length; i++)
            current[i].value == next[i].value &&
                current[i].label == next[i].label &&
                current[i].disabled == next[i].disabled,
        ].every((same) => same)) {
      return;
    }
    final enabled = {
      for (final option in next)
        if (!option.disabled) option.value,
    };
    // A selection waiting for its options starts once they arrive, so a
    // reset returns to it.
    if (!_complete &&
        _desired.every(enabled.contains) &&
        _controller.value.every(_desired.contains)) {
      _create(keep: false, desired: _desired);
      return;
    }
    _controller.replaceOptions(next);
  }

  void _schedule() {
    if (_syncing) return;
    _syncing = true;
    scheduleMicrotask(() {
      _syncing = false;
      syncItems();
    });
  }

  SelectOption _optionOf(Map<String, Object?> props) {
    final value = props['value']?.toString() ?? '';
    return SelectOption(
      value,
      props['label'] as String? ?? value,
      disabled: props['disabled'] == true,
      group: props['group'] as String?,
      confirm: props['confirm'] as String?,
    );
  }

  PrimitivePartBinding _bindItem(Map<String, Object?> props) {
    final entry = _Registered(_optionOf(props));
    _registered.add(entry);
    _schedule();
    var bound = true;
    return (
      update: (props) {
        final next = _optionOf(props);
        if (next.value == entry.option.value &&
            next.label == entry.option.label &&
            next.disabled == entry.option.disabled &&
            next.confirm == entry.option.confirm &&
            next.group == entry.option.group) {
          return;
        }
        entry.option = next;
        _schedule();
      },
      dispose: () {
        if (!bound) return;
        bound = false;
        _registered.remove(entry);
        _schedule();
      },
    );
  }

  ListboxFormState _form() => (
    name: options.name,
    form: options.form,
    values: _restoring ?? _controller.value,
    required: _controller.required,
    disabled: disabled,
  );

  ListboxRootState _root() => (
    multiple: _controller.multiple,
    horizontal: options.horizontal,
    disabled: disabled,
    readOnly: _controller.readOnly,
    required: _controller.required,
    virtualFocus: options.virtualFocus,
    active: _controller.active,
    value: _controller.value,
    key: (key, {shift = false, modifier = false, rtl = false}) {
      if (!_context.mounted || disabled) return false;
      final handled = _controller.handleKey(
        key,
        shift: shift,
        modifier: modifier,
        horizontal: options.horizontal,
        rtl: rtl,
      );
      if (handled && !options.virtualFocus) {
        if (_controller.active case final active?) _focus?.call(active);
      }
      return handled;
    },
  );

  ListboxItemState _item(ListboxItemProps props) {
    final options = _controller.options;
    final index = options.indexWhere((o) => o.value == props.value);
    final itemDisabled =
        disabled || props.disabled || index >= 0 && options[index].disabled;
    return (
      value: props.value,
      selected: _controller.value.contains(props.value),
      active: _controller.active == props.value,
      disabled: itemDisabled,
      index: index,
      count: options.length,
      press: ({shift = false, modifier = false, touch = false}) {
        if (!_context.mounted || itemDisabled) return;
        _controller.press(
          props.value,
          shift: shift,
          modifier: modifier,
          touch: touch,
        );
      },
      focused: () {
        if (_context.mounted && !itemDisabled) {
          _controller.highlight(props.value);
        }
      },
    );
  }
}

final listboxPrimitive =
    PrimitiveDefinition<
      SdkListboxOptions,
      List<String>,
      ListboxApi,
      ListboxParts
    >(
      name: 'listbox',
      schema: primitiveSchemas['listbox']!,
      initial: (options) =>
          options.controller?.value ?? options.value ?? options.defaultValue,
      api: ListboxApi._,
      observedKey: 'value',
      restore: (api, value) => api.setValue(value),
      agentActions: (_, api) => api.disabled || api.controller.readOnly
          ? const {}
          : api.controller.observationActions(),
      agentItems: (_, api) =>
          api.controller.options.map((option) => option.agentItem),
      bindings: (api) => {
        'item': api._bindItem,
        'group-label': api._groupLabels.bind,
      },
      parts: (_, api) => (
        root: PrimitiveSlot<void, ListboxRootState>((_) => api._root()),
        item: PrimitiveSlot<ListboxItemProps, ListboxItemState>(api._item),
        itemIndicator: PrimitiveSlot<String, ({bool selected})>(
          (value) => (selected: api.controller.value.contains(value)),
        ),
        itemIcon: PrimitiveSlot<String, ({bool selected})>(
          (value) => (selected: api.controller.value.contains(value)),
        ),
        group: PrimitiveSlot<String, ({String id, String? labelledBy})>(
          (id) => (
            id: id,
            labelledBy: api._groupLabels.labelledBy(id, '$id-label'),
          ),
        ),
        groupLabel: PrimitiveSlot<String, ({String id})>(
          (group) => (id: '$group-label'),
        ),
        separator: PrimitiveSlot<void, ({bool horizontal})>(
          (_) => (horizontal: api.options.horizontal),
        ),
        formInput: PrimitiveSlot<void, ListboxFormState>((_) => api._form()),
        valueInput: PrimitiveSlot<void, ListboxFormState>((_) => api._form()),
      ),
    );
