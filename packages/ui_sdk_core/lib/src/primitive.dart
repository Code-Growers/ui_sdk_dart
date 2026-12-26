import 'change_request.dart';
import 'controller.dart';
import 'devtools.dart';
import 'primitive_schema.dart';
import 'observation.dart';
import 'observed_value.dart';

typedef PrimitivePartProps = ({
  Map<String, Object?> own,
  Map<String, Object?> inherited,
});

typedef PrimitivePartResolver =
    PrimitivePartProps Function(
      String slot,
      Map<String, String> attributes,
      Map<String, Object?> properties,
      Map<String, Object?> ancestors,
    );

/// An item icon part's input: the item it belongs to, and whether the icon
/// flips in right-to-left text.
typedef ItemIconProps = ({String item, bool mirror});

/// An item icon is decoration: [hidden] from assistive technology, named by
/// its [slot], and [mirror]ed in right-to-left text when asked to.
typedef ItemIconState = ({String slot, bool hidden, bool mirror, bool active});

ItemIconState itemIconState(
  String slot,
  ItemIconProps props, {
  bool active = false,
}) => (slot: slot, hidden: true, mirror: props.mirror, active: active);

/// The resources a primitive attaches to one mounted part.
typedef PrimitivePartBinding = ({
  void Function(Map<String, Object?> props) update,
  void Function() dispose,
});
typedef PrimitivePartBinder =
    PrimitivePartBinding Function(Map<String, Object?> props);

/// Resolves each render of a mounted part and releases its binding on removal.
class MountedPrimitivePart {
  MountedPrimitivePart._(
    this.slot,
    this._resolve,
    this._bind,
    this._idField,
    this._newId,
    this._forget,
  );
  final String slot;
  final PrimitivePartResolver _resolve;
  final PrimitivePartBinder? _bind;
  final String? _idField;
  final String Function() _newId;
  final void Function(MountedPrimitivePart) _forget;
  String? _generatedId;
  Object? _key;
  PrimitivePartBinding? _binding;
  bool _disposed = false;

  PrimitivePartProps update(
    Map<String, String> attributes,
    Map<String, Object?> properties,
    Map<String, Object?> ancestors,
  ) {
    if (_disposed) throw StateError('The primitive part is disposed.');
    var resolved = _resolve(slot, attributes, properties, ancestors);
    if (_idField case final field? when resolved.own[field] == null) {
      resolved = _resolve(slot, attributes, {
        ...properties,
        field: _generatedId ??= _newId(),
      }, ancestors);
    }
    final key = _idField == null ? resolved.own['id'] : resolved.own[_idField];
    if (_bind case final bind?) {
      if (_binding == null || key != _key) {
        _binding?.dispose();
        _binding = null;
        _binding = bind(resolved.own);
        _key = key;
      } else {
        _binding!.update(resolved.own);
      }
    }
    return resolved;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _forget(this);
    _binding?.dispose();
    _binding = null;
  }
}

/// Matches string and numeric form keys, and uses a domain item's value or id.
String _defaultItemKey(Object? value) {
  if (value == null) return '';
  Object? member;
  if (value is Map) {
    member = value['value'] ?? value['id'];
  } else if (value is! String && value is! num && value is! bool) {
    // Dart domain objects can expose the same getters as map-backed data.
    final dynamic object = value;
    try {
      member = object.value;
    } on NoSuchMethodError {
      // The object may identify itself with id instead.
    }
    if (member == null) {
      try {
        member = object.id;
      } on NoSuchMethodError {
        // Fall back to the object's string representation.
      }
    }
  }
  final key = member is String || member is num || member is bool
      ? member
      : value;
  if (key is double && key.isFinite) {
    if (key == 0) return '0';
    final text = key.toString();
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }
  return key.toString();
}

/// A reusable primitive definition. State, API, and parts are allocated per mount.
class PrimitiveDefinition<O, S, A, P> {
  const PrimitiveDefinition({
    required this.name,
    required this.initial,
    required this.api,
    required this.parts,
    this.sync,
    this.observedKey,
    this.restore,
    this.agentActions,
    this.agentItems,
    this.agentPlaces,
    this.agentState,
    this.agentShown,
    this.agentCommit,
    this.agentReads,
    this.agentConfirm,
    this.agentStepConfirms,
    this.agentStepItems,
    this.agentUnavailable,
    this.agentRefusal,
    this.agentLimits,
    this.agentTakes,
    this.secretOptions,
    this.privateParent,
    this.offLimitsParent,
    this.canReplaceSecretSelection,
    this.bindings,
    this.keyOf,
    this.controlled,
    PrimitiveSchema? schema,
  }) : _schema = schema;
  final PrimitiveSchema? _schema;
  PrimitiveSchema? get schema => _schema ?? primitiveSchemas[name];
  final String name;
  final Map<String, PrimitivePartBinder> Function(A api)? bindings;

  /// Overrides how a keyed slot identifies its item, using this mount's API.
  final String Function(A api, Object? value)? keyOf;

  /// The controlled options and their defaults, by name, like
  /// `{'value': (options.value, options.defaultValue)}`. In development
  /// (with asserts on) a mount warns once per name when it gets both from the
  /// start, and once when a controlled value becomes null. A value that
  /// arrives later, like a bound variable that starts empty, is fine.
  final Map<String, (Object?, Object?)> Function(O options)? controlled;
  final Map<String, AgentMethod> Function(O options, A api)? agentActions;
  final Iterable<AgentItem> Function(O options, A api)? agentItems;

  /// The closed places an agent can open to look behind, like other tabs.
  /// Null while there are none to open, like while it's disabled.
  final AgentPlaces? Function(O options, A api)? agentPlaces;

  /// More state an agent reads beside the observed key, like a password's
  /// `visible` or a checkbox's submitted `value`.
  final Map<String, Object?> Function(O options, A api)? agentState;

  /// Whether an agent sees it now, like a toast region while it holds a
  /// toast. It's off the page while this returns false.
  final bool Function(S state)? agentShown;

  /// Commits what an agent's step changed, like a slider's value, the way a
  /// person's interaction ends. Runs once per step that moved the value.
  final void Function(A api)? agentCommit;

  /// Reads what state holds in another form, by the key a set step names,
  /// like an image cropper's `zoom` for `setZoom`. A step reads it to tell a
  /// set that's already done.
  final Map<String, Object? Function()> Function(A api)? agentReads;

  /// More that every agent step on it needs approved, like the mark on the
  /// group it belongs to.
  final String? Function(A api)? agentConfirm;

  /// What an agent's step needs approved for what else it changes, like the
  /// members of a group that a parent checkbox checks.
  final Iterable<String?> Function(A api, AgentStep step)? agentStepConfirms;

  /// The items an agent's step changes beside those it names, by value, like
  /// a tree's rows that check with their parent.
  final Iterable<String> Function(A api, AgentStep step)? agentStepItems;

  /// Why an agent can't use it now, since a person can't either, like "its
  /// trigger is disabled". Without this, a disabled field set around it says
  /// so. An open popup still takes steps.
  final String? Function(A api)? agentUnavailable;

  /// Why it turned down a step, said of the control called `name`. Null leaves
  /// the reason to the registry.
  final String? Function(A api, AgentStep step, String name)? agentRefusal;

  /// Why an agent can't take a step that the app's own call still can, like
  /// closing a dialog that a person can't dismiss, said of the control called
  /// `name`. Null lets the step.
  final String? Function(A api, AgentStep step, String name)? agentLimits;

  /// Whether it takes a step now. A closed menu isn't opened for one it would
  /// refuse, like one that names no entry.
  final bool Function(A api, AgentStep step)? agentTakes;
  final bool Function(O options)? secretOptions;

  /// A private enclosing control also redacts the names of its individual members.
  final bool Function(O options)? privateParent;

  /// An enclosing control that is off limits for agents keeps its individual
  /// members off limits too.
  final bool Function(O options)? offLimitsParent;
  final bool Function(A api)? canReplaceSecretSelection;
  final String? observedKey;
  final bool Function(A api, S value)? restore;
  final S Function(O options) initial;
  final A Function(PrimitiveContext<O, S> context) api;
  final P Function(PrimitiveContext<O, S> context, A api) parts;
  final S Function(O options, S previous)? sync;
  PrimitiveInstance<O, S, A, P> create(
    O options, {
    ObservationRegistry? observer,
    String? label,
    bool secret = false,
    bool offLimits = false,
    String? confirm,
  }) => PrimitiveInstance._(
    this,
    options,
    observer,
    label,
    secret,
    offLimits,
    confirm,
  );
}

class PrimitiveContext<O, S> with ControllerNotifications {
  PrimitiveContext._(this._options, this._state);
  ObservedControl? _control;
  String? _key;
  O _options;
  S _state;
  bool _disposed = false;
  final _cleanups = <void Function()>[];
  final _optionListeners = <void Function(O)>{};
  O get options => _options;
  S get state => _state;
  late final _latest = LatestValue<S>(() => _state);

  /// The state the last controlled [change] asked for, until the owner hands
  /// over options or the tick ends, and [state] otherwise. A command that
  /// builds on the current state, like a toggle, reads it.
  S get latest => _latest.value;

  /// Set while new options are handed over: like upstream's `setOptions`,
  /// subscribers then hear only a state that differs once they're in.
  bool _handing = false;
  bool _told = false;
  final _views = _SlotViews();

  @override
  void notifyListeners() {
    if (_handing) {
      _told = true;
    } else {
      super.notifyListeners();
    }
  }

  bool get mounted => !_disposed;

  /// Whether slots are read with earlier props only to compare what they show.
  bool get comparing => _views.comparing;

  bool _formDisabled = false;

  /// Whether the rendered root inherits a disabled fieldset.
  bool get formDisabled => _formDisabled;
  late final bool Function() _readSecret;
  bool get observationSecret => !mounted || _readSecret();
  late final bool Function() _readOffLimits;

  /// Whether agents may not see or change it, by its own mark, the region
  /// around it or the control it belongs to.
  bool get observationOffLimits => _readOffLimits();

  /// What a person must approve before an agent acts on it, from its own mark
  /// or the region around it, for the group it belongs to.
  String? get observationConfirm => _control?.ownConfirm;
  void setFormDisabled(bool disabled) {
    if (!mounted || _formDisabled == disabled) return;
    _formDisabled = disabled;
    notifyListeners();
  }

  /// Immutable state and Dart equality determine whether subscribers need to run.
  bool setState(S next, {String reason = "imperative"}) {
    if (!mounted || next == _state) return false;
    final previous = _state;
    _latest.clear();
    _state = next;
    if (_key case final key?) _control?.change(key, previous, next, reason);
    notifyListeners();
    return true;
  }

  /// Cancellable transition. Controlled changes wait for new owner options.
  bool change<R>(
    S next,
    R reason, {
    void Function(ValueChange<S, R>)? onChange,
    bool controlled = false,
  }) => changeWithDetails(
    ValueChange(next, reason),
    onChange: onChange,
    controlled: controlled,
  );

  /// Applies the same veto and ownership rules to renderer-specific details.
  bool changeWithDetails<D extends ValueChange<S, Object?>>(
    D details, {
    void Function(D)? onChange,
    bool controlled = false,
  }) {
    if (!mounted || details.value == latest) return false;
    final revision = _latest.revision;
    onChange?.call(details);
    if (!mounted || details.cancelled) return false;
    if (controlled) {
      // An owner that already answered, or a value the callback asked for
      // itself, is what the next command builds on.
      if (_latest.revision == revision) _latest.ask(details.value);
    } else {
      final reason = details.reason;
      setState(
        details.value,
        reason: reason is Enum ? reason.name : reason.toString(),
      );
    }
    return true;
  }

  /// Changes one field of the state, read by [read] and written by [write],
  /// with the same veto and ownership rules as [change]. The field is written
  /// into the state as it stands after [onChange] returns, so a change the
  /// callback makes to another field stays. A change the callback makes to
  /// this field stands over this one.
  bool changeField<T, R>(
    T Function(S state) read,
    S Function(S state, T value) write,
    T value,
    R reason, {
    void Function(ValueChange<T, R>)? onChange,
    bool controlled = false,
  }) {
    if (!mounted) return false;
    final before = read(state);
    if (before == value) return false;
    final details = ValueChange<T, R>(value, reason);
    onChange?.call(details);
    if (!mounted || details.cancelled) return false;
    if (controlled || read(state) != before) return true;
    setState(
      write(state, value),
      reason: reason is Enum ? reason.name : reason.toString(),
    );
    return true;
  }

  /// Runs after option synchronization, including updates that leave state unchanged.
  void Function() onOptions(void Function(O) listener) {
    if (!mounted) throw StateError('The primitive is disposed.');
    _optionListeners.add(listener);
    return () => _optionListeners.remove(listener);
  }

  /// Composes an observable behavior into this instance's lifetime.
  /// The returned unsubscribe function is safe to call before disposal.
  void Function() listenTo(
    ControllerNotifications source,
    void Function() listener,
  ) {
    if (!mounted) throw StateError('The primitive is disposed.');
    source.addListener(listener);
    void stop() {
      source.removeListener(listener);
      _cleanups.remove(stop);
    }

    onDispose(stop);
    return stop;
  }

  /// Reports a derived value only when it changes, using Dart equality.
  void Function() watch<T>(
    T Function(S state) read,
    void Function(T) listener,
  ) {
    var previous = read(state);
    return listenTo(this, () {
      final next = read(state);
      if (previous != next) {
        previous = next;
        listener(next);
      }
    });
  }

  void onDispose(void Function() callback) {
    if (!mounted) throw StateError('The primitive is disposed.');
    _cleanups.add(callback);
  }

  void _dispose() {
    if (!mounted) return;
    _disposed = true;
    Object? firstError;
    StackTrace? firstStack;
    for (final cleanup in _cleanups.reversed.toList()) {
      try {
        cleanup();
      } catch (error, stack) {
        firstError ??= error;
        firstStack ??= stack;
      }
    }
    _cleanups.clear();
    _optionListeners.clear();
    if (firstError != null) Error.throwWithStackTrace(firstError, firstStack!);
  }
}

/// Snapshots name components the way upstream's agent does: in kebab case.
String _observedComponentName(String name) => name.replaceAllMapped(
  RegExp('[A-Z]'),
  (match) => '-${match[0]!.toLowerCase()}',
);

class PrimitiveInstance<O, S, A, P> with ObservationPlacement {
  PrimitiveInstance._(
    this.definition,
    O options,
    ObservationRegistry? observer,
    String? label,
    bool secret,
    bool offLimits,
    String? confirm,
  ) : context = PrimitiveContext._(options, definition.initial(options)) {
    context._key = definition.observedKey;
    context._readSecret = () =>
        _secret ||
        isInSecretScope() ||
        resolveRenderedSecret?.call() == true ||
        definition.secretOptions?.call(context.options) == true ||
        definition.privateParent?.call(context.options) == true;
    context._readOffLimits = () =>
        _offLimits ||
        isInOffLimitsScope() ||
        resolveRenderedOffLimits?.call() == true ||
        definition.offLimitsParent?.call(context.options) == true;
    setObserver(
      observer,
      label: label,
      secret: secret,
      offLimits: offLimits,
      confirm: confirm,
    );
    context.onDispose(() => context._control?.detach());
    _checkControlled(options);
    try {
      api = definition.api(context);
      final outer = _SlotViews.building;
      _SlotViews.building = context._views;
      try {
        parts = definition.parts(context, api);
      } finally {
        _SlotViews.building = outer;
      }
      _bindings = definition.bindings?.call(api) ?? const {};
    } catch (_) {
      context._dispose();
      rethrow;
    }
    _devInstance('create');
  }

  void _devInstance(String action) {
    if (!SdkDevtools.enabled) return;
    String? id;
    try {
      final value = (context.options as dynamic).id;
      if (value is String) id = value;
    } catch (_) {}
    SdkDevtools.emit(
      DevEvent(
        type: 'instance',
        component: definition.name,
        id: id,
        action: action,
      ),
    );
  }

  final PrimitiveDefinition<O, S, A, P> definition;
  final PrimitiveContext<O, S> context;
  late final A api;
  late final P parts;

  late final Map<String, PrimitivePartBinder> _bindings;
  int _nextPartId = 0;

  final _features = <PrimitiveFeature<S, A>>{};
  final _featureSlots = <String, PrimitiveSlot<Object?, Object?>>{};
  final _featureBindings = <String, PrimitivePartBinder>{};

  /// Adds [feature]'s slots and api to this instance. Using a feature again
  /// changes nothing and returns false. Other instances don't get it.
  bool use(PrimitiveFeature<S, A> feature) {
    if (!context.mounted) throw StateError('The primitive is disposed.');
    if (!_features.add(feature)) return false;
    for (final MapEntry(key: name, value: view) in feature.slots.entries) {
      _featureSlots.putIfAbsent(name, () {
        final outer = _SlotViews.building;
        _SlotViews.building = context._views;
        try {
          return PrimitiveSlot((props) => view(context.state, props));
        } finally {
          _SlotViews.building = outer;
        }
      });
    }
    _featureBindings.addAll(feature.bindings?.call(api) ?? const {});
    feature.extend?.call(api);
    return true;
  }

  /// A slot a used feature added, read like the primitive's own slots. Null
  /// while no feature used here has one by that name.
  PrimitiveSlot<Object?, Object?>? featureSlot(String name) =>
      _featureSlots[name];

  MountedPrimitivePart mountPart(String slot) {
    if (!context.mounted) throw StateError('The primitive is disposed.');
    final fields = definition.schema?.slots[slot];
    final idField = fields?.entries
        .where((field) => field.value.kind == 'id')
        .firstOrNull
        ?.key;
    final part = MountedPrimitivePart._(
      slot,
      resolvePart,
      _bindings[slot] ?? _featureBindings[slot],
      idField,
      () => 'ui-${definition.name}-$slot-${++_nextPartId}',
      (part) => context._cleanups.remove(part.dispose),
    );
    context.onDispose(part.dispose);
    return part;
  }

  /// The item builder receives its domain value. Nested slots receive its id.
  PrimitivePartProps resolvePart(
    String slot,
    Map<String, String> attributes,
    Map<String, Object?> properties,
    Map<String, Object?> ancestors,
  ) {
    final schema = definition.schema;
    final props = <String, Object?>{
      ...?schema?.readAttributes(attributes, slot: slot, ancestors: ancestors),
      ...properties,
    };
    final fields = schema?.slots[slot];
    final keyField = fields?.entries
        .where((field) => field.value.kind == 'key')
        .firstOrNull;
    if (keyField != null) {
      final value = props[keyField.key];
      props['id'] ??=
          definition.keyOf?.call(api, value) ?? _defaultItemKey(value);
    }
    final own = Map<String, Object?>.unmodifiable(props);
    return (
      own: own,
      inherited: keyField == null
          ? own
          : Map<String, Object?>.unmodifiable({...own, 'value': own['id']}),
    );
  }

  ObservationRegistry? _registry;

  /// Supplies a live renderer name when the author did not give an observation label.
  String? Function()? resolveRenderedLabel;
  bool Function()? resolveRenderedSecret;

  /// Whether the renderer finds the primitive's own part off limits, like a
  /// root with `data-agent-hidden`.
  bool Function()? resolveRenderedOffLimits;

  String? _label, _confirmation;
  bool _secret = false, _offLimits = false;
  void setObserver(
    ObservationRegistry? registry, {
    String? label,
    bool secret = false,
    bool offLimits = false,
    String? confirm,
  }) {
    if (!context.mounted ||
        definition.observedKey == null ||
        identical(registry, _registry) &&
            label == _label &&
            secret == _secret &&
            offLimits == _offLimits &&
            confirm == _confirmation) {
      context._control?.noteRecordSoon();
      return;
    }
    context._control?.detach(
      private: secret && !_secret || offLimits && !_offLimits,
    );
    _registry = registry;
    _label = label;
    _secret = secret;
    _offLimits = offLimits;
    _confirmation = confirm;
    context._control = registry?.attach(
      _observedComponentName(definition.name),
      resolvePosition: currentPosition,
      resolveSections: currentSections,
      resolveRow: currentRow,
      resolveSecret: () => context._readSecret(),
      resolveOffLimits: () => context._readOffLimits(),
      canReplaceSecretSelection: definition.canReplaceSecretSelection == null
          ? null
          : () => definition.canReplaceSecretSelection!(api),
      hidden: () =>
          isInHiddenScope() ||
          resolveRenderedOffLimits?.call() == true ||
          definition.agentShown?.call(context.state) == false,
      placement: this,
      commit: definition.agentCommit == null
          ? null
          : () => definition.agentCommit!(api),
      resolveLabel: () =>
          definition.privateParent?.call(context.options) == true
          ? null
          : label ?? resolveRenderedLabel?.call(),
      label: label,
      secret: secret,
      offLimits: offLimits,
      confirm: confirm,
      resolveConfirm: definition.agentConfirm == null
          ? null
          : () => context.mounted ? definition.agentConfirm!(api) : null,
      stepConfirms: definition.agentStepConfirms == null
          ? null
          : (step) => context.mounted
                ? definition.agentStepConfirms!(api, step)
                : const [],
      stepItems: definition.agentStepItems == null
          ? null
          : (step) => context.mounted
                ? definition.agentStepItems!(api, step)
                : const [],
      items: () =>
          definition.agentItems?.call(context.options, api) ?? const [],
      places: definition.agentPlaces == null
          ? null
          : () => context.mounted
                ? definition.agentPlaces!(context.options, api)
                : null,
      resolveRowKey: currentRowKey,
      read: () => {
        definition.observedKey!: context.state,
        ...?definition.agentState?.call(context.options, api),
      },
      actions: _agentActions,
      unavailable: () => !context.mounted
          ? null
          : definition.agentUnavailable != null
          ? definition.agentUnavailable!(api)
          : context.formDisabled
          ? 'the field set around it is disabled'
          : null,
      locked: _lockedNow,
      explainRefusal: definition.agentRefusal == null
          ? null
          : (step, name, secret) => context.mounted && !secret
                ? definition.agentRefusal!(api, step, name)
                : null,
      limits: definition.agentLimits == null
          ? null
          : (step, name, _) => context.mounted
                ? definition.agentLimits!(api, step, name)
                : null,
      takes: definition.agentTakes == null
          ? null
          : (step) => !context.mounted || definition.agentTakes!(api, step),
      resolveHolder: _controller,
      reads: definition.agentReads == null
          ? null
          : () => definition.agentReads!(api),
      restore: (key, expected, value) {
        if (key != definition.observedKey ||
            value is! S ||
            !sameObservedValue(context.state, expected)) {
          return false;
        }
        return sameObservedValue(context.state, value) ||
            definition.restore?.call(api, value) == true &&
                sameObservedValue(context.state, value);
      },
    );
  }

  /// The controller its caller supplies, which holds the value however often it
  /// is mounted.
  Object? _controller() {
    final dynamic options = context.options;
    try {
      return options.controller;
    } on NoSuchMethodError {
      return null;
    }
  }

  /// Whether its api, controller or options say it's disabled or read-only, to
  /// say why it takes no step.
  bool _lockedNow() {
    if (!context.mounted) return false;
    final dynamic object = api, options = context.options;
    for (final read in <Object? Function()>[
      () => object.disabled,
      () => object.readOnly,
      () => object.controller.disabled,
      () => object.controller.readOnly,
      () => options.disabled,
      () => options.readOnly,
    ]) {
      try {
        if (read() == true) return true;
      } on NoSuchMethodError {
        // It has no such state.
      }
    }
    return false;
  }

  Map<String, AgentMethod> _agentActions() {
    final actions =
        definition.agentActions?.call(context.options, api) ??
        const <String, AgentMethod>{};
    final key = definition.observedKey;
    if (context.state is! List || key == null || key.isEmpty) return actions;
    final setter = 'set${key[0].toUpperCase()}${key.substring(1)}';
    final method = actions[setter];
    if (method == null) return actions;
    final option = definition.schema?.options[key];
    if (key == 'value' && option == null) return actions;
    final field = option ?? const SchemaField('list');
    return {
      ...actions,
      setter: (args) {
        if (args.isEmpty) return false;
        final list = field.listArgument(args.first);
        if (list == null) return false;
        return method([list, ...args.skip(1)]);
      },
    };
  }

  final _controlledWas = <String, bool>{};
  final _controlledWarned = <String>{};
  void _checkControlled(O options) {
    final read = definition.controlled;
    if (read == null) return;
    assert(() {
      void once(String key, String message) {
        if (!_controlledWarned.add(key)) return;
        // ignore: avoid_print
        print('${definition.name}: $message');
      }

      for (final MapEntry(key: name, value: (value, fallback)) in read(
        options,
      ).entries) {
        final isControlled = value != null;
        final fallbackName =
            'default${name[0].toUpperCase()}${name.substring(1)}';
        if (isControlled &&
            !_controlledWas.containsKey(name) &&
            fallback != null) {
          once('$name+', 'got `$name` and `$fallbackName`. Pass one.');
        }
        if (_controlledWas[name] == true && !isControlled) {
          once(
            name,
            'stopped controlling `$name`: it was passed and is now null, so '
            'the component keeps its last value.',
          );
        }
        _controlledWas[name] = isControlled;
      }
      return true;
    }());
  }

  void updateOptions(O next) {
    if (!context.mounted) throw StateError('The primitive is disposed.');
    // What it holds was private if it is so until these options.
    context._control?.noteHeld();
    final sync = definition.sync;
    final state = sync == null ? context.state : sync(next, context.state);
    final before = context.state;
    context._options = next;
    context._latest.clear();
    _checkControlled(next);
    // Options handed over unchanged tell no subscriber. The renderer that
    // hands them over renders them itself.
    final outer = context._handing;
    final toldBefore = context._told;
    context._handing = true;
    context._told = false;
    try {
      context.setState(state);
      for (final listener in context._optionListeners.toList()) {
        if (context._optionListeners.contains(listener)) listener(next);
      }
    } finally {
      context._handing = outer;
    }
    context._control?.noteRecord();
    final told = context._told;
    context._told = toldBefore || told;
    if (outer || !context.mounted) return;
    // Like upstream, a new state tells subscribers. Options a primitive
    // shows outside its state tell them only when a slot read since the last
    // options now shows something else.
    if (!_sameView(context.state, before) || told && context._views.changed()) {
      context.notifyListeners();
    }
    context._views.forget();
  }

  void dispose() {
    if (!context._disposed) _devInstance('destroy');
    context._dispose();
  }
}

/// Slots and api that a primitive takes on only once an instance uses it, like
/// a select's select-all option. [extend] runs once per instance, with that
/// instance's api, so it can fill hooks the api calls.
class PrimitiveFeature<S, A> {
  const PrimitiveFeature({this.slots = const {}, this.bindings, this.extend});

  /// Each slot's view, from the instance's current state and the part's props.
  final Map<String, Object? Function(S state, Object? props)> slots;
  final Map<String, PrimitivePartBinder> Function(A api)? bindings;
  final void Function(A api)? extend;
}

/// Reusable slot with typed per-part properties and a derived render value.
/// Reading it has no side effects. Renderers can safely resolve it during SSR.
class PrimitiveSlot<Props, View> {
  PrimitiveSlot(this._resolve) : _views = _SlotViews.building;
  final View Function(Props props) _resolve;
  final _SlotViews? _views;

  View Function(Props props) get resolve => _read;

  Object? _again(Object? props) => _resolve(props as Props);

  View _read(Props props) {
    final view = _resolve(props);
    _views?.record(this, props, view);
    return view;
  }
}

/// What each slot of one instance showed since options last came, so an
/// update can tell whether those options change anything a renderer shows.
class _SlotViews {
  static _SlotViews? building;
  static const _limit = 256;
  bool comparing = false;
  final _shown = <PrimitiveSlot<dynamic, dynamic>, Map<Object?, Object?>>{};
  bool _overflow = false;

  void record(
    PrimitiveSlot<dynamic, dynamic> slot,
    Object? props,
    Object? view,
  ) {
    final seen = _shown[slot] ??= {};
    if (seen.length >= _limit && !seen.containsKey(props)) {
      _overflow = true;
      return;
    }
    seen[props] = view;
  }

  void forget() {
    _shown.clear();
    _overflow = false;
  }

  /// Whether nothing read is known to look the same now. Forgets the reads.
  bool changed() {
    comparing = true;
    try {
      if (_overflow || _shown.isEmpty) return true;
      for (final MapEntry(key: slot, value: seen) in _shown.entries) {
        for (final MapEntry(key: props, value: view) in seen.entries) {
          final Object? now;
          try {
            now = slot._again(props);
          } catch (_) {
            return true;
          }
          if (!_sameView(view, now)) return true;
        }
      }
      return false;
    } finally {
      comparing = false;
      _shown.clear();
      _overflow = false;
    }
  }
}

/// Views are records, lists and values. Functions in them, like a part's
/// handlers, are how it acts, not what it shows: a new closure counts as the
/// same, the way upstream treats a callback written inline. A value that
/// prints only its type might hide a change, so it counts as one.
bool _sameView(Object? a, Object? b) {
  if (a == b) return true;
  final text = '$a';
  return text == '$b' && !text.contains('Instance of ');
}
