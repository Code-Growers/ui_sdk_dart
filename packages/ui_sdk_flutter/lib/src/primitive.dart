import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';
import 'field.dart' show SdkFieldSet;
import 'host_privacy.dart';
import 'number_editing.dart';
import 'observation_choices.dart';
import 'popover.dart' show PopupTriggerAnchor;
import 'shortcuts.dart' show behindModal, modalIsOpening;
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
      if (a is IndexedSlot && b is IndexedSlot) {
        return a.index.compareTo(b.index);
      }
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

/// Makes the controls below it visible to agents through an
/// [ObservationRegistry].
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
      placement.surroundingRecord = SdkObservationRecord._readerOf(context);
      placement.rendered = () =>
          _ownerBuilds(context) ? WidgetsBinding.instance.endOfFrame : null;
      final disabled = SdkFieldSet.disabledOf(context);
      placement.surroundingDisabled = () => disabled;
      if (HostPrivacy.of(context) case final host?) {
        placement.surroundingSecret = () => host.observationSecret;
        placement.surroundingOffLimits = () => host.observationOffLimits;
        placement.surroundingHidden = placement.isInOffLimitsScope;
      }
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

/// Whether a widget of the app around [context] builds in the next frame, which
/// can hand over other options.
bool _ownerBuilds(BuildContext context) {
  if (!context.mounted) return false;
  var builds = false;
  context.visitAncestorElements((element) {
    builds = element.dirty && element.widget is! SdkPrimitive;
    return !builds;
  });
  return builds;
}

/// Says which record the controls inside it show, like a user's id. An undo of a
/// change then works on the control that shows the same record again, like after
/// it left the page, and never on one that shows another record.
///
/// A control whose controller the app keeps doesn't need it.
class SdkObservationRecord extends InheritedWidget {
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
    context.dependOnInheritedWidgetOfExactType<SdkObservationRecord>();
    final element = context
        .getElementForInheritedWidgetOfExactType<SdkObservationRecord>();
    return () => element?.mounted == true
        ? (element!.widget as SdkObservationRecord).id
        : null;
  }

  @override
  bool updateShouldNotify(SdkObservationRecord old) => id != old.id;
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

  /// Whether the editor of a text field holds what is private without a mark.
  /// A password stays so while its field shows it.
  bool readsSensitive() {
    final api = instance.api as TextInputApi;
    EditableText? editor;
    void collect(Element element) {
      if (editor != null || !element.mounted) return;
      final child = element.widget;
      if (child is SdkPrimitive) return;
      if (child is EditableText) {
        editor = child;
      } else {
        element.visitChildren(collect);
      }
    }

    // New options are handed over during a build, which allows only this walk.
    if (mounted) (context as Element).visitChildren(collect);
    if (editor?.obscureText == true) api.controller.notePassword();
    return api.controller.holdsPassword ||
        sensitiveAutofill(editor?.autofillHints ?? const []);
  }

  void attach() {
    instance = widget.definition.create(
      widget.options,
      observer: widget.observer,
      label: widget.observationLabel,
      secret: widget.secret,
      offLimits: widget.offLimits,
      confirm: widget.confirm,
    );
    if (instance.api is TextInputApi) {
      // A person can't write in a text input behind a modal.
      instance.surroundingInert = () => mounted && behindModal(context);
      instance.surroundingOpening = modalIsOpening;
      instance.resolveRenderedSecret = readsSensitive;
    }
    // A trigger can be in a disabled field set of its own.
    bool? triggersUsable(
      List<String> slots,
      bool Function(Map<String, Object?> props) enabled,
    ) {
      if (!mounted) return null;
      final triggers = renderedParts('', slots: slots.toSet());
      return triggers.isEmpty
          ? null
          : triggers.any(
              (part) =>
                  enabled(part.props) && !SdkFieldSet.disabledOf(part.element),
            );
    }

    if (instance.api case DialogApi api) {
      api.bindRenderedTriggers(
        (enabled) => triggersUsable(['trigger'], enabled),
      );
    } else if (instance.api case PopoverApi api) {
      api.bindRenderedTriggers(
        (enabled) => triggersUsable(['trigger'], enabled),
      );
    } else if (instance.api case MenuApi api) {
      api.bindRenderedTriggers(
        (enabled) => triggersUsable(['trigger', 'context-trigger'], enabled),
      );
    }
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
    } else if (instance.api case CheckboxGroupApi api) {
      api.renderedDisabled = () => [
        for (final entry in _checkMembers(api))
          if (!entry.hidden &&
              mountedChoiceDetails(
                    entry.element,
                    exclude: (widget) => widget is SdkPrimitive,
                  )?.disabled ==
                  true)
            entry.key,
      ];
      // Agents read the grouped checkboxes in tree order with their names.
      api.renderedItems = () sync* {
        for (final entry in _checkMembers(api)) {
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
      api.bindItemAliases(() {
        final aliases = <String, String>{};
        _toolbarOrder(api, aliases);
        return aliases;
      });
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
    } else if (instance.api case DatePickerApi api) {
      var pending = false;
      api.bindFocusHandler((_) {
        if (pending) return;
        pending = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          pending = false;
          if (mounted) {
            focusPart('day', isoDay(api.controller.calendar.focused));
          }
        });
        WidgetsBinding.instance.ensureVisualUpdate();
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
    } else if (instance.api case DialogApi api) {
      api.bindTriggerResolver((id) => partFocusNode('trigger', id, 'id'));
    } else if (instance.api case OtpInputApi api) {
      api.bindFocusHandler(() => partFocusNode('control')?.requestFocus());
    } else if (instance.api case TimelineApi api) {
      api.bindFocusHandler(
        (value) => partFocusNode('item', value)?.requestFocus(),
      );
      api.bindOrder(
        () => [
          for (final part in renderedParts('item'))
            if (part.props['value'] case final String value) value,
        ],
      );
    } else if (instance.api case ToastRegionApi api) {
      api.attach();
    } else if (instance.api case TreeApi api) {
      api.bindFocusHandler(
        (value) => partFocusNode('item', value)?.requestFocus(),
      );
    } else if (instance.api case DateInputApi api) {
      api.bindFocusHandler(
        (part) => partFocusNode('segment', part)?.requestFocus(),
      );
    } else if (instance.api case WaterfallApi api) {
      api.bindFocusHandler(
        (value, column, id) => switch (column) {
          0 => partFocusNode('row', value),
          1 => partFocusNode('row-header', value),
          2 => partFocusNode('bar', value),
          _ => partFocusNode('cell', id, 'id'),
        }?.requestFocus(),
      );
    } else if (instance.api case ListboxApi api) {
      api.bindFocusHandler(
        (value) => partFocusNode('item', value)?.requestFocus(),
      );
      api.bindOrder(
        () => [
          for (final part in renderedParts('item'))
            if (part.props['value'] case final Object value) '$value',
        ],
      );
    } else if (instance.api case InputGroupApi api) {
      api.bindFocusHandler(() => partFocusNode('group')?.requestFocus());
    } else if (instance.api case PopoverApi api) {
      // Each trigger keeps one anchor while its part stays mounted.
      final anchors = <String, _PartAnchor>{};
      api.bindTriggerResolver((id) {
        final anchor = anchors[id] ??= _PartAnchor(() {
          for (final part in renderedParts('trigger')) {
            if (part.props['id'] == id) return part.element;
          }
          return null;
        }, () => partFocusNode('trigger', id, 'id'));
        // A press resolves its trigger outside a build.
        anchor._refresh();
        return anchor.anchor;
      });
    } else if (instance.api case NumberInputApi api) {
      api.bindFocusHandler(() => focusPart('control'));
      final owner = instance.context;
      var focused = false;
      void focusChanged() {
        if (!mounted || !owner.mounted) return;
        final part = renderedParts('control').firstOrNull?.element;
        final editor = part == null ? null : _editorIn(part);
        final next = editor?.focusNode.hasFocus ?? false;
        if (focused == next) return;
        focused = next;
        if (next) removeNumberGroups(editor!.controller, api.controller);
        api.setFocused(next);
      }

      FocusManager.instance.addListener(focusChanged);
      owner.onDispose(() => FocusManager.instance.removeListener(focusChanged));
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
        // Edge-aligned thumbs travel a thumb's size less than the track.
        final thumb = api.thumbAlignment == SliderThumbAlignment.edge
            ? renderedParts('thumb').firstOrNull?.element.findRenderObject()
            : null;
        final thumbSize = thumb is RenderBox && thumb.hasSize
            ? thumb.size
            : Size.zero;
        return SliderTravel(
          start: api.vertical ? origin.dy : origin.dx,
          extent: api.vertical ? box.size.height : box.size.width,
          vertical: api.vertical,
          rtl: Directionality.maybeOf(control) == TextDirection.rtl,
          thumbExtent: api.vertical ? thumbSize.height : thumbSize.width,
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

  List<({String key, Element element, bool hidden})> _checkMembers(
    CheckboxGroupApi group,
  ) {
    final members = <({String key, Element element, bool hidden})>[];
    void collect(Element element, bool hidden) {
      hidden = hidden || excludesObservedChoice(element.widget);
      if (element is StatefulElement && element.state is _PrimitiveState) {
        final child = (element.state as _PrimitiveState).instance;
        if (child.api is CheckboxGroupApi) return;
        if (child.api case CheckApi<Object?> check) {
          if (check.group == group &&
              !check.isGroupParent &&
              check.groupValue.isNotEmpty) {
            members.add((
              key: check.groupValue,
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
  List<String> _toolbarOrder(ToolbarApi api, [Map<String, String>? aliases]) {
    final ids = <String>[];
    void collect(
      Element element,
      bool nested,
      RadioGroupApi? segments,
      String? wrapper,
    ) {
      final child = element.widget;
      if (child is Offstage && child.offstage) return;
      if (child is JoinedToolbarMember && child.toolbar.joins(api)) {
        ids.add(child.item.value);
        if (wrapper != null) {
          aliases?.putIfAbsent(wrapper, () => child.item.value);
        }
        return;
      }
      if (child is Focus && child.canRequestFocus) wrapper = null;
      if (!nested &&
          child is SdkPrimitivePart &&
          _toolbarSlots.contains(child.slot) &&
          element is StatefulElement) {
        final props = (element.state as _PrimitivePartState).renderedProps;
        if (props?['id'] case final String id) {
          ids.add(id);
          wrapper = id;
        }
      }
      if (segments != null &&
          child is SdkPrimitivePart &&
          child.slot == segments.itemSlot &&
          element is StatefulElement) {
        final props = (element.state as _PrimitivePartState).renderedProps;
        if (props?['value'] case final String value) {
          if (segments.toolbarItemId(value) case final id?) ids.add(id);
        }
      }
      if (element is StatefulElement && element.state is _PrimitiveState) {
        final inner = (element.state as _PrimitiveState).instance.api;
        segments = inner is RadioGroupApi && inner.toolbar == api
            ? inner
            : null;
      }
      // A nested primitive, such as a toggle group, can contain joined toggles.
      final inner = nested || child is SdkPrimitive;
      element.visitChildElements(
        (next) => collect(next, inner, segments, wrapper),
      );
    }

    context.visitChildElements(
      (element) => collect(element, false, null, null),
    );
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
          observed && excludesObservedChoice(child)) {
        return;
      }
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
  ]) => partFocusNode(slot, key, field, slots)?.requestFocus();

  /// The first focusable node inside the rendered part with [key].
  FocusNode? partFocusNode(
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
            child is Offstage && child.offstage) {
          return;
        }
        final node = Focus.maybeOf(element, createDependency: false);
        if (node != null && node != outside && node.canRequestFocus) {
          target = node;
          return;
        }
        element.visitChildElements(collect);
      }

      part.element.visitChildElements(collect);
      if (target != null) return target;
    }
    return null;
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

  void syncFieldset() =>
      instance.context.setFormDisabled(SdkFieldSet.disabledOf(context));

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
  Widget build(BuildContext context) {
    if (instance.api is TextInputApi) {
      final current = instance;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(instance, current)) readsSensitive();
      });
    }
    return _PrimitiveScope<O, S, A, P>(
      instance: instance,
      child: _SchemaScope(
        mountPart: instance.mountPart,
        ancestors: const {},
        parent: context.dependOnInheritedWidgetOfExactType<_SchemaScope>(),
        child: switch (instance.api) {
          final FieldSetApi api => SdkFieldSet.scope(
            disabled: api.disabled,
            child: widget.builder(instance),
          ),
          final ResizableApi api => _ResizableHost(
            api: api,
            parts: renderedParts,
            child: widget.builder(instance),
          ),
          final ScrollAreaApi api => _ScrollAreaHost(
            api: api,
            child: widget.builder(instance),
          ),
          final CarouselApi api => _CarouselHost(
            api: api,
            child: widget.builder(instance),
          ),
          _ => widget.builder(instance),
        },
      ),
    );
  }
}

/// Orders an authored resizable group's panels as rendered and measures the
/// space they share after each build.
class _ResizableHost extends StatefulWidget {
  const _ResizableHost({
    required this.api,
    required this.parts,
    required this.child,
  });
  final ResizableApi api;
  final List<({Element element, Map<String, Object?> props})> Function(
    String slot,
  )
  parts;
  final Widget child;
  @override
  State<_ResizableHost> createState() => _ResizableHostState();
}

class _ResizableHostState extends State<_ResizableHost> {
  @override
  void initState() {
    super.initState();
    widget.api.bindOrder(
      () => [
        for (final part in widget.parts('panel'))
          if (part.props['id'] case final String id) id,
      ],
    );
    widget.api.bindSpace(space);
  }

  ({double space, double rem})? space() {
    final controller = widget.api.controller;
    if (!mounted || controller == null) return null;
    double along(Element element) {
      final box = element.renderObject;
      if (box is! RenderBox || !box.hasSize) return 0;
      return controller.vertical ? box.size.height : box.size.width;
    }

    final root = widget.parts('root').firstOrNull;
    if (root == null) return null;
    final handles = widget
        .parts('handle')
        .fold(0.0, (sum, part) => sum + along(part.element));
    return (space: along(root.element) - handles, rem: 16);
  }

  void measure() {
    if (space() case final s?) widget.api.controller?.measure(s.space);
  }

  @override
  void dispose() {
    widget.api.bindSpace(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.api.syncPanels();
      measure();
    });
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback((_) => measure());
        return false;
      },
      child: SizeChangedLayoutNotifier(child: widget.child),
    );
  }
}

/// Connects the outermost scrollables in an authored scroll area to its
/// controller, one for each axis.
/// Scrolls an authored carousel's viewport to its page, follows pages the
/// user scrolls to and pauses autoplay while a mouse hovers it.
class _CarouselHost extends StatefulWidget {
  const _CarouselHost({required this.api, required this.child});
  final CarouselApi api;
  final Widget child;
  @override
  State<_CarouselHost> createState() => _CarouselHostState();
}

class _CarouselHostState extends State<_CarouselHost> {
  ScrollPosition? position;
  int? shown;
  bool moving = false;
  late CarouselController controller;

  @override
  void initState() {
    super.initState();
    controller = widget.api.controller..addListener(changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.api.attach(
        reducedMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
      );
    });
  }

  @override
  void didUpdateWidget(_CarouselHost old) {
    super.didUpdateWidget(old);
    if (!identical(widget.api.controller, controller)) {
      controller.removeListener(changed);
      controller = widget.api.controller..addListener(changed);
    }
  }

  @override
  void dispose() {
    controller.removeListener(changed);
    super.dispose();
  }

  void changed() {
    if (shown == controller.page) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => show(animate: true))
      ..scheduleFrame();
  }

  Future<void> show({required bool animate}) async {
    final p = position;
    if (!mounted ||
        p == null ||
        !p.hasViewportDimension ||
        controller.disabled) {
      return;
    }
    shown = controller.page;
    final to = (controller.page * p.viewportDimension).clamp(
      p.minScrollExtent,
      p.maxScrollExtent,
    );
    if ((p.pixels - to).abs() < .5) return;
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!animate || reduced) {
      p.jumpTo(to);
      return;
    }
    moving = true;
    try {
      await p.animateTo(
        to,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    } finally {
      moving = false;
    }
  }

  bool report(Notification notification) {
    final BuildContext? source;
    switch (notification) {
      case ScrollNotification n when n.depth == 0:
        source = n.context;
      case ScrollMetricsNotification n when n.depth == 0:
        source = n.context;
      default:
        return false;
    }
    if (source != null) {
      final found = Scrollable.maybeOf(source)?.position;
      if (found != null && found != position) {
        position = found;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => show(animate: false),
        );
      }
    }
    if (notification is ScrollEndNotification && !moving) {
      final m = notification.metrics;
      if (m.viewportDimension <= 0) return false;
      // Pages the user scrolled to become the current page.
      final page = controller.nearestPage(
        m.pixels - m.minScrollExtent,
        m.viewportDimension,
        interrupted: true,
      );
      shown = page;
      if (page != controller.page) {
        controller.go(page, reason: CarouselReason.scroll);
      }
    }
    return false;
  }

  /// Finds the authored viewport before it has scrolled.
  void locate() {
    if (!mounted || position != null) return;
    ScrollableState? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is StatefulElement && element.state is ScrollableState) {
        found = element.state as ScrollableState;
        return;
      }
      element.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
    if (found case final scrollable?) {
      position = scrollable.position;
      show(animate: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (position == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => locate());
    }
    return MouseRegion(
      onEnter: (_) => controller.pause(CarouselPause.hover, true),
      onExit: (_) => controller.pause(CarouselPause.hover, false),
      child: NotificationListener<Notification>(
        onNotification: report,
        child: widget.child,
      ),
    );
  }
}

class _ScrollAreaHost extends StatefulWidget {
  const _ScrollAreaHost({required this.api, required this.child});
  final ScrollAreaApi api;
  final Widget child;
  @override
  State<_ScrollAreaHost> createState() => _ScrollAreaHostState();
}

class _ScrollAreaHostState extends State<_ScrollAreaHost> {
  final positions = <ScrollAreaAxis, ScrollPosition>{};
  final metrics = <ScrollAreaAxis, ScrollAreaMetrics>{};

  void move(ScrollAreaAxis axis, double offset) =>
      positions[axis]?.jumpTo(offset);
  void animate(ScrollAreaAxis axis, double offset) =>
      positions[axis]?.animateTo(
        offset,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );

  @override
  void initState() {
    super.initState();
    widget.api.attach(move, animate: animate);
  }

  @override
  void didUpdateWidget(_ScrollAreaHost old) {
    super.didUpdateWidget(old);
    if (old.api != widget.api) widget.api.attach(move, animate: animate);
  }

  bool report(Notification notification) {
    final ScrollMetrics m;
    final BuildContext? source;
    final bool scrolled;
    switch (notification) {
      case ScrollMetricsNotification n when n.depth == 0:
        (m, source, scrolled) = (n.metrics, n.context, false);
      case ScrollUpdateNotification n when n.depth == 0:
        (m, source, scrolled) = (n.metrics, n.context, true);
      default:
        return false;
    }
    if (source == null || !m.hasContentDimensions || !m.hasPixels) {
      return false;
    }
    final axis = m.axis == Axis.horizontal
        ? ScrollAreaAxis.x
        : ScrollAreaAxis.y;
    if (Scrollable.maybeOf(source)?.position case final position?) {
      positions[axis] = position;
    }
    metrics[axis] = ScrollAreaMetrics(
      offset: m.pixels - m.minScrollExtent,
      viewport: m.viewportDimension,
      content: m.maxScrollExtent - m.minScrollExtent + m.viewportDimension,
    );
    const none = ScrollAreaMetrics();
    widget.api.controller.measure(
      metrics[ScrollAreaAxis.x] ?? none,
      metrics[ScrollAreaAxis.y] ?? none,
      scrolled: scrolled,
    );
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<Notification>(
    onNotification: report,
    child: widget.child,
  );
}

/// A popup anchor for a trigger part. Parts are read outside builds, so a
/// popup laid out during a build uses the trigger found last.
class _PartAnchor {
  _PartAnchor(this._find, this._focus);
  final Element? Function() _find;
  final FocusNode? Function() _focus;
  Element? _element;
  FocusNode? _node;

  void _refresh() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      return;
    }
    _element = _find();
    _node = _focus();
  }

  late final anchor = PopupTriggerAnchor(
    context: () {
      _refresh();
      return _element?.mounted == true ? _element : null;
    },
    focus: () {
      _refresh();
      return _node;
    },
  );
}

/// Provides the nearest [definition] instance and its part registration to
/// [child] when it is built in another subtree, such as an overlay route.
Widget carryPrimitiveScope<O, S, A, P>(
  BuildContext context,
  PrimitiveDefinition<O, S, A, P> definition,
  Widget child,
) {
  final scope = context
      .getInheritedWidgetOfExactType<_PrimitiveScope<O, S, A, P>>();
  if (scope == null || !identical(scope.instance.definition, definition)) {
    return child;
  }
  final parts = context.getInheritedWidgetOfExactType<_SchemaScope>();
  return ControllerView(
    controller: scope.instance.context,
    builder: () => _PrimitiveScope<O, S, A, P>(
      instance: scope.instance,
      child: parts == null
          ? child
          : _SchemaScope(
              mountPart: parts.mountPart,
              ancestors: parts.ancestors,
              parent: parts.parent,
              child: child,
            ),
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
            instance.mountPart) {
      return null;
    }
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
    if (scope == null) {
      throw StateError('A primitive part requires an SdkPrimitive host.');
    }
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
