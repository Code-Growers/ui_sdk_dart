import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'field.dart' show SdkFieldSet;
import 'observation_choices.dart';
import 'toolbar.dart' show JoinedToolbarMember;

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
    if (instance.api case AccordionApi api) {
      api.renderedChoices = () => accordionChoices(api);
      api.bindFocusHandler(
        (key) => focusPart('trigger', key),
        focusFirst: () => focusPart('trigger'),
      );
    } else if (instance.api case ToggleGroupApi api) {
      api.bindItemOrder(() => _toggleMembers(api).map((entry) => entry.key));
      api.renderedItems = () sync* {
        for (final entry in _toggleMembers(api)) {
          final details = entry.hidden
              ? null
              : mountedChoiceDetails(
                  entry.element,
                  exclude: (widget) => widget is SdkPrimitive,
                );
          yield (
            key: entry.key,
            label: details?.label,
            disabled: details == null || details.disabled,
          );
        }
      };
    } else if (instance.api case ToolbarApi api) {
      api.bindItemOrder(() => _toolbarOrder(api));
      api.bindFocusHandler((id) {
        for (final part in renderedParts('input')) {
          if (part.props['id'] != id) continue;
          final editor = _editorIn(part.element);
          if (editor == null) break;
          // Typing needs the editor's own node, not a wrapper around it.
          editor.focusNode.requestFocus();
          // Arrow keys enter a field at the edge they came from.
          if (api.controller.caretAtEnd case final atEnd?) {
            editor.controller.selection = TextSelection.collapsed(
              offset: atEnd ? editor.controller.text.length : 0,
            );
          }
          return;
        }
        focusPart('button', id, 'id', _toolbarSlots);
      });
    } else if (instance.api case CalendarApi api) {
      var pending = false;
      // Focus moves after the calendar builds the new day, which may be in
      // another month.
      api.bindFocusHandler((_) {
        if (pending) return;
        pending = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          pending = false;
          if (mounted) {
            focusPart('day', isoDay(api.controller.focused));
          }
        });
        WidgetsBinding.instance.ensureVisualUpdate();
      });
    } else if (instance.api case RadioGroupApi api) {
      api.bindItemOrder(
        () =>
            renderedParts(api.itemSlot)
                .map((part) => part.props['value'] as String),
      );
      api.bindFocusHandler((value) => focusPart(api.itemSlot, value));
    } else if (instance.api case NumberInputApi api) {
      api.bindFocusHandler(() => focusPart('control'));
    } else if (instance.api case RatingApi api) {
      api.bindFocusHandler(
        (score) => focusPart('radio', ratingFormValue(score)),
      );
    } else if (instance.api case SliderApi api) {
      // Pointer positions arrive in global coordinates.
      api.bindTravel(() {
        final control = renderedParts('control').firstOrNull?.element;
        final track = renderedParts('track').firstOrNull?.element ?? control;
        if (control == null || track == null) return null;
        var box = track.findRenderObject();
        if (box is! RenderBox || !box.hasSize) return null;
        if ((api.vertical ? box.size.height : box.size.width) <= 0) {
          final outer = control.findRenderObject();
          if (outer is RenderBox && outer.hasSize) box = outer;
        }
        final origin = box.localToGlobal(Offset.zero);
        return SliderTravel(
          start: api.vertical ? origin.dy : origin.dx,
          extent: api.vertical ? box.size.height : box.size.width,
          vertical: api.vertical,
          rtl: Directionality.maybeOf(control) == TextDirection.rtl,
        );
      });
      api.bindFocusHandler((index) {
        if (renderedParts('thumb-input')
            .any((p) => p.props['index'] == index)) {
          focusPart('thumb-input', index, 'index');
        } else {
          focusPart('thumb', index, 'index');
        }
      });
    } else if (instance.api case TabsApi api) {
      api.bindItemOrder(
        () => renderedParts('tab').map((part) => part.props['value'] as String),
      );
      api.bindFocusHandler((value) => focusPart('tab', value));
    } else if (instance.api case CheckApi api) {
      api.bindFocusHandler(() => focusPart('root'));
    } else if (instance.api case CollapsibleApi api) {
      api.focusRenderedTrigger = () => focusPart('trigger');
    } else if (instance.api case ToggleApi api) {
      api.focusRenderedRoot = () => focusPart('root');
      api.renderedActionDisabled = () {
        bool excluded = false;
        context.visitAncestorElements((element) {
          excluded = excludesObservedChoice(element.widget);
          return !excluded;
        });
        if (excluded) return true;
        final details = mountedChoiceDetails(
          context,
          exclude: (widget) => widget is SdkPrimitive,
        );
        return details == null || details.disabled;
      };
    }
    instance.context.addListener(refresh);
  }

  List<({String key, Element element, bool hidden})> _toggleMembers(
    ToggleGroupApi group,
  ) {
    final members = <({String key, Element element, bool hidden})>[];
    void collect(Element element, bool hidden) {
      hidden = hidden || excludesObservedChoice(element.widget);
      if (element is StatefulElement && element.state is _PrimitiveState) {
        final child = (element.state as _PrimitiveState).instance;
        if (child.api is ToggleGroupApi) return;
        if (child.api case ToggleApi toggle) {
          final options = child.context.options as ToggleOptions;
          if (options.group == group && toggle.groupValue != null) {
            members.add((
              key: toggle.groupValue!,
              element: element,
              hidden: hidden,
            ));
          }
          return;
        }
      }
      element.visitChildElements((child) => collect(child, hidden));
    }

    context.visitChildElements((child) => collect(child, false));
    return members;
  }

  static const _toolbarSlots = {'button', 'link', 'input'};

  /// The first text editor inside [part].
  EditableText? _editorIn(Element part) {
    EditableText? found;
    void collect(Element element) {
      final child = element.widget;
      if (found != null || child is SdkPrimitive) return;
      if (child is EditableText) {
        found = child;
        return;
      }
      element.visitChildElements(collect);
    }

    part.visitChildElements(collect);
    return found;
  }

  /// Authored toolbar parts and joined controls, such as toggles, in tree order.
  List<String> _toolbarOrder(ToolbarApi api) {
    final ids = <String>[];
    void collect(Element element, bool nested) {
      final child = element.widget;
      if (child is Offstage && child.offstage) return;
      if (child is JoinedToolbarMember && child.toolbar.joins(api)) {
        ids.add(child.item.value);
        return;
      }
      if (!nested &&
          child is SdkPrimitivePart &&
          _toolbarSlots.contains(child.slot) &&
          element is StatefulElement) {
        final props = (element.state as _PrimitivePartState).renderedProps;
        if (props?['id'] case final String id) ids.add(id);
      }
      // A nested primitive, such as a toggle group, can contain joined toggles.
      final inner = nested || child is SdkPrimitive;
      element.visitChildElements((next) => collect(next, inner));
    }

    context.visitChildElements((element) => collect(element, false));
    return ids;
  }

  /// Parts of [slot], or of any of [slots], in tree order.
  List<({Element element, Map<String, Object?> props})> renderedParts(
    String slot, {
    bool observed = false,
    Set<String>? slots,
  }) {
    final parts = <({Element element, Map<String, Object?> props})>[];
    void collect(Element element) {
      final child = element.widget;
      if (child is SdkPrimitive ||
          child is Offstage && child.offstage ||
          observed && excludesObservedChoice(child))
        return;
      if (child is SdkPrimitivePart &&
          (slots?.contains(child.slot) ?? child.slot == slot) &&
          element is StatefulElement) {
        final props = (element.state as _PrimitivePartState).renderedProps;
        if (props != null) parts.add((element: element, props: props));
      }
      element.visitChildElements(collect);
    }

    context.visitChildElements(collect);
    return parts;
  }

  void focusPart(
    String slot, [
    Object? key,
    String field = 'value',
    Set<String>? slots,
  ]) {
    for (final part in renderedParts(slot, slots: slots)) {
      if (key != null && part.props[field] != key) continue;
      final outside = Focus.maybeOf(part.element, createDependency: false);
      FocusNode? target;
      void collect(Element element) {
        final child = element.widget;
        if (target != null ||
            child is SdkPrimitive ||
            child is Offstage && child.offstage)
          return;
        final node = Focus.maybeOf(element, createDependency: false);
        if (node != null && node != outside && node.canRequestFocus) {
          target = node;
          return;
        }
        element.visitChildElements(collect);
      }

      part.element.visitChildElements(collect);
      if (target != null) {
        target!.requestFocus();
        return;
      }
    }
  }

  List<AgentItem> accordionChoices(AccordionApi api) {
    final result = <AgentItem>[];
    final available = api.controller.items.toSet();
    for (final part in renderedParts('trigger', observed: true)) {
      final key = part.props['value'];
      if (key is! String || !available.contains(key)) continue;
      final details = mountedChoiceDetails(
        part.element,
        exclude: (widget) => widget is SdkPrimitive,
      );
      if (details == null) continue;
      available.remove(key);
      result.add(
        AgentItem(
          key,
          details.label.isEmpty ? key : details.label,
          disabled:
              api.disabled ||
              api.controller.isDisabled(key) ||
              part.props['disabled'] == true ||
              details.disabled,
        ),
      );
    }
    return result;
  }

  void syncFieldset() {
    if (instance.api is AccordionApi ||
        instance.api is ToggleGroupApi ||
        instance.api is CollapsibleApi ||
        instance.api is ToolbarApi ||
        instance.api is CheckApi ||
        instance.api is RadioGroupApi ||
        instance.api is CheckboxGroupApi ||
        instance.api is SliderApi ||
        instance.api is RatingApi ||
        instance.api is NumberInputApi ||
        instance.api is ToggleApi) {
      instance.context.setFormDisabled(SdkFieldSet.disabledOf(context));
    }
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
    syncFieldset();
    inheritLocale();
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
      syncFieldset();
      inheritedRegistry = SdkObservationScope.of(context, placement: instance);
      bindObserver();
    } else {
      bindObserver();
      instance.context.removeListener(refresh);
      try {
        instance.updateOptions(widget.options);
        // Declarative options can replace the calendar.
        inheritLocale();
      } finally {
        instance.context.addListener(refresh);
      }
    }
  }

  /// Like SdkCalendar, a calendar without a locale follows the app's locale.
  void inheritLocale() {
    final locale = Localizations.maybeLocaleOf(context)?.toLanguageTag();
    if (instance.api case CalendarApi api) {
      api.controller.setInheritedLocale(locale);
    } else if (instance.api case SliderApi api) {
      api.inheritLocale(locale);
    } else if (instance.api case NumberInputApi api) {
      api.inheritLocale(locale);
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
      mountPart: instance.mountPart,
      ancestors: const {},
      parent: context.dependOnInheritedWidgetOfExactType<_SchemaScope>(),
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
  PrimitiveInstance<O, S, A, P>? maybeOf(
    BuildContext context, {
    bool nearest = false,
  }) {
    final instance = context
        .dependOnInheritedWidgetOfExactType<_PrimitiveScope<O, S, A, P>>()
        ?.instance;
    if (instance == null || !identical(this, instance.definition)) return null;
    if (nearest &&
        context.dependOnInheritedWidgetOfExactType<_SchemaScope>()?.mountPart !=
            instance.mountPart)
      return null;
    return instance;
  }

  PrimitiveInstance<O, S, A, P> of(BuildContext context) =>
      maybeOf(context) ??
      (throw StateError('No matching $name primitive above this part.'));
}

class _SchemaScope extends InheritedWidget {
  const _SchemaScope({
    required this.mountPart,
    required this.ancestors,
    this.parent,
    required super.child,
  });
  final MountedPrimitivePart Function(String slot) mountPart;
  final Map<String, Object?> ancestors;

  /// The part scope of the primitive that renders this one.
  final _SchemaScope? parent;
  @override
  bool updateShouldNotify(_SchemaScope old) =>
      old.mountPart != mountPart ||
      old.ancestors != ancestors ||
      old.parent != parent;
}

/// The resolved parts of [instance] that enclose [context], by slot. Parts of
/// the primitives rendered in between are skipped.
Map<String, Object?> enclosingParts(
  BuildContext context,
  PrimitiveInstance<Object?, Object?, Object?, Object?> instance,
) {
  for (
    var scope = context.dependOnInheritedWidgetOfExactType<_SchemaScope>();
    scope != null;
    scope = scope.parent
  ) {
    if (scope.mountPart == instance.mountPart) return scope.ancestors;
  }
  return const {};
}

/// Resolves this slot's attributes and inherited properties before building its
/// view. Explicit Dart properties take precedence over the attribute values.
class SdkPrimitivePart extends StatefulWidget {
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
  State<SdkPrimitivePart> createState() => _PrimitivePartState();
}

class _PrimitivePartState extends State<SdkPrimitivePart> {
  Map<String, Object?>? renderedProps;
  MountedPrimitivePart? mountedPart;
  MountedPrimitivePart Function(String)? owner;
  @override
  void dispose() {
    mountedPart?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_SchemaScope>();
    if (scope == null)
      throw StateError('A primitive part requires an SdkPrimitive host.');
    if (owner != scope.mountPart || mountedPart?.slot != widget.slot) {
      mountedPart?.dispose();
      owner = scope.mountPart;
      mountedPart = scope.mountPart(widget.slot);
    }
    final resolved = mountedPart!.update(
      widget.attributes,
      widget.properties,
      scope.ancestors,
    );
    renderedProps = resolved.own;
    return _SchemaScope(
      mountPart: scope.mountPart,
      ancestors: {...scope.ancestors, widget.slot: resolved.inherited},
      parent: scope.parent,
      child: widget.builder(resolved.own),
    );
  }
}
