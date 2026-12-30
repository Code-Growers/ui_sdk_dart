import 'dart:async';

import 'package:jaspr/jaspr.dart';

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

import 'accordion_observation.dart';
import 'list_option_reveal.dart';
import 'dev_events.dart';
import 'dialog_layer.dart' show DialogLayer;
import 'dom_part.dart';
import 'hidden_options.dart';
import 'shortcuts.dart' show appleShortcuts, shortcutPress;
import 'resizable.dart' show browserResizableStorage;
import 'textarea_size.dart' show MeasuredTextarea;
import 'text_input.dart' show readBackDefault;
import 'fieldset_state.dart'
    show ancestorFieldsets, disabledByFieldset, lockedByFieldset;
import 'dom_tree.dart'
    show
        DomObservationPosition,
        composedClosest,
        composedParent,
        deepFocusedElement,
        hasTreeFocus,
        pageLocale;
import 'host_privacy.dart';
import 'input_event.dart' show isComposingInput, isKeyEvent;
import 'field.dart' show fieldReaches;
import 'number_form_events.dart';
import 'observation_names.dart'
    show
        agentChoiceConfirm,
        agentConfirm,
        agentMarkWarning,
        checkAgentMarks,
        disabledObservationChoice,
        visibleObservationChoice,
        nativeAccessibleName,
        nativeObservationRow,
        nativeObservationSections,
        observationOffLimits,
        observationSecret,
        primitiveObservationName,
        privateElements,
        sensitiveObservationInput;

part 'primitive_elements.dart';

// Whether an element shows, as far as the browser can tell, and isn't hidden
// from screen readers, like a decorative avatar. A popup animating out is
// already closed. An element with `display: contents` has no box of its own,
// so its children say.
bool _shownOnPage(web.HTMLElement node) {
  if (!node.isConnected) return true;
  if (composedClosest(node, '[aria-hidden=true], [data-ending-style]') !=
      null) {
    return false;
  }
  if (web.window.getComputedStyle(node).display == 'contents') {
    var children = false;
    for (
      var child = node.firstElementChild;
      child != null;
      child = child.nextElementSibling
    ) {
      if (!child.isA<web.HTMLElement>()) continue;
      children = true;
      if (_shownOnPage(child as web.HTMLElement)) return true;
    }
    return !children;
  }
  return node.checkVisibility(
    web.CheckVisibilityOptions(
      visibilityProperty: true,
      checkVisibilityCSS: true,
    ),
  );
}

// Whether the page takes no input from an element. One with
// `display: contents` has no box of its own, so its parts say. One that only
// shows the value says only when there is no other. Its other children, like a
// label beside inert controls, don't.
bool _inertOnPage(web.HTMLElement node) {
  if (!node.isConnected) return false;
  if (composedClosest(node, '[inert]') != null) return true;
  if (web.window.getComputedStyle(node).display != 'contents') return false;
  final parts = node.querySelectorAll(
    'a[href],button,input,select,textarea,[role],[tabindex],[data-slot]',
  );
  bool? controls, values;
  for (var i = 0; i < parts.length; i++) {
    final part = parts.item(i) as web.Element;
    if (part.getClientRects().length == 0) continue;
    final inert = part.closest('[inert]') != null;
    if (part.matches('output,[role=status]')) {
      values = inert && values != false;
    } else if (inert) {
      controls = true;
    } else {
      return false;
    }
  }
  return controls ?? values ?? false;
}

/// Stops an agent's step on a text input that a modal dialog covers, also
/// while a person decides on it.
void stopBehindModal(
  ObservationPlacement placement,
  web.Element? Function() input,
) {
  final inert = placement.surroundingInert;
  placement.surroundingInert = () {
    if (inert?.call() == true) return true;
    final node = input();
    return node != null && DialogLayer.covers(node);
  };
}

/// The elements [element] renders itself: one, or each of a fragment's.
List<web.Element> _renderedElements(Element element) {
  final found = <web.Element>[];
  void collect(Element child) {
    if (!child.mounted) return;
    if (child is RenderObjectElement && child.component is DomComponent) {
      final node = child.renderObject.node;
      if (node != null && node.isA<web.Element>()) {
        found.add(node as web.Element);
        return;
      }
    }
    child.visitChildElements(collect);
  }

  collect(element);
  return found;
}

/// The element that carries the marks for a component that renders [node].
/// One without an element of its own, like a fragment, has the marks on its
/// first element, or on what is around the place it renders.
web.Element? _markedPlace(Element context, web.Node? node) {
  if (node != null && node.isA<web.Element>()) return node as web.Element;
  if (_renderedElements(context).firstOrNull case final first?) return first;
  web.Element? around;
  context.visitAncestorElements((element) {
    if (element is RenderObjectElement) {
      final parent = element.renderObject.node;
      if (parent != null && parent.isA<web.Element>()) {
        around = parent as web.Element;
      }
    }
    return around == null;
  });
  return around;
}

class SdkObservationScope extends InheritedComponent {
  const SdkObservationScope({
    super.key,
    required this.registry,
    required super.child,
  });
  final ObservationRegistry registry;
  @override
  bool updateShouldNotify(SdkObservationScope old) => old.registry != registry;

  /// [attributes] are those a component puts on a part of its own, like its
  /// trigger. A `data-agent-confirm` in them covers the whole component.
  static ObservationRegistry? of(
    BuildContext context, {
    ObservationPlacement? placement,
    web.Node? Function()? anchor,
    Map<String, String> attributes = const {},
  }) {
    placement?.surroundingRecord = SdkObservationRecord._readerOf(context);
    if (kIsWeb && placement != null && context is Element) {
      // Its parts render in microtasks.
      placement.rendered = () => Future<void>.delayed(Duration.zero);
      web.Node? node() =>
          anchor == null ? context.slot.target?.renderObject.node : anchor();
      placement.resolvePosition = () => DomObservationPosition.of(node());
      web.HTMLElement? root() {
        final element = node();
        return element != null && element.isA<web.HTMLElement>()
            ? element as web.HTMLElement
            : null;
      }

      // An anchor that isn't on the page yet has no marks to read.
      web.Element? marked() {
        final own = node();
        if (anchor != null && own == null || !context.mounted) {
          return own != null && own.isA<web.Element>()
              ? own as web.Element
              : null;
        }
        return _markedPlace(context, own);
      }

      final host = HostPrivacy.of(context);
      // During its first build it renders nothing yet, though what is around it
      // is on the page already.
      bool built() {
        if (!context.mounted) return true;
        var rendered = false;
        context.visitChildElements((_) => rendered = true);
        return rendered;
      }

      placement.isPlaced = () => built() && marked()?.isConnected == true;
      placement.surroundingSections = () => nativeObservationSections(root());
      placement.surroundingRow = () => nativeObservationRow(root());
      placement.surroundingSecret = () {
        if (host?.observationSecret == true) return true;
        final node = marked();
        return node != null && observationSecret(node);
      };
      placement.surroundingOffLimits = () =>
          host?.observationOffLimits == true || observationOffLimits(marked());
      placement.surroundingDisabled = () {
        final node = marked();
        return node != null && lockedByFieldset(node);
      };
      placement.surroundingConfirm = () =>
          attributes['data-agent-confirm'] ?? agentConfirm(root());
      placement.surroundingHidden = () {
        final node = root();
        checkAgentMarks(node, agentMarkWarning);
        return placement.isInOffLimitsScope() ||
            node != null && !_shownOnPage(node);
      };
      // Inert content takes nothing from a person, like the page behind a
      // modal dialog, so it takes nothing from an agent.
      placement.surroundingInert = () {
        final node = root();
        return node != null &&
            (DialogLayer.onlyNames(node) || _inertOnPage(node));
      };
    }
    return context
        .dependOnInheritedComponentOfExactType<SdkObservationScope>()
        ?.registry;
  }
}

/// Says which record the controls inside it show, like a user's id. An undo of a
/// change then works on the control that shows the same record again, like after
/// it left the page, and never on one that shows another record.
///
/// A control whose controller the app keeps doesn't need it. For the native
/// controls of an [SdkDomObservation], put the id in `data-agent-record` on an
/// element around them.
class SdkObservationRecord extends InheritedComponent {
  const SdkObservationRecord({
    super.key,
    required this.id,
    required super.child,
  });

  /// Compared with `==`.
  final Object id;

  /// Reads the record around [context], which can change before what is inside
  /// it builds again.
  static Object? Function() _readerOf(BuildContext context) {
    context.dependOnInheritedComponentOfExactType<SdkObservationRecord>();
    final element = context
        .getElementForInheritedComponentOfExactType<SdkObservationRecord>();
    return () => element?.mounted == true
        ? (element!.component as SdkObservationRecord).id
        : null;
  }

  @override
  bool updateShouldNotify(SdkObservationRecord old) => id != old.id;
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
  void Function()? syncRenderedRoot;

  /// The elements it keeps from agents without a mark on the page, so a row
  /// around it doesn't read them. How a text field shows isn't what it holds.
  Iterable<web.Element> keptElements() => mounted && _keepsElements
      ? _renderedElements(context as Element)
      : const [];
  bool get _keepsElements =>
      component.offLimits ||
      component.secret ||
      // The autofill hint of a select's part makes it private.
      instance.api is SelectApi &&
          instance.resolveRenderedSecret?.call() == true ||
      instance.api is! TextInputApi &&
          component.definition.secretOptions?.call(component.options) == true;

  /// Whether a mark is on the part that stands for the whole primitive, which
  /// can sit inside others it renders.
  bool _rootIs(bool Function(web.Element? element) marked) {
    final slot = switch (instance.api) {
      RadioGroupApi api => api.groupSlot,
      ToggleGroupApi _ || CheckboxGroupApi _ || InputGroupApi _ => 'group',
      FieldSetApi _ => 'set',
      _ when identical(instance.definition, fieldGroupPrimitive) => 'group',
      _ => 'root',
    };
    if (!mounted) return false;
    // Without a mark or a portal inside, there is none to find on it.
    final rendered = _renderedElements(context as Element);
    if (!rendered.any(
      (element) =>
          element.matches(_innerMarks) ||
          element.querySelector(_innerMarks) != null,
    )) {
      return false;
    }
    final root = elements(instance.context, slot).firstOrNull?.el;
    return root != null && marked(root);
  }

  static const _innerMarks =
      '[data-agent-secret], [data-agent-hidden], [data-portal-source]';

  void attach() {
    instance = component.definition.create(
      component.options,
      observer: component.observer,
      label: component.observationLabel,
      secret: component.secret,
      offLimits: component.offLimits,
      confirm: component.confirm,
    );
    if (kIsWeb) {
      instance.resolveRenderedLabel = renderedLabel;
      instance.resolveRenderedSecret = () => _rootIs(observationSecret);
      instance.resolveRenderedOffLimits = () => _rootIs(observationOffLimits);
      _elementReaders[instance.context] = _elements;
      if (instance.api case AccordionApi api) {
        _bindAccordion(api);
      } else if (instance.api case ToggleGroupApi api) {
        _bindToggleGroup(api);
      } else if (instance.api case ToolbarApi api) {
        _bindToolbar(api);
      } else if (instance.api case CalendarApi api) {
        _bindCalendar(api);
      } else if (instance.api case DatePickerApi api) {
        _bindCalendarFocus(api.bindFocusHandler, () => api.controller.calendar);
      } else if (instance.api case CheckApi api) {
        _bindCheck(api);
      } else if (instance.api case DialogApi api) {
        _bindDialog(api);
      } else if (instance.api case PopoverApi api) {
        _bindPopover(api);
      } else if (instance.api case TextInputApi api) {
        _bindTextInput(api);
      } else if (instance.api case FieldApi api) {
        _bindField(api);
      } else if (instance.api case FieldSetApi _) {
        _bindRenderedRoot(slot: 'set');
      } else if (instance.api case LabelApi api) {
        api.bindFocusHandler(
          (id) =>
              (web.document.getElementById(id) as web.HTMLElement?)?.focus(),
        );
      } else if (instance.api case InputGroupApi api) {
        final owner = instance.context;
        api.bindFocusHandler(
          () => (elements(owner, 'group').firstOrNull?.el.querySelector(
            'input:not([type=hidden]),textarea',
          ) as web.HTMLElement?)?.focus(),
        );
        _bindRenderedRoot(slot: 'group');
      } else if (instance.api case PrimitiveContext<void, void> _
          when identical(instance.definition, fieldGroupPrimitive)) {
        _bindRenderedRoot(slot: 'group');
      } else if (instance.api case AvatarApi api) {
        _bindAvatar(api);
      } else if (instance.api case ButtonApi _) {
        _bindRenderedRoot();
      } else if (instance.api case OtpInputApi api) {
        _bindOtpInput(api);
      } else if (instance.api case ScrollAreaApi api) {
        _bindScrollArea(api);
      } else if (instance.api case TimelineApi api) {
        final owner = instance.context;
        api.bindFocusHandler(
          (value) => elements(
            owner,
            'item',
          ).where((part) => part.key == value).firstOrNull?.el.focus(),
        );
        api.bindOrder(
          () => [for (final part in elements(owner, 'item')) part.key],
        );
        _bindRenderedRoot();
      } else if (instance.api case ResizableApi api) {
        _bindResizable(api);
      } else if (instance.api case ToastRegionApi api) {
        _bindToastRegion(api);
      } else if (instance.api case TreeApi api) {
        api.bindFocusHandler(
          (value) => (web.document.getElementById(
            api.itemId(value),
          ) as web.HTMLElement?)?.focus(),
        );
        _bindItemMarks('item', api.itemId);
        _bindUnseenMarks(
          ['item'],
          id: api.itemId,
          needed: (value) => [if (api.controller.containsItem(value)) value],
          show: (rows) {
            final tree = api.controller, before = tree.expanded;
            final open = {
              ...before,
              for (final row in rows) ...tree.ancestorsOf(row),
            };
            return tree.setExpanded(open)
                ? () => tree.setExpanded(before)
                : null;
          },
        );
      } else if (instance.api case SelectApi api) {
        _bindUnseenMarks(
          ['item'],
          id: api.optionId,
          needed: (value) => [
            for (final option in api.controller.formOptions)
              if (option.value == value) value,
          ],
          show: (_) {
            if (api.controller.isOpen) return null;
            api.controller.open();
            return api.controller.dismiss;
          },
        );
      } else if (instance.api case ComboboxApi api) {
        _bindSuggestionMarks(() => api.controller, api.optionId);
      } else if (instance.api case AutocompleteApi api) {
        _bindSuggestionMarks(() => api.controller, api.optionId);
      } else if (instance.api case MenuApi api) {
        api.bindRenderedTriggers(
          (enabled) => _triggersUsable(['trigger', 'context-trigger'], enabled),
        );
        _bindUnseenMarks(
          ['item', 'checkbox-item', 'radio-item'],
          id: api.itemId,
          needed: (value) => [
            for (final entry in api.controller.agentPressed(value))
              if (entry.kind != MenuEntryKind.group) entry.id,
          ],
          show: (_) => !api.controller.open && api.setOpen(true)
              ? () => api.setOpen(false)
              : null,
        );
      } else if (instance.api case TriggerMenuApi api) {
        _bindUnseenMarks(
          ['item'],
          id: api.optionId,
          needed: (value) => [
            if (api.controller.items.any((item) => item.value == value)) value,
          ],
        );
        _bindCommandMarks(api);
      } else if (instance.api case DateInputApi api) {
        api.bindFocusHandler(
          (part) => (web.document.getElementById(
            api.segmentId(part),
          ) as web.HTMLElement?)?.focus(),
        );
        // A date input without a locale orders its segments in the page's.
        final owner = instance.context;
        void inheritLocale() => context.binding.addPostFrameCallback(() {
          final root = web.document.getElementById(api.id);
          if (mounted && owner.mounted && root != null) {
            api.inheritLocale(pageLocale(root));
          }
        });
        inheritLocale();
        owner.onOptions((_) => inheritLocale());
      } else if (instance.api case WaterfallApi api) {
        api.bindFocusHandler(
          (_, _, id) =>
              (web.document.getElementById(id) as web.HTMLElement?)?.focus(),
        );
      } else if (instance.api case CarouselApi api) {
        _bindCarousel(api);
      } else if (instance.api case ListboxApi api) {
        _bindListbox(api);
      } else if (instance.api case NumberInputApi api) {
        _bindNumberInput(api);
      } else if (instance.api case RatingApi api) {
        _bindRating(api);
      } else if (instance.api case SliderApi api) {
        _bindSlider(api);
      } else if (instance.api case TabsApi api) {
        _bindTabs(api);
      } else if (instance.api case StepperApi api) {
        _bindStepper(api);
      } else if (instance.api case CheckboxGroupApi api) {
        _bindCheckboxGroup(api);
      } else if (instance.api case RadioGroupApi api) {
        _bindRadioGroup(api);
      } else if (instance.api case CollapsibleApi api) {
        final owner = instance.context;
        api.focusRenderedTrigger = () =>
            elements(owner, 'trigger').firstOrNull?.el.focus();
        _bindRenderedRoot();
      } else if (instance.api case ToggleApi api) {
        final owner = instance.context;
        web.HTMLElement? renderedRoot() {
          final node =
              elements(owner, 'root').firstOrNull?.el ??
              (context as Element).slot.target?.renderObject.node;
          return node != null && node.isConnected && node.isA<web.HTMLElement>()
              ? node as web.HTMLElement
              : null;
        }

        api.focusRenderedRoot = () => renderedRoot()?.focus();
        api.renderedActionDisabled = () {
          final node = renderedRoot();
          return node == null ||
              !visibleObservationChoice(node) ||
              disabledObservationChoice(node) ||
              node.hasAttribute('data-disabled');
        };
        _bindRenderedRoot();
      }
      // A disabled fieldset reaches the others too.
      if (syncRenderedRoot == null) _bindSurroundingFieldset();
    }
    if (context.binding.isClient) {
      instance.context.addListener(refresh);
    } else {
      // A server request renders once, then releases controller and part bindings.
      final current = instance;
      context.binding.addPostFrameCallback(
        () => scheduleMicrotask(current.dispose),
      );
    }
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

  ObservationRegistry? observationScope() {
    final registry = SdkObservationScope.of(context, placement: instance);
    if (kIsWeb && instance.api is TextInputApi) {
      final owner = instance.context;
      final slot = (instance.api as TextInputApi).password ? 'control' : 'root';
      stopBehindModal(instance, () => elements(owner, slot).firstOrNull?.el);
    }
    return registry;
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
    inheritedRegistry = observationScope();
    bindObserver();
  }

  void detach() {
    syncRenderedRoot = null;
    if (kIsWeb) _elementReaders[instance.context] = null;
    instance.context.removeListener(refresh);
    instance.dispose();
  }

  void refresh() => setState(() {});
  @override
  void initState() {
    super.initState();
    installDevEventChecks();
    attach();
    if (kIsWeb) privateElements.add(keptElements);
  }

  @override
  void didUpdateComponent(SdkPrimitive<O, S, A, P> old) {
    super.didUpdateComponent(old);
    if (old.definition != component.definition) {
      detach();
      attach();
      inheritedRegistry = observationScope();
      bindObserver();
    } else {
      bindObserver();
      instance.context.removeListener(refresh);
      try {
        instance.updateOptions(component.options);
      } finally {
        if (context.binding.isClient) instance.context.addListener(refresh);
      }
    }
  }

  @override
  void dispose() {
    privateElements.remove(keptElements);
    detach();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    if (syncRenderedRoot case final sync?) {
      context.binding.addPostFrameCallback(sync);
    }
    return _PrimitiveScope<O, S, A, P>(
      instance: instance,
      child: _SchemaScope(
        mountPart: instance.mountPart,
        ancestors: const {},
        parent: context.dependOnInheritedComponentOfExactType<_SchemaScope>(),
        child: component.builder(instance),
      ),
    );
  }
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
  PrimitiveInstance<O, S, A, P>? maybeOf(
    BuildContext context, {
    bool nearest = false,
  }) {
    final instance = context
        .dependOnInheritedComponentOfExactType<_PrimitiveScope<O, S, A, P>>()
        ?.instance;
    if (instance == null || !identical(this, instance.definition)) return null;
    if (nearest &&
        context
                .dependOnInheritedComponentOfExactType<_SchemaScope>()
                ?.mountPart !=
            instance.mountPart) {
      return null;
    }
    return instance;
  }

  PrimitiveInstance<O, S, A, P> of(BuildContext context) =>
      maybeOf(context) ??
      (throw StateError('No matching $name primitive above this part.'));
}

class _SchemaScope extends InheritedComponent {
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
    var scope = context.dependOnInheritedComponentOfExactType<_SchemaScope>();
    scope != null;
    scope = scope.parent
  ) {
    if (scope.mountPart == instance.mountPart) return scope.ancestors;
  }
  return const {};
}

/// Resolves this slot's attributes and inherited properties before building its
/// view. Explicit Dart properties take precedence over the attribute values.
class SdkPrimitivePart extends StatefulComponent {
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
  State<SdkPrimitivePart> createState() => _PrimitivePartState();
}

class _PrimitivePartState extends State<SdkPrimitivePart> {
  // A field part outside any field is plain: no field disables, requires or
  // invalidates it, and an error shows only when its `match` is true (or
  // `visible` forces it), as upstream's adapters render it.
  Component _fieldOutside(FieldOutsideSlot slot) {
    final given = {...component.attributes, ...component.properties};
    final match = given['match'];
    final visible = given['visible'];
    final shown = fieldOutsideErrorShown(
      FieldPartProps(
        visible: visible is bool
            ? visible
            : match == true || match == '' || match == 'true',
      ),
    );
    if (slot == FieldOutsideSlot.error && !shown) {
      return const Component.empty();
    }
    final state = fieldOutsideState;
    return FieldOutsideScope(
      slot: slot,
      child: component.builder({
        'disabled': state.disabled,
        'required': state.required,
        'focused': state.focused,
        'invalid': state.invalid,
        'valid': state.valid,
        'message': state.message,
        if (slot == FieldOutsideSlot.error) 'visible': shown,
        'outside': true,
      }),
    );
  }

  PrimitivePartProps? renderedProps;
  MountedPrimitivePart? mountedPart;
  MountedPrimitivePart Function(String)? owner;
  @override
  void dispose() {
    mountedPart?.dispose();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final scope = context.dependOnInheritedComponentOfExactType<_SchemaScope>();
    if (scope == null) {
      final outside = FieldOutsideSlot.values
          .where((s) => s.name == component.slot)
          .firstOrNull;
      if (outside != null) return _fieldOutside(outside);
      throw StateError('A primitive part requires an SdkPrimitive host.');
    }
    if (owner != scope.mountPart || mountedPart?.slot != component.slot) {
      mountedPart?.dispose();
      owner = scope.mountPart;
      mountedPart = scope.mountPart(component.slot);
    }
    final resolved = renderedProps = mountedPart!.update(
      component.attributes,
      component.properties,
      scope.ancestors,
    );
    return _SchemaScope(
      mountPart: scope.mountPart,
      ancestors: {...scope.ancestors, component.slot: resolved.inherited},
      parent: scope.parent,
      child: component.builder(resolved.own),
    );
  }
}
