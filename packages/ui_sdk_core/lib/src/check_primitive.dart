import 'dart:async';

import 'agent_string_list.dart';
import 'check_control.dart';
import 'controller.dart';
import 'debug_log.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'toggle.dart';

part 'checkbox_group_primitive.dart';

/// Settings shared by [SdkCheckboxOptions] and [SdkSwitchOptions].
abstract class SdkCheckOptions<T> {
  const SdkCheckOptions._({
    required this.controller,
    required this.checked,
    required this.defaultChecked,
    required this.onCheckedChange,
    required this.disabled,
    required this.readOnly,
    required this.required,
    required this.name,
    required this.value,
    required this.form,
    this.group,
    this.parent = false,
  });

  final CheckController<T>? controller;

  /// A non-null value gives ownership of the checked state to the caller.
  final T? checked;
  final T defaultChecked;
  final void Function(ValueChange<T, CheckReason>)? onCheckedChange;
  final bool disabled, readOnly, required;

  /// The native form field's name, submitted value and form owner.
  final String? name, form;
  final String value;

  /// The checkbox group this checkbox belongs to. A grouped checkbox shows
  /// whether the group holds its [value], and a press adds or removes it.
  final CheckboxGroupApi? group;

  /// Whether this grouped checkbox checks or clears all of the group's
  /// values. It is mixed while only some are checked.
  final bool parent;
}

class SdkCheckboxOptions extends SdkCheckOptions<CheckState> {
  /// Renders [controller]'s state.
  const SdkCheckboxOptions({
    required CheckboxController controller,
    bool disabled = false,
    bool readOnly = false,
    bool required = false,
    String? name,
    String value = 'on',
    String? form,
  }) : super._(
         controller: controller,
         checked: null,
         defaultChecked: CheckState.unchecked,
         onCheckedChange: null,
         disabled: disabled,
         readOnly: readOnly,
         required: required,
         name: name,
         value: value,
         form: form,
       );

  /// Creates a checkbox for each mount.
  const SdkCheckboxOptions.declarative({
    CheckState? checked,
    CheckState defaultChecked = CheckState.unchecked,
    void Function(ValueChange<CheckState, CheckReason>)? onCheckedChange,
    bool disabled = false,
    bool readOnly = false,
    bool required = false,
    String? name,
    String value = 'on',
    String? form,
    CheckboxGroupApi? group,
    bool parent = false,
  }) : super._(
         controller: null,
         checked: checked,
         defaultChecked: defaultChecked,
         onCheckedChange: onCheckedChange,
         disabled: disabled,
         readOnly: readOnly,
         required: required,
         name: name,
         value: value,
         form: form,
         group: group,
         parent: parent,
       );
}

class SdkSwitchOptions extends SdkCheckOptions<bool> {
  /// Renders [controller]'s state.
  const SdkSwitchOptions({
    required SwitchController controller,
    bool disabled = false,
    bool readOnly = false,
    bool required = false,
    String? name,
    String value = 'on',
    String? form,
  }) : super._(
         controller: controller,
         checked: null,
         defaultChecked: false,
         onCheckedChange: null,
         disabled: disabled,
         readOnly: readOnly,
         required: required,
         name: name,
         value: value,
         form: form,
       );

  /// Creates a switch for each mount.
  const SdkSwitchOptions.declarative({
    bool? checked,
    bool defaultChecked = false,
    void Function(ValueChange<bool, CheckReason>)? onCheckedChange,
    bool disabled = false,
    bool readOnly = false,
    bool required = false,
    String? name,
    String value = 'on',
    String? form,
  }) : super._(
         controller: null,
         checked: checked,
         defaultChecked: defaultChecked,
         onCheckedChange: onCheckedChange,
         disabled: disabled,
         readOnly: readOnly,
         required: required,
         name: name,
         value: value,
         form: form,
       );
}

/// The agent-facing form of a checked value: true, false or 'indeterminate'.
Object _observed(Object? value) => switch (value) {
  CheckState.checked || true => true,
  CheckState.mixed => 'indeterminate',
  _ => false,
};

/// The checkbox or switch button.
typedef CheckRootState<T> = ({
  T checked,
  bool on,
  bool mixed,
  bool disabled,
  bool readOnly,
  bool required,
  bool Function([Object? event]) press,
});

/// The hidden native input that takes part in forms.
typedef CheckInputState = ({
  bool on,
  bool mixed,
  bool disabled,
  bool required,
  String? name,
  String value,
  String? form,
});
typedef CheckIndicatorState = ({bool present, bool on, bool mixed});
typedef SwitchThumbState = ({
  bool on,
  bool disabled,
  bool readOnly,
  bool required,
});

typedef CheckboxParts = ({
  PrimitiveSlot<void, CheckRootState<CheckState>> root,
  PrimitiveSlot<void, CheckInputState> input,
  PrimitiveSlot<bool, CheckIndicatorState> indicator,
});
typedef SwitchParts = ({
  PrimitiveSlot<void, CheckRootState<bool>> root,
  PrimitiveSlot<void, CheckInputState> input,
  PrimitiveSlot<void, SwitchThumbState> thumb,
});

class CheckApi<T> {
  CheckApi._(this._context, this._next) {
    SdkCheckOptions<T>? previous;
    void Function()? detach;
    var request = 0;
    void sync() {
      if (request != controller.focusRequest) {
        request = controller.focusRequest;
        _focus?.call();
      }
      if (!_context.setState(_observed(controller.value))) {
        _context.notifyListeners();
      }
    }

    void bind(SdkCheckOptions<T> options) {
      final old = previous;
      previous = options;
      final supplied = options.controller;
      final group = options.group;
      final replace =
          old == null ||
          !identical(old.controller, supplied) ||
          !identical(old.group, group) ||
          old.parent != options.parent ||
          supplied == null &&
              (old.checked == null) != (options.checked == null);
      _parent = options.parent;
      _groupValue = options.value;
      if (group != null) {
        if (replace) {
          detach?.call();
          // The group owns the state: presses become group changes.
          _group = group;
          _controller = CheckController<T>(
            initial: _grouped(group) as T,
            next: _next,
            controlled: true,
            latest: () => _grouped(group, latest: true) as T,
            onChange: (change) {
              if (!_forward(change.value as CheckState, change.reason)) {
                change.cancel();
                return;
              }
              // The checkbox hears after its group, with the state the
              // group's value now gives it.
              _context.options.onCheckedChange?.call(
                ValueChange(_grouped(group) as T, change.reason),
              );
            },
          );
          final stopController = _context.listenTo(controller, sync);
          final stopGroup = _context.listenTo(group._context, () {
            controller.sync(_grouped(group) as T);
            // The group's disabled and read-only state also show here.
            sync();
          });
          group._join(this);
          detach = () {
            stopController();
            stopGroup();
            group._leave(this);
            _group = null;
          };
        } else {
          // Rebuilding a group gives its checkboxes new options; only a
          // changed value or availability affects the group.
          if (old.value != options.value || old.disabled != options.disabled) {
            group._membersChanged();
          }
          controller.sync(_grouped(group) as T);
        }
        sync();
        return;
      }
      if (replace) {
        detach?.call();
        _controller =
            supplied ??
            CheckController<T>(
              initial: options.checked ?? options.defaultChecked,
              next: _next,
              controlled: options.checked != null,
              onChange: (change) =>
                  _context.options.onCheckedChange?.call(change),
            );
        if (supplied == null) _controller.setDefault(options.defaultChecked);
        request = controller.focusRequest;
        detach = _context.listenTo(controller, sync);
      } else if (supplied == null) {
        if (options.checked case final checked?) controller.sync(checked);
        controller.setDefault(options.defaultChecked);
      }
      sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      detach?.call();
      _focus = null;
      _pressed = null;
    });
  }

  CheckboxGroupApi? _group;
  bool _parent = false;
  String _groupValue = '';

  /// The group this checkbox belongs to, if any.
  CheckboxGroupApi? get group => _group;

  /// The value this checkbox checks in its group, empty when it has none.
  String get groupValue => _groupValue;

  /// Whether this checkbox checks or unchecks its whole group.
  bool get isGroupParent => _parent;

  /// What the marks on the other checkboxes ask for a [step] on this one.
  Iterable<String?> _stepConfirms(AgentStep step) {
    final group = _group;
    if (group == null || step.action != 'setChecked') return const [];
    return _parent
        ? group._confirmsOfAll(step.arguments.firstOrNull != false)
        : group._confirmsOf(_groupValue);
  }

  CheckState _grouped(CheckboxGroupApi group, {bool latest = false}) {
    final values = latest ? group.controller.latestValue : group.value;
    return _parent
        ? group._parentState(values)
        : values.contains(_groupValue)
        ? CheckState.checked
        : CheckState.unchecked;
  }

  bool _forward(CheckState next, CheckReason reason) {
    final group = _group;
    if (group == null) return false;
    return _parent
        ? group.setAll(next != CheckState.unchecked, reason: reason)
        : group.setChecked(
            _groupValue,
            next == CheckState.checked,
            reason: reason,
          );
  }

  bool get _ownDisabled =>
      _context.options.disabled || controller.disabled || _context.formDisabled;

  final PrimitiveContext<SdkCheckOptions<T>, Object> _context;
  final T Function(T) _next;
  late CheckController<T> _controller;
  CheckController<T> get controller => _controller;
  void Function()? _focus, _pressed;

  T get checked => controller.value;
  bool get on => _observed(checked) == true;
  bool get mixed => checked == CheckState.mixed;
  bool get disabled => _ownDisabled || (_group?.disabled ?? false);
  bool get readOnly =>
      _context.options.readOnly ||
      controller.readOnly ||
      (_group?.readOnly ?? false);
  bool get required => _context.options.required || controller.required;

  /// The renderer focuses the rendered root.
  void bindFocusHandler(void Function() focus) {
    if (_context.mounted) _focus = focus;
  }

  /// Runs after a press changes the value, so a renderer can notify its form.
  void bindPressHandler(void Function() pressed) {
    if (_context.mounted) _pressed = pressed;
  }

  /// Updates the inherited state of the rendered root when its fieldset changes.
  void setFormDisabled(bool disabled) => _context.setFormDisabled(disabled);

  void focus() {
    if (_context.mounted && !disabled) _focus?.call();
  }

  /// Sets the state, as a person would. A disabled or read-only control
  /// refuses, whatever the [reason]; only a form reset reaches it here.
  bool setChecked(T next, {CheckReason reason = CheckReason.imperative}) =>
      _context.mounted &&
      (reason == CheckReason.reset || !disabled && !readOnly) &&
      controller.setChecked(next, reason: reason);

  /// Takes the state the browser restored from the form state it saved,
  /// `true`, `false` or `indeterminate`, as on going back to the page. It
  /// lands on a disabled or read-only control too, as on a native one, with
  /// the reason [CheckReason.restore]. A grouped checkbox restores through
  /// its group. Returns whether the state changed.
  bool restoreFormState(String saved) {
    if (!_context.mounted || _parent) return false;
    final next = _parse(saved == 'indeterminate' ? saved : saved == 'true');
    if (next == null) return false;
    if (_group case final group?) {
      return group._restoreMember(_groupValue, next == CheckState.checked);
    }
    return controller.setChecked(next, reason: CheckReason.restore);
  }

  bool press([Object? event]) {
    if (!_context.mounted || disabled || readOnly) return false;
    final changed = controller.toggle();
    if (changed) _pressed?.call();
    return changed;
  }

  /// Restores the default value when the owning form resets.
  /// A grouped checkbox resets with its group.
  bool reset() => _context.mounted && _group == null && controller.reset();

  T? _parse(Object? input) {
    if (checked is CheckState) {
      final state = switch (input) {
        true => CheckState.checked,
        false => CheckState.unchecked,
        'indeterminate' => CheckState.mixed,
        _ => null,
      };
      return state as T?;
    }
    return input is T ? input : null;
  }

  Map<String, AgentMethod> _actions() => disabled || readOnly
      ? const {}
      : {
          'setChecked': (args) {
            if (args.length != 1) return false;
            final next = _parse(args.single);
            return next != null &&
                (checked == next ||
                    setChecked(next) &&
                        (checked == next ||
                            _parent && _group?._tookAll(next) == true));
          },
        };

  bool _restore(Object value) {
    final next = _parse(value);
    return _group == null &&
        next != null &&
        !disabled &&
        !readOnly &&
        controller.setChecked(next, reason: CheckReason.restore);
  }

  CheckRootState<T> _root() => (
    checked: checked,
    on: on,
    mixed: mixed,
    disabled: disabled,
    readOnly: readOnly,
    required: required,
    press: press,
  );

  CheckInputState _input() {
    final options = _context.options;
    return (
      on: on,
      mixed: mixed,
      disabled: disabled,
      required: required,
      name: options.name ?? (_parent ? null : _group?.name),
      value: options.value,
      form: options.form ?? _group?.form,
    );
  }
}

final checkboxPrimitive =
    PrimitiveDefinition<
      SdkCheckboxOptions,
      Object,
      CheckApi<CheckState>,
      CheckboxParts
    >(
      name: 'checkbox',
      agentConfirm: (api) => api._group?._context.observationConfirm,
      privateParent: (options) => options.group?.secret == true,
      offLimitsParent: (options) => options.group?.offLimits == true,
      agentStepConfirms: (api, step) => api._stepConfirms(step),
      schema: primitiveSchemas['checkbox']!,
      initial: (options) => _observed(switch (options.group) {
        final group? when options.parent => group.parentState,
        final group? => group.isChecked(options.value),
        null =>
          options.controller?.value ??
              options.checked ??
              options.defaultChecked,
      }),
      api: (context) => CheckApi<CheckState>._(context, toggleCheck),
      observedKey: 'checked',
      restore: (api, value) => api._restore(value),
      agentActions: (_, api) => api._actions(),
      // A checkbox submits "on" unless the page names a value, which says
      // nothing beside `checked`.
      agentState: (options, _) =>
          options.value == 'on' ? const {} : {'value': options.value},
      parts: (context, api) => (
        root: PrimitiveSlot<void, CheckRootState<CheckState>>(
          (_) => api._root(),
        ),
        input: PrimitiveSlot<void, CheckInputState>((_) => api._input()),
        indicator: PrimitiveSlot<bool, CheckIndicatorState>(
          (keepMounted) => (
            present: keepMounted || api.checked != CheckState.unchecked,
            on: api.on,
            mixed: api.mixed,
          ),
        ),
      ),
    );

final switchPrimitive =
    PrimitiveDefinition<SdkSwitchOptions, Object, CheckApi<bool>, SwitchParts>(
      name: 'switch',
      schema: primitiveSchemas['switchPrimitive']!,
      initial: (options) => _observed(
        options.controller?.value ?? options.checked ?? options.defaultChecked,
      ),
      api: (context) => CheckApi<bool>._(context, (value) => !value),
      observedKey: 'checked',
      restore: (api, value) => api._restore(value),
      agentActions: (_, api) => api._actions(),
      // A checkbox submits "on" unless the page names a value, which says
      // nothing beside `checked`.
      agentState: (options, _) =>
          options.value == 'on' ? const {} : {'value': options.value},
      parts: (context, api) => (
        root: PrimitiveSlot<void, CheckRootState<bool>>((_) => api._root()),
        input: PrimitiveSlot<void, CheckInputState>((_) => api._input()),
        thumb: PrimitiveSlot<void, SwitchThumbState>(
          (_) => (
            on: api.on,
            disabled: api.disabled,
            readOnly: api.readOnly,
            required: api.required,
          ),
        ),
      ),
    );
