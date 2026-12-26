part of 'toggle_group.dart';

enum ToggleGroupOrientation { horizontal, vertical }

class ToggleGroupOptions {
  const ToggleGroupOptions({
    required ToggleGroupController this.controller,
    this.disabled = false,
  }) : value = null,
       defaultValue = const [],
       multiple = false,
       deselectable = true,
       orientation = ToggleGroupOrientation.horizontal,
       loop = true,
       onValueChange = null;

  /// Creates an independent group for each mount. Supplying [value] gives
  /// ownership of the selection to the caller.
  const ToggleGroupOptions.declarative({
    this.value,
    this.defaultValue = const [],
    this.multiple = false,
    this.deselectable = true,
    this.disabled = false,
    this.loop = true,
    this.orientation = ToggleGroupOrientation.horizontal,
    this.onValueChange,
  }) : controller = null;

  final ToggleGroupController? controller;
  final List<String>? value;
  final List<String> defaultValue;
  final bool multiple, deselectable, disabled, loop;
  final ToggleGroupOrientation orientation;
  final void Function(ToggleGroupChange)? onValueChange;
}

/// A toggle's membership lasts until its owner removes it. Rebuilding the
/// toggle can update its label, disabled state, and change callback.
class ToggleGroupItemBinding {
  ToggleGroupItemBinding._(this._owner, this._item, this._focus, this._confirm);
  ToggleGroupApi? _owner;
  ToggleItem _item;
  final void Function()? _focus;
  final String? Function()? _confirm;
  void update(ToggleItem item) {
    final owner = _owner;
    if (owner == null) return;
    if (item.value != _item.value) {
      throw ArgumentError('A mounted toggle keeps its value.');
    }
    final changed =
        item.label != _item.label || item.disabled != _item.disabled;
    _item = item;
    if (changed) owner.controller._refreshMembers();
  }

  bool setPressed(
    bool next, {
    PressReason reason = PressReason.imperative,
    Object? event,
  }) {
    final owner = _owner;
    return owner != null &&
        !owner.disabled &&
        owner.controller._setItemPressed(
          _item.value,
          next,
          reason: reason == PressReason.press
              ? ToggleGroupReason.itemPress
              : ToggleGroupReason.imperative,
          hearItem: true,
          sourceItem: _item,
          event: event,
        );
  }

  void dispose() {
    final owner = _owner;
    if (owner == null) return;
    _owner = null;
    owner._members.remove(this);
    owner.controller._members.remove(this);
    owner.controller._refreshMembers();
  }
}

typedef ToggleGroupState = ({
  List<String> value,
  bool multiple,
  bool disabled,
  ToggleGroupOrientation orientation,
});
typedef ToggleGroupParts = ({PrimitiveSlot<void, ToggleGroupState> group});

class ToggleGroupApi {
  ToggleGroupApi._(this._context) {
    ToggleGroupOptions? previous;
    void Function()? detachForm;
    var request = 0;
    void sync() {
      if (request != controller.roving.focusRequest) {
        request = controller.roving.focusRequest;
        _members
            .where((member) => member._item.value == controller.active)
            .lastOrNull
            ?._focus
            ?.call();
      }
      if (!controller._sameValue(_context.state)) {
        _context.setState(controller.value);
      } else {
        _context.notifyListeners();
      }
    }

    void unbind() {
      controller.removeListener(sync);
      detachForm?.call();
      _releaseOrder?.call();
      controller._members.removeAll(_members);
      if (_members.isNotEmpty) controller._refreshMembers();
      if (previous?.controller == null) controller.dispose();
    }

    void bind(ToggleGroupOptions options) {
      final old = previous;
      if (old == null || !identical(old.controller, options.controller)) {
        if (old != null) unbind();
        _controller =
            options.controller ??
            ToggleGroupController._(
              const [],
              options,
              options.value ?? options.defaultValue,
              false,
              ownerValue: true,
            );
        request = controller.roving.focusRequest;
        controller._members.addAll(_members);
        if (_members.isNotEmpty) controller._refreshMembers();
        if (_itemOrder case final read?) {
          _releaseOrder = controller.bindItemOrder(read);
        }
        detachForm = controller.bindFormDisabled(() => _disabled);
        controller.addListener(sync);
      } else if (options.controller == null) {
        controller._settings = options;
        if (old.disabled != options.disabled) controller._refreshMembers();
        final next = options.value;
        if (next != null && controller._sameValue(next)) {
          controller._request.sync(controller._latest.clear);
        } else if (next != null) {
          controller._request.sync(() {
            controller._latest.clear();
            controller._value = List.unmodifiable(next);
            controller._preferSelected();
            controller.notifyListeners();
          });
        }
      }
      previous = options;
      sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      unbind();
      for (final member in _members) {
        member._owner = null;
      }
      _members.clear();
      renderedItems = null;
    });
  }

  final PrimitiveContext<ToggleGroupOptions, List<String>> _context;
  late ToggleGroupController _controller;
  ToggleGroupController get controller => _controller;
  final _members = <ToggleGroupItemBinding>{};

  Iterable<String> Function()? _itemOrder;
  void Function()? _releaseOrder;
  void bindItemOrder(Iterable<String> Function() read) {
    if (!_context.mounted) return;
    _releaseOrder?.call();
    _itemOrder = read;
    _releaseOrder = controller.bindItemOrder(read);
  }

  int _nextKey = 0;
  String createItemKey() {
    String key;
    do {
      key = 'ui-toggle-${++_nextKey}';
    } while (controller.items.any((item) => item.value == key));
    return key;
  }

  /// Children follow controller replacement and inherited state at the group.
  void Function() subscribe(void Function() listener) =>
      _context.listenTo(_context, listener);

  bool isTabStop(String key) {
    final active = controller.active;
    if (active != null) return active == key;
    // During SSR, a selected child may be rendered after this one.
    if (!disabled && value.isNotEmpty) {
      return controller.items
              .where((item) => !item.disabled && isPressed(item.value))
              .firstOrNull
              ?.value ==
          key;
    }
    return controller._preferred(controller.items.map((item) => item.value)) ==
        key;
  }

  bool move(
    String key,
    String direction, {
    bool rtl = false,
    bool modified = false,
  }) =>
      _context.mounted &&
      controller.roving.key(
        key,
        direction,
        rtl: rtl,
        modified: modified,
        renderedOrder: controller._itemOrder,
      );

  /// Renderer names and availability are sampled for each observation or action.
  /// A null label omits a hidden member from the list of choices.
  Iterable<({String key, String? label, bool disabled})> Function()?
  renderedItems;

  /// What every agent step on the group and its toggles needs approved.
  String? get agentConfirm => _context.observationConfirm;

  /// What the toggles for [key] need approved.
  Iterable<String> _confirmsOf(String key) => {
    for (final item in controller.items)
      if (item.value == key) ?item.confirm,
    for (final member in _members)
      if (member._item.value == key) ...[
        ?member._item.confirm,
        ?member._confirm?.call(),
      ],
  };

  /// What the toggles a [step] on the group presses or releases need approved,
  /// when [_choices] leaves them out, like a hidden one. A private group's
  /// items aren't asked about by name, so it counts all of them here.
  Iterable<String> _stepConfirms(AgentStep step) {
    final listed = {
      if (!secret)
        for (final item in _choices()) item.value,
    };
    return [
      for (final key in controller._agentChanges(step, secret: secret))
        if (!listed.contains(key)) ..._confirmsOf(key),
    ];
  }

  /// What a press of the toggle for [key] needs approved. In a single group it
  /// releases the pressed one too.
  Iterable<String> agentPressConfirms(String key, bool next) => [
    ..._confirmsOf(key),
    if (next && !controller.multiple)
      for (final held in controller.value) ..._confirmsOf(held),
  ];

  Iterable<AgentItem> _choices() sync* {
    String? confirm(String key) {
      final marks = _confirmsOf(key).toSet();
      return marks.isEmpty ? null : marks.join('; ');
    }

    final declared = {for (final item in controller.items) item.value: item};
    if (renderedItems case final read?) {
      for (final entry in read()) {
        final item = declared.remove(entry.key);
        if (item == null || entry.label == null) continue;
        yield AgentItem(
          entry.key,
          entry.label!.isEmpty ? item.label : entry.label!,
          disabled: disabled || item.disabled || entry.disabled,
          confirm: confirm(entry.key),
        );
      }
    }
    for (final item in declared.values) {
      // A renderer can supply an ordinary controller without composing Toggle children.
      if (renderedItems != null &&
          _members.any((member) => member._item.value == item.value)) {
        continue;
      }
      yield AgentItem(
        item.value,
        item.label,
        disabled: disabled || item.disabled,
        confirm: confirm(item.value),
      );
    }
  }

  Set<String> _blockedItems() {
    final entries = renderedItems?.call();
    if (entries == null) return {};
    final missing = _members.map((member) => member._item.value).toSet();
    final disabled = <String>{};
    for (final entry in entries) {
      missing.remove(entry.key);
      if (entry.disabled) disabled.add(entry.key);
    }
    return disabled..addAll(missing);
  }

  /// [confirm] reads what a person must approve before an agent presses it.
  ToggleGroupItemBinding registerItem(
    ToggleItem item, {
    void Function()? focus,
    String? Function()? confirm,
  }) {
    if (!_context.mounted) throw StateError('The toggle group is disposed.');
    if (item.value.isEmpty) throw ArgumentError.value(item.value, 'value');
    final binding = ToggleGroupItemBinding._(this, item, focus, confirm);
    _members.add(binding);
    controller._members.add(binding);
    controller._refreshMembers();
    return binding;
  }

  bool get secret => _context.observationSecret;

  /// Whether agents may not see or change the group, nor its toggles.
  bool get offLimits => _context.observationOffLimits;
  bool get disabled => _disabled || ToolbarController.disables(controller);

  // The app's own code can still press what only a toolbar around it locks.
  bool get _disabled =>
      _context.options.disabled || controller.disabled || _context.formDisabled;
  List<String> get value => _context.state;
  bool isPressed(String key) => value.contains(key);
  bool setValue(
    Iterable<String> next, {
    ToggleGroupReason reason = ToggleGroupReason.imperative,
    Object? event,
  }) =>
      _context.mounted &&
      controller.setValue(next, reason: reason, event: event);
  bool toggle(
    String key, {
    ToggleGroupReason reason = ToggleGroupReason.imperative,
    Object? event,
  }) =>
      _context.mounted &&
      !_disabled &&
      controller.toggle(key, reason: reason, event: event);
  void focus([String? key]) {
    if (_context.mounted) controller.focus(key);
  }
}

final toggleGroupPrimitive =
    PrimitiveDefinition<
      ToggleGroupOptions,
      List<String>,
      ToggleGroupApi,
      ToggleGroupParts
    >(
      name: 'toggle-group',
      schema: primitiveSchemas['toggleGroup']!,
      initial: (options) =>
          options.controller?.value ??
          List.unmodifiable(options.value ?? options.defaultValue),
      api: ToggleGroupApi._,
      observedKey: 'value',
      restore: (api, value) =>
          !api.disabled &&
          api.controller._setAgentValue(
            value,
            itemDisabled: api._blockedItems().contains,
          ),
      agentActions: (_, api) => api.disabled
          ? const {}
          : api.controller._agentActions(
              itemDisabled: api._blockedItems().contains,
              secret: api.secret,
            ),
      agentItems: (_, api) => api._choices(),
      agentStepConfirms: (api, step) => api._stepConfirms(step),
      agentReads: (api) => {'multiple': () => api.controller.multiple},
      secretOptions: (options) => options.controller?.secret == true,
      canReplaceSecretSelection: (api) =>
          api._blockedItems().isEmpty &&
          !api.controller.items.any((item) => item.disabled),
      parts: (context, api) => (
        group: PrimitiveSlot<void, ToggleGroupState>(
          (_) => (
            value: context.state,
            multiple: api.controller.multiple,
            disabled: api.disabled,
            orientation: api.controller.roving.vertical
                ? ToggleGroupOrientation.vertical
                : ToggleGroupOrientation.horizontal,
          ),
        ),
      ),
    );
