import 'dart:async';

import 'controller.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'radio.dart';
import 'toolbar.dart';

class SdkRadioGroupOptions {
  /// Renders [controller]'s selection, availability and looping. Its items
  /// must include the value of every rendered radio.
  const SdkRadioGroupOptions({
    required RadioController<String> this.controller,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
  }) : value = null,
       defaultValue = null,
       onValueChange = null,
       loop = true;

  /// Creates a group for each mount. A non-null [value] gives ownership of
  /// the selection to the caller.
  const SdkRadioGroupOptions.declarative({
    this.value,
    this.defaultValue,
    this.onValueChange,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.loop = true,
  }) : controller = null;

  final RadioController<String>? controller;
  final String? value, defaultValue;
  final void Function(ValueChange<String?, RadioReason>)? onValueChange;
  final bool disabled, readOnly, required, loop;

  /// The native radio inputs' name and form owner.
  final String? name, form;
}

/// A radio's indicator. It is present while the radio is checked, or always
/// when [keepMounted] is set.
class RadioIndicatorProps {
  const RadioIndicatorProps(this.value, {this.keepMounted = false});
  final String value;
  final bool keepMounted;
}

typedef RadioGroupState = ({
  String? value,
  bool disabled,
  bool readOnly,
  bool required,
});

/// One radio. Call [press] for a click or Space, and [navigate] for arrow,
/// Home and End keys. Navigation selects the radio it moves to.
typedef RadioState = ({
  bool checked,
  bool disabled,
  bool tabStop,
  bool readOnly,
  bool required,
  bool Function([Object? event]) press,
  bool Function(String key, {bool rtl}) navigate,
  void Function() didFocus,
});
typedef RadioInputState = ({
  bool checked,
  bool disabled,
  bool required,
  String value,
  String? name,
  String? form,
});
typedef RadioIndicatorState = ({bool present, bool checked});
typedef RadioGroupParts = ({
  PrimitiveSlot<void, RadioGroupState> group,
  PrimitiveSlot<String, RadioState> root,
  PrimitiveSlot<String, RadioInputState> input,
  PrimitiveSlot<RadioIndicatorProps, RadioIndicatorState> indicator,
});

class RadioGroupApi {
  RadioGroupApi._(this._context, {this.itemSlot = 'root'}) {
    SdkRadioGroupOptions? previous;
    void Function()? detach;
    var request = 0;
    void sync() {
      if (request != controller.focusRequest) {
        request = controller.focusRequest;
        if (tabStop case final stop?) _focus?.call(stop);
      }
      if (!_context.setState(controller.value)) _context.notifyListeners();
    }

    void bind(SdkRadioGroupOptions options) {
      final old = previous;
      previous = options;
      final supplied = options.controller;
      final replace =
          old == null ||
          !identical(old.controller, supplied) ||
          supplied == null && (old.value == null) != (options.value == null);
      if (replace) {
        detach?.call();
        _controller =
            supplied ??
            RadioController<String>(
              const [],
              initial: options.value ?? options.defaultValue,
              defaultValue: options.defaultValue,
              controlled: options.value != null,
              // Rendered radios supply the choices.
              acceptsUnlistedValue: (value) => value.isNotEmpty,
              onChange: (change) =>
                  _context.options.onValueChange?.call(change),
            );
        request = controller.focusRequest;
        detach = _context.listenTo(controller, sync);
      } else if (supplied == null) {
        if (options.value case final value?) controller.syncValue(value);
        controller.setDefault(options.defaultValue);
      }
      sync();
    }

    bind(_context.options);
    _syncToolbar();
    _context.addListener(_syncToolbar);
    _context.onOptions(bind);
    _context.onDispose(() {
      _context.removeListener(_syncToolbar);
      detach?.call();
      _items.clear();
      _order = null;
      _focus = null;
      _pressed = null;
      _label = null;
      _leaveToolbar();
    });
  }

  final PrimitiveContext<SdkRadioGroupOptions, String?> _context;

  /// The slot of each radio: `root` in a radio group, `item` in a segmented
  /// control. The group root is `group` or `root` respectively.
  final String itemSlot;
  String get groupSlot => itemSlot == 'root' ? 'group' : 'root';
  late RadioController<String> _controller;
  RadioController<String> get controller => _controller;
  final _items = <String, bool>{};

  /// What a person must approve before an agent selects a radio, from its
  /// `confirm` property.
  final _confirms = <String, String>{};
  Iterable<String> Function()? _order;
  void Function(String value)? _focus;
  void Function(String value)? _pressed;
  String? Function(String value)? _label;
  final _toolbarIds = <String, String>{};
  ToolbarApi? _toolbar;
  void Function()? _detachToolbar;
  static var _toolbarSerial = 0;

  String? toolbarItemId(String value) => _toolbarIds[value];
  ToolbarApi? get toolbar => _toolbar;

  void _leaveToolbar() {
    _detachToolbar?.call();
    _detachToolbar = null;
    for (final id in _toolbarIds.values) {
      _toolbar?.leave(id);
    }
    _toolbarIds.clear();
    _toolbar = null;
  }

  void _syncToolbar() {
    final options = _context.options;
    final next = options is SdkSegmentedControlOptions ? options.toolbar : null;
    if (!identical(next, _toolbar)) {
      _leaveToolbar();
      _toolbar = next;
      _detachToolbar = next?.watchJoinedItems(_context.notifyListeners);
    }
    if (next == null) return;
    for (final value in _toolbarIds.keys.toList()) {
      if (!_items.containsKey(value)) next.leave(_toolbarIds.remove(value)!);
    }
    for (final value in _items.keys) {
      final id = _toolbarIds.putIfAbsent(
        value,
        () => 'segmented-control-${_toolbarSerial++}',
      );
      next.join(
        id,
        focus: () => _focus?.call(value),
        disabled: !isEnabled(value),
        focusableWhenDisabled: false,
      );
    }
  }

  ToolbarItemState? _toolbarItem(String value) {
    final id = _toolbarIds[value];
    return id == null ? null : _toolbar?.joinedItem(id);
  }

  String? get value => controller.value;
  bool get disabled =>
      _context.options.disabled ||
      controller.disabled ||
      _context.formDisabled ||
      _toolbar?.disabled == true;
  bool get readOnly => _context.options.readOnly || controller.readOnly;
  bool get required => _context.options.required;
  bool get _loop => _context.options.controller == null
      ? _context.options.loop
      : controller.loop;

  /// The renderer supplies the mounted radios' values in rendered order.
  void bindItemOrder(Iterable<String> Function() read) {
    if (_context.mounted) _order = read;
  }

  /// The renderer focuses the radio with this value.
  void bindFocusHandler(void Function(String value) focus) {
    if (_context.mounted) _focus = focus;
  }

  /// Runs after a press or arrow key selects a radio, so a renderer can
  /// notify its form.
  void bindPressHandler(void Function(String value) pressed) {
    if (_context.mounted) _pressed = pressed;
  }

  bool Function(String value)? _hiddenItem;
  String? Function(String value)? _itemMark;

  /// Leaves out the radios agents may not see, by the renderer's marks. [confirm]
  /// reads what a person must approve before a step takes one out.
  void bindItemPrivacy(
    bool Function(String value) isPrivate, {
    String? Function(String value)? confirm,
  }) {
    if (!_context.mounted) return;
    _hiddenItem = isPrivate;
    _itemMark = confirm;
  }

  bool _isPrivate(String value) => _hiddenItem?.call(value) == true;

  /// Whether an agent undoes a change to a radio it may not see. The app and a
  /// person can.
  bool _hiddenFromCaller(String value) =>
      currentChangeSource == ChangeSource.agent && _isPrivate(value);

  /// What the selected item needs approved as a [step] replaces it, when
  /// [_choices] leaves it out.
  Iterable<String?> _stepConfirms(AgentStep step) sync* {
    final held = value;
    if (step.action != 'setValue' ||
        held == null ||
        step.arguments.firstOrNull == held ||
        !_isPrivate(held)) {
      return;
    }
    yield _itemMark?.call(held) ?? _confirms[held];
  }

  /// Supplies each radio's visible name for agents.
  void bindItemLabels(String? Function(String value) label) {
    if (_context.mounted) _label = label;
  }

  /// Updates the inherited state of the rendered group when its fieldset changes.
  void setFormDisabled(bool disabled) => _context.setFormDisabled(disabled);

  // The rendered order is read outside builds and kept for them.
  List<String> _rendered = const [];
  void _readOrder() {
    if (_order case final read?) _rendered = List.unmodifiable(read());
  }

  /// The mounted radios in rendered order, as of the last change or key press.
  List<String> get items {
    final ordered = <String>[
      for (final value in _rendered)
        if (_items.containsKey(value)) value,
    ];
    final seen = ordered.toSet();
    return [...ordered, ..._items.keys.where(seen.add)];
  }

  bool isEnabled(String value) =>
      !disabled &&
      _items[value] == false &&
      !controller.disabledItems.contains(value);

  /// The selected radio, or the first enabled radio when none is selected.
  String? get tabStop {
    final selected = value;
    if (selected != null && isEnabled(selected)) return selected;
    return items.where(isEnabled).firstOrNull;
  }

  /// Moves focus to the tab stop.
  void focus() {
    if (!_context.mounted) return;
    _readOrder();
    if (tabStop case final stop?) _focus?.call(stop);
  }

  /// Selects [next]. A disabled radio, by its group or its rendered part,
  /// cannot be selected, and a read-only group keeps its value.
  /// The [reason] reaches onValueChange; a disabled or read-only group
  /// refuses whatever it is.
  bool setValue(String? next, {RadioReason reason = RadioReason.imperative}) =>
      _context.mounted &&
      !disabled &&
      !readOnly &&
      (next == null || _items[next] != true) &&
      controller.setValue(next, reason: reason);

  /// Restores the default selection when the owning form resets.
  bool reset() => _context.mounted && controller.reset();

  /// Takes the value the browser restored from the form state it saved, as
  /// on going back to the page; an empty one selects nothing. It lands on a
  /// disabled or read-only group too, as on a native one, with the reason
  /// [RadioReason.restore]. Returns whether the value changed.
  bool restoreFormState(String saved) =>
      _context.mounted && controller.restore(saved.isEmpty ? null : saved);

  bool _select(String target, RadioReason reason) {
    if (readOnly ||
        !isEnabled(target) ||
        _toolbarItem(target)?.disabled == true) {
      return false;
    }
    final changed = controller.setValue(target, reason: reason);
    if (changed) _pressed?.call(target);
    return changed;
  }

  bool _press(String item) =>
      _context.mounted && _select(item, RadioReason.itemPress);

  bool _navigate(String from, String key, {bool rtl = false}) {
    if (!_context.mounted) return false;
    if (_toolbarItem(from) case final item?) {
      return item.navigate(key, rtl: rtl);
    }
    final delta = switch (key) {
      'Home' || 'ArrowUp' => -1,
      'End' || 'ArrowDown' => 1,
      'ArrowLeft' => rtl ? 1 : -1,
      'ArrowRight' => rtl ? -1 : 1,
      _ => 0,
    };
    if (delta == 0) return false;
    _readOrder();
    final choices = items.where(isEnabled).toList();
    if (choices.isEmpty) return true;
    final index = choices.indexOf(from);
    final int position;
    if (key == 'Home' || key == 'End') {
      position = delta < 0 ? 0 : choices.length - 1;
    } else if (index < 0) {
      position = delta < 0 ? choices.length - 1 : 0;
    } else {
      final raw = index + delta;
      position = _loop
          ? raw % choices.length
          : raw.clamp(0, choices.length - 1);
    }
    final target = choices[position];
    // A read-only group moves focus without changing its selection.
    _select(target, RadioReason.listNavigation);
    _focus?.call(target);
    return true;
  }

  bool _pending = false;
  void _itemsChanged() {
    if (_pending) return;
    _pending = true;
    // Radios register while the renderer builds the group.
    scheduleMicrotask(() {
      _pending = false;
      if (!_context.mounted) return;
      _readOrder();
      _context.notifyListeners();
    });
  }

  PrimitivePartBinding _bindRoot(Map<String, Object?> props) {
    if (!_context.mounted) throw StateError('The radio group is disposed.');
    String read(Map<String, Object?> values) {
      final value = values['value'];
      if (value is! String || value.isEmpty) {
        throw ArgumentError('A radio needs a nonempty value.');
      }
      return value;
    }

    var key = read(props);
    if (_items.containsKey(key)) {
      throw ArgumentError('Radio values must be unique: $key.');
    }
    _items[key] = props['disabled'] == true;
    if (props['confirm'] case final String confirm) _confirms[key] = confirm;
    _itemsChanged();
    return (
      update: (next) {
        if (!_context.mounted || !_items.containsKey(key)) return;
        final value = read(next), off = next['disabled'] == true;
        final confirm = next['confirm'];
        _confirms.remove(key);
        if (confirm is String) _confirms[value] = confirm;
        if (value == key && _items[key] == off) return;
        if (value != key && _items.containsKey(value)) {
          throw ArgumentError('Radio values must be unique: $value.');
        }
        _items.remove(key);
        key = value;
        _items[key] = off;
        _itemsChanged();
      },
      dispose: () {
        _confirms.remove(key);
        if (!_context.mounted || _items.remove(key) == null) return;
        _itemsChanged();
      },
    );
  }

  RadioState _root(String item) {
    final joined = _toolbarItem(item);
    return (
      checked: value == item,
      disabled: !isEnabled(item) || joined?.disabled == true,
      tabStop: _toolbar == null
          ? !_context.formDisabled && tabStop == item
          : joined?.tabStop == true,
      readOnly: readOnly,
      required: required,
      press: ([_]) => _press(item),
      navigate: (key, {rtl = false}) => _navigate(item, key, rtl: rtl),
      didFocus: () => _toolbarItem(item)?.didFocus(),
    );
  }

  static var _unnamed = 0;
  String? _requiredName;

  RadioInputState _input(String item) {
    final options = _context.options;
    return (
      checked: value == item,
      disabled: !isEnabled(item),
      required: required,
      value: item,
      // Required radios without a name still validate as one group.
      name:
          options.name ??
          (required ? _requiredName ??= 'sdk-radio-${_unnamed++}' : null),
      form: options.form,
    );
  }

  Iterable<AgentItem> _choices() => [
    for (final item in items)
      if (!_isPrivate(item))
        AgentItem(
          item,
          _label?.call(item) ?? item,
          disabled: !isEnabled(item),
          confirm: _confirms[item],
        ),
  ];

  Map<String, AgentMethod> _actions() => disabled || readOnly
      ? const {}
      : {
          'setValue': (args) {
            if (args.length != 1) return false;
            final target = args.single;
            if (target == null) return false;
            if (target is! String) return false;
            final item = AgentItem.resolve(_choices(), target);
            if (item == null || item.disabled) return false;
            return value == item.value ||
                controller.setValue(item.value) && value == item.value;
          },
        };
}

final radioGroupPrimitive =
    PrimitiveDefinition<
      SdkRadioGroupOptions,
      String?,
      RadioGroupApi,
      RadioGroupParts
    >(
      name: 'radio-group',
      schema: primitiveSchemas['radioGroup']!,
      initial: (options) =>
          options.controller?.value ?? options.value ?? options.defaultValue,
      api: RadioGroupApi._,
      bindings: (api) => {'root': api._bindRoot},
      observedKey: 'value',
      restore: (api, value) =>
          !api.disabled &&
          !api.readOnly &&
          (value == null ||
              !api._hiddenFromCaller(value) && api.isEnabled(value)) &&
          api.controller.restore(value),
      agentActions: (_, api) => api._actions(),
      agentItems: (_, api) => api._choices(),
      agentStepConfirms: (api, step) => api._stepConfirms(step),
      parts: (context, api) => (
        group: PrimitiveSlot<void, RadioGroupState>(
          (_) => (
            value: api.value,
            disabled: api.disabled,
            readOnly: api.readOnly,
            required: api.required,
          ),
        ),
        root: PrimitiveSlot<String, RadioState>(api._root),
        input: PrimitiveSlot<String, RadioInputState>(api._input),
        indicator: PrimitiveSlot<RadioIndicatorProps, RadioIndicatorState>(
          (props) => (
            present: props.keepMounted || api.value == props.value,
            checked: api.value == props.value,
          ),
        ),
      ),
    );

class SdkSegmentedControlOptions extends SdkRadioGroupOptions {
  /// Renders [controller]'s selection, availability and looping. Its items
  /// must include the value of every rendered segment.
  const SdkSegmentedControlOptions({
    required super.controller,
    super.disabled,
    super.readOnly,
    super.required,
    super.name,
    super.form,
    this.orientation = SegmentedControlOrientation.horizontal,
    this.toolbar,
  });

  /// Creates a segmented control for each mount. A non-null [value] gives
  /// ownership of the selection to the caller.
  const SdkSegmentedControlOptions.declarative({
    super.value,
    super.defaultValue,
    super.onValueChange,
    super.disabled,
    super.readOnly,
    super.required,
    super.name,
    super.form,
    super.loop,
    this.orientation = SegmentedControlOrientation.horizontal,
    this.toolbar,
  }) : super.declarative();

  /// The layout direction, for `aria-orientation` and the indicator. Arrow
  /// keys on both axes move the selection.
  final SegmentedControlOrientation orientation;
  final ToolbarApi? toolbar;
}

/// A segmented control's layout direction.
enum SegmentedControlOrientation { horizontal, vertical }

typedef SegmentedControlState = ({
  String? value,
  bool disabled,
  bool readOnly,
  bool required,
  SegmentedControlOrientation orientation,
});
typedef SegmentedIndicatorState = ({
  String? value,
  SegmentedControlOrientation orientation,
  bool followHover,
});
typedef SegmentedControlParts = ({
  PrimitiveSlot<void, SegmentedControlState> root,
  PrimitiveSlot<String, RadioState> item,
  PrimitiveSlot<String, RadioInputState> input,
  PrimitiveSlot<bool, SegmentedIndicatorState> indicator,
});

SegmentedControlOrientation _orientation(RadioGroupApi api) =>
    switch (api._context.options) {
      SdkSegmentedControlOptions(:final orientation) => orientation,
      _ => SegmentedControlOrientation.horizontal,
    };

final segmentedControlPrimitive =
    PrimitiveDefinition<
      SdkSegmentedControlOptions,
      String?,
      RadioGroupApi,
      SegmentedControlParts
    >(
      name: 'segmented-control',
      schema: primitiveSchemas['segmentedControl']!,
      initial: (options) =>
          options.controller?.value ?? options.value ?? options.defaultValue,
      api: (context) => RadioGroupApi._(context, itemSlot: 'item'),
      bindings: (api) => {'item': api._bindRoot},
      observedKey: 'value',
      restore: (api, value) =>
          !api.disabled &&
          !api.readOnly &&
          (value == null ||
              !api._hiddenFromCaller(value) && api.isEnabled(value)) &&
          api.controller.restore(value),
      agentActions: (_, api) => api._actions(),
      agentItems: (_, api) => api._choices(),
      agentStepConfirms: (api, step) => api._stepConfirms(step),
      parts: (context, api) => (
        root: PrimitiveSlot<void, SegmentedControlState>(
          (_) => (
            value: api.value,
            disabled: api.disabled,
            readOnly: api.readOnly,
            required: api.required,
            orientation: _orientation(api),
          ),
        ),
        item: PrimitiveSlot<String, RadioState>(api._root),
        input: PrimitiveSlot<String, RadioInputState>(api._input),
        indicator: PrimitiveSlot<bool, SegmentedIndicatorState>(
          (followHover) => (
            value: api.value,
            orientation: _orientation(api),
            followHover: followHover,
          ),
        ),
      ),
    );
