part of 'check_primitive.dart';

class SdkCheckboxGroupOptions {
  /// Renders [controller]'s selection. Its `allValues` decide the parent
  /// checkbox state; without them the grouped checkboxes supply the values.
  const SdkCheckboxGroupOptions({
    required CheckboxGroupController this.controller,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.id,
    this.debug = false,
  }) : value = null,
       defaultValue = null,
       onValueChange = null,
       allValues = null;

  /// Creates a group for each mount. A non-null [value] gives ownership of
  /// the selection to the caller.
  const SdkCheckboxGroupOptions.declarative({
    this.value,
    this.defaultValue,
    this.onValueChange,
    this.allValues,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.id,
    this.debug = false,
  }) : controller = null;

  final CheckboxGroupController? controller;
  final List<String>? value;

  /// What a form reset returns to. Without one, a reset returns to the first
  /// value: [value] when controlled, so a reset asks for no change.
  final List<String>? defaultValue;
  final void Function(ValueChange<List<String>, CheckReason>)? onValueChange;

  /// The values a parent checkbox checks. Defaults to the grouped checkboxes.
  final List<String>? allValues;
  final bool disabled, readOnly, required;

  /// The grouped checkboxes' native input name and form owner.
  final String? name, form;

  /// Names the group in [debug] lines.
  final String? id;

  /// Prints each value change, like `checkbox-group#g value: a (imperative)`.
  final bool debug;
}

typedef CheckboxGroupState = ({
  List<String> value,
  CheckState parent,
  bool disabled,
  bool readOnly,
  bool required,
});

/// A hidden native checkbox that validates a required group. It is checked
/// while an enabled checkbox in the group submits a value.
typedef CheckboxGroupInputState = ({
  bool checked,
  bool disabled,
  bool required,
  String? form,
});

typedef CheckboxGroupParts = ({
  PrimitiveSlot<void, CheckboxGroupState> group,
  PrimitiveSlot<void, CheckboxGroupInputState> groupInput,
});

class CheckboxGroupApi {
  CheckboxGroupApi._(this._context) {
    SdkCheckboxGroupOptions? previous;
    void Function()? detach;
    void sync() {
      if (!_context.setState(controller.value)) _context.notifyListeners();
    }

    void bind(SdkCheckboxGroupOptions options) {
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
            CheckboxGroupController(
              const [],
              initial: options.value ?? options.defaultValue ?? const [],
              controlled: options.value != null,
              onChange: (change) =>
                  _context.options.onValueChange?.call(change),
            );
        _initial = supplied == null
            ? options.defaultValue ?? options.value ?? const []
            : null;
        detach = _context.listenTo(controller, sync);
      } else if (supplied == null) {
        if (options.value case final value?) controller.sync(value);
        _initial = options.defaultValue ?? _initial;
      }
      sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      detach?.call();
      _members.clear();
      _focus = null;
      _order = null;
      renderedDisabled = null;
    });
  }

  final PrimitiveContext<SdkCheckboxGroupOptions, List<String>> _context;
  late CheckboxGroupController _controller;
  CheckboxGroupController get controller => _controller;

  /// The declarative default, which the owned controller cannot change.
  List<String>? _initial;
  final _members = <CheckApi<Object?>>{};
  void Function()? _focus;
  int Function(CheckApi<Object?> a, CheckApi<Object?> b)? _order;

  List<String> get value => controller.value;

  /// Whether the group's selection, and that of its checkboxes, is private.
  bool get secret => _context.observationSecret;

  /// Whether agents may not see or change the group, nor its checkboxes.
  bool get offLimits => _context.observationOffLimits;
  bool get disabled =>
      _context.options.disabled || controller.disabled || _context.formDisabled;
  bool get readOnly => _context.options.readOnly || controller.readOnly;
  bool get required => _context.options.required || controller.required;
  String? get name => _context.options.name;
  String? get form => _context.options.form;

  /// The grouped child checkboxes' values, in the order they joined.
  List<String> get members => [
    for (final member in _members)
      if (!member._parent && member._groupValue.isNotEmpty) member._groupValue,
  ];

  /// The values a parent checkbox checks.
  List<String> get allValues {
    final explicit = _context.options.allValues ?? controller.allValues;
    return explicit.isNotEmpty ? explicit : members;
  }

  bool isChecked(String value) => controller.checked(value);

  /// The values a form receives, as native checkboxes submit them: those
  /// checked on a joined checkbox that is not disabled.
  List<String> get submitted => [
    for (final member in _members)
      if (!member._parent &&
          member._groupValue.isNotEmpty &&
          !member._ownDisabled &&
          isChecked(member._groupValue))
        member._groupValue,
  ];

  /// Whether a press may change [value]: the group and its checkbox are
  /// enabled and editable.
  bool isEnabled(String value) =>
      !disabled &&
      !readOnly &&
      !controller.items.any((i) => i.value == value && i.disabled) &&
      !_members.any(
        (m) => !m._parent && m._groupValue == value && m._ownDisabled,
      );
  bool _locked(String value) =>
      controller.items.any((i) => i.value == value && i.disabled) ||
      _members.any(
        (m) => !m._parent && m._groupValue == value && m._ownDisabled,
      );

  /// The values of the grouped checkboxes the page disables on its own, like
  /// in a disabled fieldset. Sampled for each action of an agent.
  Iterable<String> Function()? renderedDisabled;

  /// The checkboxes an agent can't change: those it may not see, by a mark
  /// the group doesn't have, and those the page disables.
  Set<String> _blockedItems() {
    final private = secret;
    return {
      ...?renderedDisabled?.call(),
      for (final member in _members)
        if (!member._parent &&
            member._groupValue.isNotEmpty &&
            (member._context.observationOffLimits ||
                !private && member._context.observationSecret))
          member._groupValue,
    };
  }

  /// Whether every checkbox an agent can change holds what it set them all to.
  bool _tookAll(Object? next) {
    final blocked = _blockedItems();
    return blocked.isNotEmpty &&
        allValues
            .where((v) => !blocked.contains(v))
            .every((v) => isChecked(v) == (next == CheckState.checked));
  }

  CheckState get parentState => _parentState(value);
  CheckState _parentState(List<String> values) {
    final all = allValues;
    final count = all.where(values.contains).length;
    return count == 0
        ? CheckState.unchecked
        : count == all.length
        ? CheckState.checked
        : CheckState.mixed;
  }

  /// The renderer focuses the first enabled checkbox, for example when the
  /// required group input is invalid. Without one, the first enabled grouped
  /// checkbox focuses itself.
  void bindFocusHandler(void Function() focus) {
    if (_context.mounted) _focus = focus;
  }

  /// The renderer orders the grouped checkboxes as they sit on the page, so
  /// [focus] goes to the first enabled one there, not the first to join.
  void bindMemberOrder(
    int Function(CheckApi<Object?> a, CheckApi<Object?> b) compare,
  ) {
    if (_context.mounted) _order = compare;
  }

  /// The grouped checkboxes as the renderer shows them, in page order, for
  /// agents: a null label leaves out one that is hidden. Sampled for each
  /// observation or action.
  Iterable<({String key, String? label, bool disabled})> Function()?
  renderedItems;

  /// The checkboxes an agent can check, like upstream's agent `items`: the
  /// rendered ones in page order, then any of [allValues] with no checkbox.
  Iterable<AgentItem> _choices() sync* {
    String? confirm(String value) {
      final marks = _confirmsOf(value).toSet();
      return marks.isEmpty ? null : marks.join('; ');
    }

    final seen = <String>{};
    if (renderedItems case final read?) {
      for (final entry in read()) {
        if (!seen.add(entry.key) || entry.label == null) continue;
        yield AgentItem(
          entry.key,
          entry.label!.isEmpty ? entry.key : entry.label!,
          disabled:
              disabled || readOnly || entry.disabled || _locked(entry.key),
          confirm: confirm(entry.key),
        );
      }
    }
    for (final value in allValues) {
      if (!seen.add(value)) continue;
      final label = controller.items
          .where((item) => item.value == value)
          .firstOrNull
          ?.label;
      yield AgentItem(
        value,
        label ?? value,
        disabled: disabled || readOnly || _locked(value),
        confirm: confirm(value),
      );
    }
  }

  /// What the checkboxes for [value] need approved.
  Iterable<String> _confirmsOf(String value) => [
    for (final member in _members)
      if (!member._parent && member._groupValue == value)
        ?member._context.observationConfirm,
  ];

  /// What the checkboxes a parent checkbox changes need approved.
  Iterable<String> _confirmsOfAll(bool checked) {
    final latest = controller.latestValue, all = allValues;
    return [
      for (final value in {...all, ...latest})
        if (!_locked(value) &&
            latest.contains(value) != (checked && all.contains(value)))
          ..._confirmsOf(value),
    ];
  }

  /// What the checkboxes a [step] on the group changes need approved, when
  /// [_choices] leaves them out, like a hidden one.
  Iterable<String> _stepConfirms(AgentStep step) {
    // Which ones a private group holds is never said, so a step counts all.
    if (secret) return {...allValues, ...members}.expand(_confirmsOf);
    final input = step.arguments.firstOrNull;
    final next = switch (step.action) {
      'setValue' => agentStringList(input),
      'setAll' when input is bool => [
        ...controller.latestValue.where(_locked),
        if (input) ...allValues.where((value) => !_locked(value)),
      ],
      _ => null,
    };
    if (next == null) return const [];
    final latest = controller.latestValue;
    final listed = {for (final item in _choices()) item.value};
    return [
      for (final value in {...latest, ...next})
        if (!listed.contains(value) &&
            latest.contains(value) != next.contains(value))
          ..._confirmsOf(value),
    ];
  }

  /// Updates the inherited state of the rendered group when its fieldset changes.
  void setFormDisabled(bool disabled) => _context.setFormDisabled(disabled);

  void focus() {
    if (!_context.mounted || disabled) return;
    if (_focus case final focus?) return focus();
    final ordered = _members.toList();
    if (_order case final compare?) ordered.sort(compare);
    for (final member in ordered) {
      if (!member._parent && !member._ownDisabled) return member.focus();
    }
  }

  /// Sets the checked values, in the order of [allValues].
  bool setValue(
    Iterable<String> next, {
    CheckReason reason = CheckReason.imperative,
  }) {
    if (!_context.mounted ||
        reason != CheckReason.reset && (disabled || readOnly)) {
      return false;
    }
    return _write(next, reason);
  }

  bool _write(Iterable<String> next, CheckReason reason) {
    final ids = next.toSet();
    final before = value;
    final changed = controller.setValue({
      ...allValues.where(ids.contains),
      ...ids,
    }, reason: reason);
    final options = _context.options;
    // A controlled group logs the value once its owner passes it back.
    if (changed && options.debug && !identical(before, value)) {
      debugLog('checkbox-group', options.id, 'value', value, reason.name);
    }
    return changed;
  }

  /// Takes the values the browser restored from the form state it saved, one
  /// per line, as on going back to the page. It lands on a disabled or
  /// read-only group too, as on a native one, with the reason
  /// [CheckReason.restore]. Returns whether the value changed.
  bool restoreFormState(String saved) =>
      _context.mounted &&
      _write(saved.isEmpty ? const [] : saved.split('\n'), CheckReason.restore);

  bool _restoreMember(String value, bool checked) =>
      _context.mounted &&
      value.isNotEmpty &&
      controller.latestValue.contains(value) != checked &&
      _write(
        checked
            ? [...controller.latestValue, value]
            : controller.latestValue.where((v) => v != value),
        CheckReason.restore,
      );

  /// Checks or clears one value, as a grouped checkbox does.
  bool setChecked(
    String value,
    bool checked, {
    CheckReason reason = CheckReason.imperative,
  }) {
    final latest = controller.latestValue;
    if (!isEnabled(value) || latest.contains(value) == checked) return false;
    return setValue(
      checked ? [...latest, value] : latest.where((v) => v != value),
      reason: reason,
    );
  }

  /// Checks or clears every value a parent checkbox controls. Disabled
  /// checkboxes keep their state, and values outside [allValues] drop out
  /// either way. For an agent, checkboxes it can't see or change on the page
  /// keep theirs too.
  bool setAll(bool checked, {CheckReason reason = CheckReason.imperative}) {
    final blocked = currentChangeSource == ChangeSource.agent
        ? _blockedItems()
        : const <String>{};
    bool keeps(String v) => blocked.contains(v) || _locked(v);
    final kept = controller.latestValue.where(keeps);
    return setValue(
      checked ? [...kept, ...allValues.where((v) => !keeps(v))] : kept,
      reason: reason,
    );
  }

  /// Restores the default selection when the owning form resets.
  bool reset() {
    if (!_context.mounted) return false;
    if (_initial case final initial?) {
      return controller.setValue(initial, reason: CheckReason.reset);
    }
    return controller.reset();
  }

  var _pending = false;
  void _membersChanged() {
    if (_pending || !_context.mounted) return;
    _pending = true;
    scheduleMicrotask(() {
      _pending = false;
      if (_context.mounted) _context.notifyListeners();
    });
  }

  void _join(CheckApi<Object?> member) {
    if (!_context.mounted) return;
    // Checkboxes check by value, so two with the same one, like two without
    // one, check and uncheck together.
    assert(() {
      final value = member._groupValue;
      if (!member._parent &&
          _members.any(
            (m) =>
                !identical(m, member) && !m._parent && m._groupValue == value,
          )) {
        // ignore: avoid_print
        print(
          'checkbox-group: two checkboxes in a group share the value '
          '"$value". Give each its own `value`.',
        );
      }
      return true;
    }());
    _members.add(member);
    _membersChanged();
  }

  void _leave(CheckApi<Object?> member) {
    if (_members.remove(member)) _membersChanged();
  }

  List<String>? _parse(Object? input) {
    final keys = agentStringList(input);
    if (keys == null || keys.toSet().length != keys.length) return null;
    final known = {...allValues, ...members};
    if (keys.any(
      (key) => !known.contains(key) && (secret || !isChecked(key)),
    )) {
      return null;
    }
    // Disabled checkboxes and those hidden from agents keep their state. The
    // app and a person can still undo a change to one that is only hidden.
    final blocked = currentChangeSource == ChangeSource.agent
        ? _blockedItems()
        : {...?renderedDisabled?.call()};
    for (final key in {...keys, ...value}) {
      if ((_locked(key) || blocked.contains(key)) &&
          keys.contains(key) != isChecked(key)) {
        return null;
      }
    }
    return keys;
  }

  Map<String, AgentMethod> _actions() => disabled || readOnly
      ? const {}
      : {
          'setValue': (args) {
            if (args.length != 1) return false;
            final keys = _parse(args.single);
            if (keys == null) return false;
            setValue(keys);
            // Whether a private group took it says what it held before.
            return secret ||
                value.toSet().containsAll(keys) &&
                    keys.toSet().containsAll(value);
          },
          'setAll': (args) {
            if (args.length != 1 || args.single is! bool) return false;
            final checked = args.single as bool;
            setAll(checked);
            final blocked = _blockedItems();
            return allValues
                .where((v) => !_locked(v) && !blocked.contains(v))
                .every((v) => isChecked(v) == checked);
          },
        };

  bool _restore(Object value) {
    final keys = _parse(value);
    return keys != null &&
        !disabled &&
        !readOnly &&
        controller.setValue(keys, reason: CheckReason.restore);
  }
}

final checkboxGroupPrimitive =
    PrimitiveDefinition<
      SdkCheckboxGroupOptions,
      List<String>,
      CheckboxGroupApi,
      CheckboxGroupParts
    >(
      name: 'checkbox-group',
      schema: primitiveSchemas['checkboxGroup']!,
      initial: (options) =>
          options.controller?.value ??
          List.unmodifiable(options.value ?? options.defaultValue ?? const []),
      api: CheckboxGroupApi._,
      observedKey: 'value',
      restore: (api, value) => api._restore(value),
      agentActions: (_, api) => api._actions(),
      agentItems: (_, api) => api._choices(),
      agentStepConfirms: (api, step) => api._stepConfirms(step),
      secretOptions: (options) => options.controller?.secret == true,
      canReplaceSecretSelection: (api) =>
          api._blockedItems().isEmpty &&
          !{...api.allValues, ...api.members}.any(api._locked),
      parts: (context, api) => (
        group: PrimitiveSlot<void, CheckboxGroupState>(
          (_) => (
            value: api.value,
            parent: api.parentState,
            disabled: api.disabled,
            readOnly: api.readOnly,
            required: api.required,
          ),
        ),
        groupInput: PrimitiveSlot<void, CheckboxGroupInputState>(
          (_) => (
            checked: api.submitted.isNotEmpty,
            disabled: api.disabled,
            required: api.required,
            form: api.form,
          ),
        ),
      ),
    );
