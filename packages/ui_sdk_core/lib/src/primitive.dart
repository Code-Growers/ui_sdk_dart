import 'controller.dart';
import 'primitive_schema.dart';
import 'observation.dart';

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
    this.keyOf,
    PrimitiveSchema? schema,
  }) : _schema = schema;
  final PrimitiveSchema? _schema;
  PrimitiveSchema? get schema => _schema ?? primitiveSchemas[name];
  final String name;
  /// Overrides how a keyed slot identifies its item, using this mount's API.
  final String Function(A api, Object? value)? keyOf;
  final Map<String, AgentMethod> Function(O options, A api)? agentActions;
  final Iterable<AgentItem> Function(O options, A api)? agentItems;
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
  bool get mounted => !_disposed;

  /// Immutable state and Dart equality determine whether subscribers need to run.
  bool setState(S next, {String reason = "imperative"}) {
    if (!mounted || next == _state) return false;
    final previous = _state;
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
    if (!mounted || details.value == state) return false;
    onChange?.call(details);
    if (!mounted || details.cancelled) return false;
    if (!controlled) {
      final reason = details.reason;
      setState(
        details.value,
        reason: reason is Enum ? reason.name : reason.toString(),
      );
    }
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
    setObserver(
      observer,
      label: label,
      secret: secret,
      offLimits: offLimits,
      confirm: confirm,
    );
    context.onDispose(() => context._control?.detach());
    try {
      api = definition.api(context);
      parts = definition.parts(context, api);
    } catch (_) {
      context._dispose();
      rethrow;
    }
  }
  final PrimitiveDefinition<O, S, A, P> definition;
  final PrimitiveContext<O, S> context;
  late final A api;
  late final P parts;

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
            confirm == _confirmation)
      return;
    context._control?.detach();
    _registry = registry;
    _label = label;
    _secret = secret;
    _offLimits = offLimits;
    _confirmation = confirm;
    context._control = registry?.attach(
      definition.name,
      resolvePosition: currentPosition,
      resolveSections: currentSections,
      resolveRow: currentRow,
      resolveSecret: isInSecretScope,
      hidden: isInHiddenScope,
      resolveLabel: () => label ?? resolveRenderedLabel?.call(),
      label: label,
      secret: secret,
      offLimits: offLimits,
      confirm: confirm,
      items: () =>
          definition.agentItems?.call(context.options, api) ?? const [],
      read: () => {definition.observedKey!: context.state},
      actions: _agentActions,
      restore: (key, expected, value) {
        if (key != definition.observedKey ||
            value is! S ||
            context.state != expected)
          return false;
        return context.state == value ||
            definition.restore?.call(api, value) == true &&
                context.state == value;
      },
    );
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

  void updateOptions(O next) {
    if (!context.mounted) throw StateError('The primitive is disposed.');
    final sync = definition.sync;
    final state = sync == null ? context.state : sync(next, context.state);
    context._options = next;
    context.setState(state);
    for (final listener in context._optionListeners.toList()) {
      if (context._optionListeners.contains(listener)) listener(next);
    }
  }

  void dispose() => context._dispose();
}

/// Reusable slot with typed per-part properties and a derived render value.
/// Reading it has no side effects. Renderers can safely resolve it during SSR.
class PrimitiveSlot<Props, View> {
  const PrimitiveSlot(this.resolve);
  final View Function(Props props) resolve;
}
