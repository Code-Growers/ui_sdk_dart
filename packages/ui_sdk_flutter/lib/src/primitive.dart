import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

class _WidgetObservationPosition implements ObservationPosition {
  _WidgetObservationPosition(this.path);
  final List<Element> path;

  static _WidgetObservationPosition? of(BuildContext context) {
    if (!context.mounted || context is! Element) return null;
    final ancestors = [context];
    context.visitAncestorElements((element) {
      ancestors.add(element);
      return true;
    });
    return _WidgetObservationPosition(ancestors.reversed.toList());
  }

  @override
  Element get tree => path.first;

  @override
  int compareTo(covariant _WidgetObservationPosition other) {
    for (var i = 1; i < path.length && i < other.path.length; i++) {
      final left = path[i], right = other.path[i];
      if (left == right) continue;
      final a = left.slot, b = right.slot;
      if (a is IndexedSlot && b is IndexedSlot)
        return a.index.compareTo(b.index);
      // Widgets with named slots define their order by visiting their children.
      var order = 0;
      path[i - 1].visitChildElements((element) {
        if (order != 0) return;
        if (element == left) order = -1;
        if (element == right) order = 1;
      });
      return order;
    }
    return path.length.compareTo(other.path.length);
  }
}

class SdkObservationScope extends InheritedWidget {
  const SdkObservationScope({
    super.key,
    required this.registry,
    required super.child,
  });
  final ObservationRegistry registry;
  @override
  bool updateShouldNotify(SdkObservationScope old) => old.registry != registry;
  static ObservationRegistry? of(
    BuildContext context, {
    ObservationPlacement? placement,
  }) {
    if (placement != null) {
      placement.resolvePosition = () => _WidgetObservationPosition.of(context);
      final row = SdkObservationRow.of(context);
      placement.surroundingRow = () => row == null || row.isEmpty ? null : row;
    }
    return context
        .dependOnInheritedWidgetOfExactType<SdkObservationScope>()
        ?.registry;
  }
}

/// Supplies the record name for observed controls in a list or table row.
class SdkObservationRow extends InheritedWidget {
  const SdkObservationRow({
    super.key,
    required this.label,
    required super.child,
  });
  final String label;

  static String? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SdkObservationRow>()?.label;

  /// Uses the opening anchor when available, otherwise all anchors must share
  /// a row. A popup with no anchors takes the row surrounding its root.
  static String? popupName(
    BuildContext root, {
    required Iterable<BuildContext> triggers,
    required Object? active,
  }) {
    final anchors = triggers.contains(active)
        ? [active as BuildContext]
        : triggers.isEmpty
        ? [root]
        : triggers;
    final rows = {
      for (final anchor in anchors)
        if (anchor.mounted)
          anchor.getElementForInheritedWidgetOfExactType<SdkObservationRow>(),
    };
    final row = rows.singleOrNull?.widget as SdkObservationRow?;
    return row == null || row.label.isEmpty ? null : row.label;
  }

  @override
  bool updateShouldNotify(SdkObservationRow old) => label != old.label;
}

/// Mounts one primitive instance and renders its current parts on state changes.
class SdkPrimitive<O, S, A, P> extends StatefulWidget {
  const SdkPrimitive({
    super.key,
    required this.definition,
    required this.options,
    required this.builder,
    this.observer,
    this.observationLabel,
    this.secret = false,
    this.offLimits = false,
    this.confirm,
  });
  final ObservationRegistry? observer;
  final String? observationLabel, confirm;
  final bool secret, offLimits;
  final PrimitiveDefinition<O, S, A, P> definition;
  final O options;
  final Widget Function(PrimitiveInstance<O, S, A, P> instance) builder;
  @override
  State<SdkPrimitive<O, S, A, P>> createState() =>
      _PrimitiveState<O, S, A, P>();
}

class _PrimitiveState<O, S, A, P> extends State<SdkPrimitive<O, S, A, P>> {
  late PrimitiveInstance<O, S, A, P> instance;
  void attach() {
    instance = widget.definition.create(
      widget.options,
      observer: widget.observer,
      label: widget.observationLabel,
      secret: widget.secret,
      offLimits: widget.offLimits,
      confirm: widget.confirm,
    );
    instance.context.addListener(refresh);
  }

  ObservationRegistry? inheritedRegistry;
  void bindObserver() => instance.setObserver(
    widget.observer ?? inheritedRegistry,
    label: widget.observationLabel,
    secret: widget.secret,
    offLimits: widget.offLimits,
    confirm: widget.confirm,
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    inheritedRegistry = SdkObservationScope.of(context, placement: instance);
    bindObserver();
  }

  void detach() {
    instance.context.removeListener(refresh);
    instance.dispose();
  }

  void refresh() => setState(() {});
  @override
  void initState() {
    super.initState();
    attach();
  }

  @override
  void didUpdateWidget(SdkPrimitive<O, S, A, P> old) {
    super.didUpdateWidget(old);
    if (old.definition != widget.definition) {
      detach();
      attach();
      inheritedRegistry = SdkObservationScope.of(context, placement: instance);
      bindObserver();
    } else {
      bindObserver();
      instance.context.removeListener(refresh);
      try {
        instance.updateOptions(widget.options);
      } finally {
        instance.context.addListener(refresh);
      }
    }
  }

  @override
  void dispose() {
    detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _PrimitiveScope<O, S, A, P>(
    instance: instance,
    child: _SchemaScope(
      schema: instance.definition.schema,
      ancestors: const {},
      child: widget.builder(instance),
    ),
  );
}

class _PrimitiveScope<O, S, A, P> extends InheritedWidget {
  const _PrimitiveScope({required this.instance, required super.child});
  final PrimitiveInstance<O, S, A, P> instance;
  @override
  bool updateShouldNotify(_PrimitiveScope<O, S, A, P> old) => true;
}

/// Reads the owning primitive from a separately composed part. Descendants
/// rebuild when the primitive state or owner options change.
extension PrimitiveScopeLookup<O, S, A, P> on PrimitiveDefinition<O, S, A, P> {
  PrimitiveInstance<O, S, A, P> of(BuildContext context) {
    final instance = context
        .dependOnInheritedWidgetOfExactType<_PrimitiveScope<O, S, A, P>>()
        ?.instance;
    if (instance == null || !identical(this, instance.definition))
      throw StateError('No matching $name primitive above this part.');
    return instance;
  }
}

class _SchemaScope extends InheritedWidget {
  const _SchemaScope({
    required this.schema,
    required this.ancestors,
    required super.child,
  });
  final PrimitiveSchema? schema;
  final Map<String, Object?> ancestors;
  @override
  bool updateShouldNotify(_SchemaScope old) =>
      old.schema != schema || old.ancestors != ancestors;
}

/// Resolves this slot's attributes and inherited properties before building its
/// view. Explicit Dart properties take precedence over the attribute values.
class SdkPrimitivePart extends StatelessWidget {
  const SdkPrimitivePart({
    super.key,
    required this.slot,
    required this.builder,
    this.attributes = const {},
    this.properties = const {},
  });
  final String slot;
  final Map<String, String> attributes;
  final Map<String, Object?> properties;
  final Widget Function(Map<String, Object?> props) builder;
  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_SchemaScope>();
    if (scope == null)
      throw StateError('A primitive part requires an SdkPrimitive host.');
    final resolved = Map<String, Object?>.unmodifiable({
      ...?scope.schema?.readAttributes(
        attributes,
        slot: slot,
        ancestors: scope.ancestors,
      ),
      ...properties,
    });
    return _SchemaScope(
      schema: scope.schema,
      ancestors: {...scope.ancestors, slot: resolved},
      child: builder(resolved),
    );
  }
}
