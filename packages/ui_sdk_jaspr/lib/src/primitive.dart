import 'package:jaspr/jaspr.dart';

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

import 'dom_part.dart';
import 'dom_tree.dart' show DomObservationPosition, composedClosest;
import 'observation_names.dart'
    show
        nativeObservationRow,
        nativeObservationSections,
        observationSecret,
        primitiveObservationName;

class SdkObservationScope extends InheritedComponent {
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
    web.Node? Function()? anchor,
  }) {
    if (kIsWeb && placement != null && context is Element) {
      web.Node? node() =>
          anchor == null ? context.slot.target?.renderObject.node : anchor();
      placement.resolvePosition = () => DomObservationPosition.of(node());
      web.HTMLElement? root() {
        final element = node();
        return element != null && element.isA<web.HTMLElement>()
            ? element as web.HTMLElement
            : null;
      }

      placement.surroundingSections = () => nativeObservationSections(root());
      placement.surroundingRow = () => nativeObservationRow(root());
      placement.surroundingSecret = () {
        final node = root();
        return node != null && observationSecret(node);
      };
      placement.surroundingHidden = () {
        final node = root();
        return node != null &&
            composedClosest(node, '[data-agent-hidden]') != null;
      };
    }
    return context
        .dependOnInheritedComponentOfExactType<SdkObservationScope>()
        ?.registry;
  }
}

/// Mounts one primitive instance and renders its current parts on state changes.
class SdkPrimitive<O, S, A, P> extends StatefulComponent {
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
  final Component Function(PrimitiveInstance<O, S, A, P> instance) builder;
  @override
  State<SdkPrimitive<O, S, A, P>> createState() =>
      _PrimitiveState<O, S, A, P>();
}

class _PrimitiveState<O, S, A, P> extends State<SdkPrimitive<O, S, A, P>> {
  late PrimitiveInstance<O, S, A, P> instance;
  void attach() {
    instance = component.definition.create(
      component.options,
      observer: component.observer,
      label: component.observationLabel,
      secret: component.secret,
      offLimits: component.offLimits,
      confirm: component.confirm,
    );
    if (kIsWeb) instance.resolveRenderedLabel = renderedLabel;
    instance.context.addListener(refresh);
  }

  String? renderedLabel() {
    final parts = <String, Set<web.HTMLElement>>{};
    final root = (context as Element).slot.target?.renderObject.node;
    var ownsRoot = false;
    void collect(Element element) {
      final child = element.component;
      if (child is SdkPrimitive) return;
      if (!ownsRoot && child is DomComponent) {
        ownsRoot = element.slot.target?.renderObject.node == root;
      }
      final slot = switch (child) {
        SdkPrimitivePart() => child.slot,
        SdkDomPart() => child.slot,
        _ => null,
      };
      if (slot != null) {
        final node = element.slot.target?.renderObject.node;
        if (node != null && node.isA<web.HTMLElement>()) {
          (parts[slot] ??= {}).add(node as web.HTMLElement);
        }
      }
      element.visitChildElements(collect);
    }

    context.visitChildElements(collect);
    if (ownsRoot && root != null && root.isA<web.HTMLElement>()) {
      parts.putIfAbsent('root', () => {root as web.HTMLElement});
    }
    return primitiveObservationName(parts);
  }

  ObservationRegistry? inheritedRegistry;
  void bindObserver() => instance.setObserver(
    component.observer ?? inheritedRegistry,
    label: component.observationLabel,
    secret: component.secret,
    offLimits: component.offLimits,
    confirm: component.confirm,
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
  void didUpdateComponent(SdkPrimitive<O, S, A, P> old) {
    super.didUpdateComponent(old);
    if (old.definition != component.definition) {
      detach();
      attach();
      inheritedRegistry = SdkObservationScope.of(context, placement: instance);
      bindObserver();
    } else {
      bindObserver();
      instance.context.removeListener(refresh);
      try {
        instance.updateOptions(component.options);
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
  Component build(BuildContext context) => _PrimitiveScope<O, S, A, P>(
    instance: instance,
    child: _SchemaScope(
      schema: instance.definition.schema,
      ancestors: const {},
      child: component.builder(instance),
    ),
  );
}

class _PrimitiveScope<O, S, A, P> extends InheritedComponent {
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
        .dependOnInheritedComponentOfExactType<_PrimitiveScope<O, S, A, P>>()
        ?.instance;
    if (instance == null || !identical(this, instance.definition))
      throw StateError('No matching $name primitive above this part.');
    return instance;
  }
}

class _SchemaScope extends InheritedComponent {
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
class SdkPrimitivePart extends StatelessComponent {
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
  final Component Function(Map<String, Object?> props) builder;
  @override
  Component build(BuildContext context) {
    final scope = context.dependOnInheritedComponentOfExactType<_SchemaScope>();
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
