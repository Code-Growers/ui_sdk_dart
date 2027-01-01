// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'client_render.dart';
import 'pointer_position.dart';
import 'popup_return_focus.dart';
import 'popup_focus_target.dart';
import 'select_scroll_arrow.dart';
import 'part_styles.dart';
import 'dom_observation.dart' show nativeObservationSections, privateElements;
import 'item_marks.dart';
import 'dialog_layer.dart';
import 'dom_tree.dart'
    show canUsePopupTrigger, elementInTree, pageLocale, typeaheadLabel;
import 'hidden_options.dart';
import 'input_event.dart';
import 'input_source.dart';
import 'list_results_status.dart';
import 'option_groups.dart';
import 'choice_popup.dart';
import 'primitive.dart';
import 'shortcuts.dart' show appleShortcuts;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

class SdkSelect extends StatefulComponent {
  const SdkSelect({
    required this.id,
    this.container,
    this.onOpenChangeComplete,
    required this.label,
    this.presentation = PopupPresentation.popover,
    this.modality,
    this.side = PopupSide.bottom,
    this.gap = 4,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.anchorElement,
    this.align = PopupAlign.start,
    this.arrow,
    this.scrollUpArrow,
    this.scrollDownArrow,
    this.arrowPadding = 6,
    this.keepMounted = false,
    this.alignItemWithTrigger = false,
    this.header,
    this.empty,
    this.optionBuilder,
    this.maxLabels,
    this.getMoreLabel,
    this.formatList,
    this.clearLabel,
    this.keepClearMounted = false,
    this.virtualFocus = true,
    this.initialFocus = PopoverFocus.auto,
    this.initialFocusSelector,
    this.initialFocusTarget,
    this.finalFocusSelector,
    this.finalFocusTarget,
    this.returnFocus = true,
    required this.placeholder,
    required this.controller,
    this.observe = true,
    this.onChanged,
    this.name,
    this.form,
    this.autocomplete,
    this.searchLabel,
    this.loadingLabel = 'Loading',
    this.errorLabel = 'Unable to load results',
    this.announcement,
    this.triggerLabel,
    super.key,
  });
  final String loadingLabel, errorLabel;

  /// An `aria-label` for the trigger. With an empty [label], no label element
  /// renders and the trigger's own name, from this or a `<label for>` that
  /// points at `<id>-trigger`, names the open list.
  final String? triggerLabel;
  final String? Function(ListResultsAnnouncement)? announcement;
  final String? container;
  final void Function(bool)? onOpenChangeComplete;
  final PopupPresentation presentation;
  final PopupModality? modality;
  final PopupSide side;
  final double gap, alignOffset, collisionPadding, arrowPadding;
  final bool keepMounted, alignItemWithTrigger, keepClearMounted;

  /// Keep focus on the trigger, or move it to the active option when open.
  /// Searchable selects always keep focus on their search input.
  final bool virtualFocus;
  final PopoverFocus initialFocus;
  final String? initialFocusSelector, finalFocusSelector;
  final PopupFocusTarget? initialFocusTarget, finalFocusTarget;
  final bool returnFocus;
  final int? maxLabels;
  final String? clearLabel;
  final String Function(int remaining)? getMoreLabel;
  final String Function(List<String> labels)? formatList;
  final Component? arrow, header, empty, scrollUpArrow, scrollDownArrow;
  final Component Function(SelectOption option, bool active, bool selected)?
  optionBuilder;
  final web.HTMLElement? Function()? anchorElement;
  final PopupAlign align;
  final String id, label, placeholder;
  final String? name, form, autocomplete, searchLabel;

  /// Registers the select for agent observation. A typed primitive that
  /// hosts the select observes it instead.
  final bool observe;
  final SelectController controller;
  final void Function(String)? onChanged;
  @override
  State<SdkSelect> createState() => _SelectState();
}

class _SelectState extends State<SdkSelect> {
  final observationRoot = GlobalNodeKey<web.HTMLElement>();
  final observation = ValueObservationBinding<List<String>>();
  final marks = ItemMarks();

  // The options an agent's step picks or takes out, on the page or not.
  Future<AgentItemMarks> readMarks(Set<String> values, String? region) {
    final c = component.controller;
    return marks.read({
      for (final option in c.formOptions)
        if (values.contains(option.value))
          option.value: [
            (
              element: web.document.getElementById(optionId(option.value)),
              build: () => component.optionBuilder?.call(
                option,
                false,
                c.isSelected(option.value),
              ),
            ),
          ],
    }, region: region);
  }

  final returnPath = PopupReturnPath();
  final inputSource = InputSource();
  String? valueLocale;
  int? closeOrder;
  void restoreTrigger() {
    if (!component.returnFocus) return;
    final order = closeOrder, owner = component.controller;
    final selector = component.finalFocusSelector;
    final finalTarget = component.finalFocusTarget;
    scheduleMicrotask(() {
      if (!mounted ||
          component.controller != owner ||
          owner.isOpen ||
          order == null ||
          closeOrder != order ||
          order != PopupFocusOrder.current) {
        return;
      }
      final active = web.document.activeElement;
      if (active != null &&
          active != web.document.body &&
          active != trigger &&
          !insidePanel(active) &&
          active.isConnected) {
        return;
      }
      PopupFocusOrigin.restore(
        trigger: trigger,
        path: returnPath,
        chosen: selector == null
            ? null
            : web.document.querySelector(selector) as web.HTMLElement?,
        resolveChosen: finalTarget?.call,
        panel: web.document
            .getElementById('${component.id}-list')
            ?.closest('[data-slot=choice-popup]'),
      );
    });
  }

  bool wasOpen = false;
  (double, double)? lastHoverPosition;
  bool sheet = false;
  bool openedByTouch = false;
  bool listHasFocus = false;

  /// How the user works in the open list, `keyboard` or `pointer`, written as
  /// `data-modality` on the popup so a highlight can be styled by it.
  String inputModality = 'keyboard';
  (double, double)? modalityPointer;
  void setModality(String next) {
    if (next == inputModality) return;
    if (component.controller.isOpen) {
      setState(() => inputModality = next);
    } else {
      inputModality = next;
    }
  }

  void pointerModality(web.Event event) {
    if (event.type == 'pointerdown') return setModality('pointer');
    final pointer = event as web.PointerEvent;
    final point = (pointer.clientX.toDouble(), pointer.clientY.toDouble());
    final last = modalityPointer;
    modalityPointer = point;
    if (last == null) return;
    final dx = point.$1 - last.$1, dy = point.$2 - last.$2;
    if (dx * dx + dy * dy > 4) setModality('pointer');
  }

  /// The trigger's accessible name when no select label names it: its
  /// `aria-label`, or the labels that point at it.
  String? triggerName() {
    final el = kIsWeb ? trigger : null;
    if (el == null) return component.triggerLabel;
    final own = el.getAttribute('aria-label')?.trim();
    if (own != null && own.isNotEmpty) return own;
    if (el.tagName == 'BUTTON') {
      final labels = (el as web.HTMLButtonElement).labels;
      final text = [
        for (var i = 0; i < labels.length; i++)
          labels.item(i)?.textContent?.trim() ?? '',
      ].where((t) => t.isNotEmpty).join(' ');
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  bool get modal =>
      component.modality == PopupModality.modal ||
      (component.modality == null && sheet);
  String? focusedOption;
  bool get realListFocus =>
      !component.virtualFocus && component.searchLabel == null;
  web.HTMLElement? get trigger =>
      web.document.getElementById('${component.id}-trigger')
          as web.HTMLElement?;
  String optionId(String value) =>
      '${component.id}-option-${Uri.encodeComponent(value)}';

  web.HTMLElement? get activeOption {
    final active = component.controller.active;
    return web.document.getElementById(
      active == null ? '${component.id}-list' : optionId(active),
    ) as web.HTMLElement?;
  }

  bool get hasChosenInitialFocus =>
      component.initialFocus != PopoverFocus.auto ||
      component.initialFocusSelector != null ||
      component.initialFocusTarget != null;

  web.HTMLElement? resolveInitialFocus() {
    final panel =
        web.document
                .getElementById('${component.id}-list')
                ?.closest('[data-slot=choice-popup]')
            as web.HTMLElement?;
    if (component.initialFocus == PopoverFocus.none) return null;
    web.HTMLElement? chosen;
    if (component.initialFocusTarget case final target?) {
      chosen = target() ?? panel;
    } else if (component.initialFocusSelector case final selector?) {
      chosen = (panel?.querySelector(selector) as web.HTMLElement?) ?? panel;
    } else if (component.initialFocus == PopoverFocus.content) {
      chosen = panel;
    } else if (realListFocus) {
      return activeOption;
    } else if (component.searchLabel != null) {
      return web.document.getElementById('${component.id}-search')
          as web.HTMLElement?;
    }
    if (chosen != null) {
      // Enter chooses the highlighted item, so highlight follows an option
      // chosen by initialFocus.
      for (final option in component.controller.visible) {
        final el = web.document.getElementById(optionId(option.value));
        if (el != null && el.contains(chosen)) {
          component.controller.highlight(option.value);
          break;
        }
      }
    }
    return chosen;
  }

  void scheduleInitialFocus() {
    context.binding.addPostFrameCallback(
      () => scheduleMicrotask(() {
        if (!mounted || !component.controller.isOpen) return;
        final target = resolveInitialFocus();
        if (target == null) return;
        if (realListFocus) focusedOption = component.controller.active;
        target.focus(web.FocusOptions(preventScroll: true));
        final active = web.document.activeElement;
        listHasFocus = active != null && insidePanel(active);
      }),
    );
  }

  void resolvePresentation() {
    sheet = component.presentation.resolvesToSheet;
  }

  void refresh() {
    final open = component.controller.isOpen;
    if (open && !wasOpen) {
      closeOrder = null;
      resolvePresentation();
      if (kIsWeb) {
        returnPath.open(
          preferBefore:
              component.controller.openingReason == PopupReason.imperative,
        );
        returnPath.remember(trigger);
      }
    }
    if (!open && wasOpen) {
      if (kIsWeb) {
        closeOrder = PopupFocusOrder.current;
        returnPath.close();
        final active = web.document.activeElement;
        if (!modal &&
            (active != null && insidePanel(active) ||
                trigger == null ||
                trigger!.matches(':disabled'))) {
          context.binding.addPostFrameCallback(() {
            if (mounted) restoreTrigger();
          });
        }
      }
      openedByTouch = false;
      focusedOption = null;
      listHasFocus = false;
    }
    if (kIsWeb && open) {
      if (!wasOpen && hasChosenInitialFocus) {
        scheduleInitialFocus();
      } else if (realListFocus &&
          (!wasOpen || focusedOption != component.controller.active)) {
        scheduleInitialFocus();
      } else if (!wasOpen && component.searchLabel != null) {
        scheduleInitialFocus();
      }
    }
    wasOpen = open;
    setState(() {});
    syncNative();
  }

  bool insidePanel(web.EventTarget target) =>
      target.isA<web.Element>() &&
      (target as web.Element)
              .closest('[data-anchor-owner]')
              ?.getAttribute('data-anchor-owner') ==
          '${component.id}-trigger';

  late final focusChanged = ((web.Event event) {
    final target = event.target;
    if (!realListFocus || !component.controller.isOpen || target == null) {
      return;
    }
    if (insidePanel(target)) {
      listHasFocus = true;
    } else if (listHasFocus &&
        target != trigger &&
        !DialogLayer.isPersistent(target)) {
      update(() => component.controller.dismiss(reason: PopupReason.focusOut));
    }
  }).toJS;

  ({int id, double x, double y, double time, bool opening})? _pointer;
  web.Window? _pointerWindow;
  bool _consumeTriggerClick = false;
  String? _consumeOptionClick;
  Timer? _clickExpiry;

  void stopPointer() {
    if (_pointer == null) return;
    _pointer = null;
    final view = _pointerWindow;
    _pointerWindow = null;
    view?.removeEventListener('pointerup', pointerUp, true.toJS);
    view?.removeEventListener('pointercancel', pointerCancel, true.toJS);
    view?.removeEventListener('blur', pointerBlur);
  }

  void expireClicks() {
    _clickExpiry?.cancel();
    _clickExpiry = Timer(Duration.zero, () {
      _consumeTriggerClick = false;
      _consumeOptionClick = null;
    });
  }

  void cancelPointer() {
    stopPointer();
    _consumeTriggerClick = false;
    _consumeOptionClick = null;
  }

  late final pointerCancel = ((web.PointerEvent event) {
    if (event.pointerId == _pointer?.id) cancelPointer();
  }).toJS;
  late final pointerBlur = ((web.Event _) => cancelPointer()).toJS;

  late final pointerUp = ((web.PointerEvent up) {
    final down = _pointer;
    if (down == null || up.pointerId != down.id) return;
    stopPointer();
    final target = up.composedPath().toDart.firstOrNull;
    if (target == null || !target.isA<web.Element>()) {
      _consumeTriggerClick = false;
      return;
    }
    final element = target as web.Element;
    final trigger = element.ownerDocument?.getElementById(
      '${component.id}-trigger',
    );
    if (trigger == null) {
      _consumeTriggerClick = false;
      return;
    }
    _consumeTriggerClick = trigger.contains(element);
    expireClicks();
    final c = component.controller;
    if (_consumeTriggerClick || !down.opening || !c.isOpen) return;
    final dx = up.viewportX - down.x, dy = up.viewportY - down.y;
    if (up.timeStamp - down.time < 200 && dx * dx + dy * dy <= 16) return;
    final option = element.closest('[data-select-option]');
    if (option == null || !insidePanel(option)) return;
    final value = option.getAttribute('data-select-option');
    if (value == null) return;
    _consumeOptionClick = value;
    update(() => c.choose(value));
  }).toJS;

  void pointerPress(web.PointerEvent event) {
    final c = component.controller;
    if (event.button != 0 ||
        event.pointerType == 'touch' ||
        (event.currentTarget as web.Element).matches(':disabled') ||
        !c.hasChoices ||
        c.readOnly) {
      return;
    }
    setModality('pointer');
    stopPointer();
    _clickExpiry?.cancel();
    _consumeTriggerClick = true;
    _consumeOptionClick = null;
    openedByTouch = false;
    final opening = !c.latestOpen;
    _pointer = (
      id: event.pointerId,
      x: event.viewportX,
      y: event.viewportY,
      time: event.timeStamp,
      opening: opening,
    );
    final view =
        (event.currentTarget as web.Element).ownerDocument?.defaultView;
    _pointerWindow = view;
    view?.addEventListener('pointerup', pointerUp, true.toJS);
    view?.addEventListener('pointercancel', pointerCancel, true.toJS);
    view?.addEventListener('blur', pointerBlur);
    update(
      opening
          ? () => c.open(reason: PopupReason.triggerPress)
          : () => c.dismiss(reason: PopupReason.triggerPress),
    );
  }

  final clock = Stopwatch()..start();
  @override
  void didUpdateComponent(SdkSelect oldWidget) {
    super.didUpdateComponent(oldWidget);
    if (oldWidget.controller != component.controller) {
      oldWidget.controller.removeListener(refresh);
      if (rendersOnClient(context)) component.controller.addListener(refresh);
    }
  }

  late final reset = ((web.Event event) {
    final el = web.document.getElementById(
      '${component.id}-form',
    ) as web.HTMLSelectElement?;
    if (el == null || event.target != el.form) return;
    scheduleMicrotask(() {
      if (mounted && !event.defaultPrevented) {
        component.controller.reset();
        syncNative();
      }
    });
  }).toJS;
  void syncNative() {
    if (!kIsWeb || !mounted) return;
    final el = web.document.getElementById(
      '${component.id}-form',
    ) as web.HTMLSelectElement?;
    if (el == null) return;
    for (var i = 0; i < el.options.length; i++) {
      final option = el.options.item(i) as web.HTMLOptionElement;
      option.selected = option.value.isEmpty
          ? component.controller.selected == null
          : component.controller.isSelected(option.value);
    }
  }

  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) component.controller.addListener(refresh);
    if (kIsWeb) privateElements.add(keptElements);
    if (kIsWeb) inputSource.attach();
    wasOpen = component.controller.isOpen;
    if (wasOpen) {
      if (kIsWeb) returnPath.open(preferBefore: true);
      resolvePresentation();
      if (kIsWeb && (realListFocus || hasChosenInitialFocus)) {
        scheduleInitialFocus();
      }
    }
    if (kIsWeb) {
      context.binding.addPostFrameCallback(() {
        if (!mounted) return;
        ensureHiddenPartsStyle(observationRoot.currentNode);
        // The value's labels join in English on the server and in the first
        // client render, then in the page's language once the trigger binds.
        final bound = trigger ?? observationRoot.currentNode;
        final locale = bound == null ? null : pageLocale(bound);
        if (locale != valueLocale) setState(() => valueLocale = locale);
        if (component.controller.isOpen) returnPath.remember(trigger);
      });
      web.document.addEventListener('reset', reset, true.toJS);
      web.document.addEventListener('focus', focusChanged, true.toJS);
    }
  }

  @override
  void dispose() {
    returnPath.close();
    _clickExpiry?.cancel();
    if (kIsWeb) stopPointer();
    privateElements.remove(keptElements);
    observation.dispose();
    component.controller.removeListener(refresh);
    if (kIsWeb) {
      inputSource.dispose();
      web.document.removeEventListener('reset', reset, true.toJS);
      web.document.removeEventListener('focus', focusChanged, true.toJS);
    }
    super.dispose();
  }

  void update(void Function() action) {
    final c = component.controller;
    final old = c.selected;
    action();
    if (c.selected != old && c.selected != null) {
      component.onChanged?.call(c.selected!);
    }
  }

  void keyboard(web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    if (event.isComposing) return;
    final c = component.controller;
    if (!event.ctrlKey &&
        !event.metaKey &&
        !const {'Meta', 'Control', 'Alt', 'Shift'}.contains(event.key)) {
      setModality('keyboard');
    }
    if (event.ctrlKey || event.metaKey) {
      // Cmd with an arrow goes to an end; Ctrl+N and Ctrl+P step on Apple.
      final step = c.isOpen && !event.altKey
          ? listInputStep(
              event.key,
              apple: appleShortcuts,
              control: event.ctrlKey,
              meta: event.metaKey,
              shift: event.shiftKey,
            )
          : null;
      if (step == null || step.delta.abs() != 1) return;
      event.preventDefault();
      update(
        () => step.edge ? c.boundary(last: step.delta > 0) : c.step(step.delta),
      );
      return;
    }
    if (!c.isOpen) openedByTouch = false;
    final key = event.key;
    if (event.altKey) {
      if (key == 'ArrowUp' && c.isOpen) {
        event.preventDefault();
        update(c.chooseAndClose);
      } else if (key == 'ArrowDown' && !c.isOpen) {
        event.preventDefault();
        update(() => c.open(reason: PopupReason.triggerPress));
      }
      return;
    }
    if (key == 'Tab') {
      if (c.isOpen) {
        if (modal) return;
        update(() => c.dismiss(reason: PopupReason.focusOut));
        if (realListFocus && !c.isOpen) trigger?.focus();
      }
      return;
    }
    final root = event.currentTarget as web.HTMLElement;
    final String Function(SelectOption)? labelForSearch =
        component.optionBuilder == null
        ? null
        : (option) => typeaheadLabel(
            elementInTree(root, optionId(option.value)),
            option.label,
          );
    bool handled = true;
    final void Function() action;
    switch (key) {
      case 'ArrowDown':
      case 'ArrowUp':
        action = c.isOpen
            ? () => c.step(key == 'ArrowDown' ? 1 : -1)
            : () => c.open(reason: PopupReason.triggerPress);
      case 'PageUp' when c.isOpen:
      case 'PageDown' when c.isOpen:
      case 'Home':
      case 'End':
        action = () => c.boundary(last: key == 'End' || key == 'PageDown');
      case 'Escape':
        if (!c.isOpen) return;
        event.stopPropagation();
        action = () => c.dismiss(reason: PopupReason.escapeKey);
      case 'Enter':
      case ' ':
        action = () {
          if (key == ' ' &&
              c.continueWithSpace(
                clock.elapsed,
                labelForSearch: labelForSearch,
              )) {
            return;
          }
          if (c.isOpen) {
            c.choose(c.active);
          } else {
            c.open(reason: PopupReason.triggerPress);
          }
        };
      default:
        if (key.runes.length != 1) return;
        action = () => handled = c.type(
          key,
          clock.elapsed,
          labelForSearch: labelForSearch,
        );
    }
    update(action);
    if (!handled) return;
    event.preventDefault();
  }

  /// The typed primitive that reads what the autofill hint says here.
  ObservationPlacement? privateHost;

  /// Whether the browser fills it with something private, like a card's year.
  bool get sensitive =>
      sensitiveAutofill((component.autocomplete ?? '').split(' '));

  /// What a row around it leaves out, since the trigger shows the choice.
  Iterable<web.Element> keptElements() =>
      mounted && sensitive ? [?observationRoot.currentNode] : const [];

  @override
  Component build(BuildContext context) {
    final m = component.controller;
    if (kIsWeb) {
      m.hidesOption = optionsHiddenIn(
        () => web.document.getElementById('${component.id}-list'),
        (value) => web.document.getElementById(optionId(value)),
      );
    }
    if (kIsWeb) {
      // A typed primitive that hosts the select reads the marks here too.
      final host = component.observe ? null : selectPrimitive.maybeOf(context);
      final ObservationPlacement? reader = component.observe
          ? observation
          : host != null && identical(host.api.controller, m)
          ? host
          : null;
      reader?.readItemMarks = (values) =>
          readMarks(values, reader.surroundingConfirm?.call());
      if (reader is PrimitiveInstance && !identical(reader, privateHost)) {
        privateHost = reader;
        final marked = reader.resolveRenderedSecret;
        reader.resolveRenderedSecret = () =>
            mounted && sensitive || marked?.call() == true;
      }
    }
    observation.bind(
      component.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      m,
      items: () => m.formOptions.map((option) => option.agentItem),
      component: 'select',
      dataPreviewLimit: agentDataPreviewLimit,
      extraActions: m.observationActions,
      key: 'value',
      action: 'setValue',
      read: () => m.selectedValues,
      write: m.setValues,
      locked: () =>
          m.disabled ||
          m.readOnly ||
          kIsWeb &&
              !m.isOpen &&
              !canUsePopupTrigger(
                web.document.getElementById('${component.id}-trigger'),
              ),
      label: component.label,
      resolveSecret: () => sensitive,
      resolveSections: () =>
          nativeObservationSections(observationRoot.currentNode),
    );

    final c = component.controller;
    final id = component.id;
    final label = selectValueLabel(
      c.selectedOptions.map((o) => o.label),
      maxLabels: component.maxLabels,
      getMoreLabel: component.getMoreLabel,
      formatList: component.formatList,
      locale: valueLocale,
    );
    final hasValue = c.selectedValues.isNotEmpty;
    final labeled = component.label.isNotEmpty;
    // A list that points at its trigger would be named after the value the
    // trigger shows, so an open one copies the trigger's name instead.
    final triggerNamed = !labeled && c.isOpen ? triggerName() : null;
    final listName = labeled
        ? {'aria-labelledby': '$id-label'}
        : triggerNamed != null
        ? {'aria-label': triggerNamed}
        : {'aria-labelledby': '$id-trigger'};
    return div(
      key: observationRoot,
      id: id,
      attributes: {'data-sdk-select': ''},
      [
        marks.copies,
        if (component.name != null ||
            c.required ||
            component.form != null ||
            component.autocomplete != null)
          select(
            id: '$id-form',
            name: component.name,
            multiple: c.multiple,
            required: c.required && !c.readOnly,
            disabled: c.disabled,
            attributes: {
              'aria-hidden': 'true',
              'tabindex': '-1',
              'style': 'position:absolute;width:1px;height:1px;clip-path:inset(50%);overflow:hidden',
              if (component.form case final form?) 'form': form,
              if (component.autocomplete case final hint?) 'autocomplete': hint,
            },
            events: {
              'invalid': (e) {
                e.preventDefault();
                (web.document.getElementById('$id-trigger') as web.HTMLElement?)
                    ?.focus();
              },
              'change': (e) {
                final el = e.currentTarget as web.HTMLSelectElement;
                c.setValues(
                  [
                    for (var i = 0; i < el.selectedOptions.length; i++)
                      (el.selectedOptions.item(
                        i,
                      ) as web.HTMLOptionElement).value,
                  ].where((v) => v.isNotEmpty),
                );
              },
            },
            [
              if (!c.multiple)
                option(
                  value: '',
                  selected: c.selected == null,
                  disabled: true,
                  [.text(component.placeholder)],
                ),
              for (final item in c.formOptions)
                option(
                  value: item.value,
                  selected: c.isSelected(item.value),
                  disabled: item.disabled,
                  [.text(item.label)],
                ),
            ],
          ),
        if (labeled) span(id: '$id-label', [.text(component.label)]),
        button(
          id: '$id-trigger',
          type: ButtonType.button,
          disabled: !c.hasChoices,
          attributes: {
            'role': 'combobox',
            if (c.required) 'aria-required': 'true',
            if (c.readOnly) 'aria-readonly': 'true',
            'aria-haspopup': 'listbox',
            if (c.isOpen) 'aria-controls': '$id-list',
            'aria-expanded': '${c.isOpen}',
            if (labeled) 'aria-labelledby': '$id-label',
            if (component.triggerLabel case final name?) 'aria-label': name,
            if (c.isOpen && !realListFocus && c.active != null)
              'aria-activedescendant': optionId(c.active!),
          },
          events: {
            'keydown': (e) {
              if (isKeyEvent(e)) keyboard(e as web.KeyboardEvent);
            },
            'pointerdown': (e) => pointerPress(e as web.PointerEvent),
            'click': (event) {
              if (_consumeTriggerClick) {
                _consumeTriggerClick = false;
                return;
              }
              if (c.latestOpen) {
                update(() => c.dismiss(reason: PopupReason.triggerPress));
              } else {
                openedByTouch =
                    event.isA<web.PointerEvent>() &&
                    (event as web.PointerEvent).pointerType == 'touch';
                update(() => c.open(reason: PopupReason.triggerPress));
              }
            },
            'blur': (e) {
              final target = (e as web.FocusEvent).relatedTarget;
              if (DialogLayer.isPersistent(target)) return;
              if (target != null &&
                  target.isA<web.Element>() &&
                  ((target as web.Element).id == '$id-search' ||
                      realListFocus && insidePanel(target) ||
                      modal &&
                          (insidePanel(target) ||
                              web.document
                                      .getElementById(id)
                                      ?.contains(target) ==
                                  true))) {
                return;
              }
              if (c.isOpen) {
                update(() => c.dismiss(reason: PopupReason.focusOut));
              }
            },
          },
          [
            span(
              id: '$id-value',
              attributes: {
                'data-slot': 'select-value',
                if (!hasValue) 'data-placeholder': '',
              },
              [.text(hasValue ? label : component.placeholder)],
            ),
          ],
        ),
        if (component.clearLabel case final clear?
            when hasValue || component.keepClearMounted)
          button(
            type: ButtonType.button,
            disabled: !hasValue || c.disabled || c.readOnly,
            attributes: {
              'data-slot': 'select-clear',
              'aria-label': clear,
              if (!hasValue) 'hidden': '',
            },
            events: {'mousedown': (e) => e.preventDefault()},
            onClick: () {
              update(c.clear);
              (web.document.getElementById('$id-trigger') as web.HTMLElement?)
                  ?.focus();
            },
            [.text(clear)],
          ),
        ChoicePopup(
          returnFocus: restoreTrigger,
          returnPath: returnPath,
          onOpenChangeComplete: component.onOpenChangeComplete,
          container: component.container,
          anchorId: '$id-trigger',
          controlsId: '$id-list',
          activeOptionId: c.active == null ? null : optionId(c.active!),
          ownerId: id,
          sheet: sheet,
          modality: component.modality,
          keepMounted: component.keepMounted,
          label: labeled ? component.label : triggerNamed,
          inputModality: c.isOpen ? inputModality : null,
          onPointerModality: pointerModality,
          initialFocus: hasChosenInitialFocus || realListFocus
              ? resolveInitialFocus
              : null,
          onKey: realListFocus ? null : keyboard,
          onDismiss: (reason) => c.dismiss(reason: reason),
          open: c.isOpen,
          more: c.hasMore && c.status == AsyncOptionsStatus.idle,
          loadMore: c.loadMore,
          side: component.side,
          align: component.align,
          gap: component.gap,
          alignOffset: component.alignOffset,
          collisionPadding: component.collisionPadding,
          anchorElement: component.anchorElement,
          alignedItemId:
              component.alignItemWithTrigger &&
                  component.anchorElement == null &&
                  !openedByTouch &&
                  c.selected != null
              ? optionId(c.selected!)
              : null,
          arrow: component.arrow,
          arrowPadding: component.arrowPadding,
          children: [
            if (component.scrollUpArrow case final arrow?)
              SelectScrollArrow(-1, arrow, listId: '$id-list'),
            if (component.header case final header?) header,
            if (component.searchLabel case final title? when c.isOpen)
              input(
                id: '$id-search',
                type: InputType.text,
                value: c.query,
                attributes: {
                  'role': 'combobox',
                  'aria-label': title,
                  'aria-controls': '$id-list',
                  'aria-expanded': 'true',
                  if (c.active case final value?)
                    'aria-activedescendant': optionId(value),
                },
                events: {
                  'input': (e) {
                    final input = e.currentTarget as web.HTMLInputElement;
                    final composing = isDeferredListInput(e);
                    c.setQuery(input.value, composing: composing);
                    // Text its owner kept comes back.
                    if (!composing && input.value != c.query) {
                      input.value = c.query;
                    }
                  },
                  'compositionend': (e) {
                    final input = e.currentTarget as web.HTMLInputElement;
                    c.endComposition(input.value);
                    if (input.value != c.query) input.value = c.query;
                  },
                  'keydown': (e) {
                    // A keydown with no key, like the one autofill sends, isn't a key.
                    if (!isKeyEvent(e)) return;
                    final event = e as web.KeyboardEvent;
                    if (const {
                      'ArrowUp',
                      'ArrowDown',
                      'PageUp',
                      'PageDown',
                      'Enter',
                      'Escape',
                    }.contains(event.key)) {
                      keyboard(event);
                    }
                  },
                  'blur': (e) {
                    final next = (e as web.FocusEvent).relatedTarget;
                    if (DialogLayer.isPersistent(next)) return;
                    if (next != null &&
                        next.isA<web.Node>() &&
                        (insidePanel(next) ||
                            web.document
                                    .getElementById(id)
                                    ?.contains(next as web.Node) ==
                                true)) {
                      return;
                    }
                    if (c.isOpen) {
                      update(() => c.dismiss(reason: PopupReason.focusOut));
                    }
                  },
                },
              ),
            div(
              id: '$id-list',
              attributes: {
                'role': 'listbox',
                if (modal || realListFocus) 'tabindex': '-1',
                if (modal && !realListFocus && c.active != null)
                  'aria-activedescendant': optionId(c.active!),
                if (c.status == AsyncOptionsStatus.loading) 'aria-busy': 'true',
                if (c.multiple) 'aria-multiselectable': 'true',
                ...listName,
                if (!c.isOpen) 'hidden': '',
              },
              events: realListFocus
                  ? {
                      'keydown': (e) {
                        if (isKeyEvent(e)) keyboard(e as web.KeyboardEvent);
                      },
                    }
                  : null,
              renderOptionGroups(
                '$id-list',
                c.listRows,
                (option) => div(
                  id: optionId(option.value),
                  attributes: {
                    'role': 'option',
                    if (realListFocus) 'tabindex': '-1',
                    'data-select-option': option.value,
                    ...optionSelectionAttributes(
                      option,
                      c.isSelected(option.value),
                    ),
                    if (option.disabled) 'aria-disabled': 'true',
                    if (option.value == c.active) 'data-active': '',
                  },
                  events: {
                    'pointermove': (event) {
                      final pointer = event as web.PointerEvent;
                      if (pointer.pointerType == 'touch') return;
                      final position = (pointer.viewportX, pointer.viewportY);
                      final moved = position != lastHoverPosition;
                      lastHoverPosition = position;
                      if (moved || c.active == null) c.highlight(option.value);
                    },
                    'mousedown': (e) => e.preventDefault(),
                    if (realListFocus) ...{
                      'focus': (_) => c.highlight(option.value),
                    },
                    'click': (_) {
                      if (_consumeOptionClick == option.value) {
                        _consumeOptionClick = null;
                        return;
                      }
                      update(() => c.choose(option.value));
                    },
                  },
                  [
                    component.optionBuilder?.call(
                          option,
                          option.value == c.active,
                          option is SelectAllOption
                              ? option.checked
                              : c.isSelected(option.value),
                        ) ??
                        Component.text(option.label),
                  ],
                ),
              ),
            ),
            if (c.status == AsyncOptionsStatus.idle &&
                c.visible.isEmpty &&
                component.empty != null)
              listEmptyStatus(component.empty!),
            if (c.status != AsyncOptionsStatus.idle)
              span(
                attributes: {
                  if (c.status == AsyncOptionsStatus.error ||
                      component.searchLabel == null ||
                      c.filterQuery.trim().isEmpty)
                    'role': 'status',
                },
                [
                  .text(
                    c.status == AsyncOptionsStatus.loading
                        ? component.loadingLabel
                        : component.errorLabel,
                  ),
                ],
              ),
            if (component.searchLabel != null)
              ListResultsStatus(
                c.isOpen && c.status != AsyncOptionsStatus.error
                    ? (
                        query: c.filterQuery,
                        count: c.visible.length,
                        loading: c.status == AsyncOptionsStatus.loading,
                      )
                    : null,
                hasEmptyPart: component.empty != null,
                describe:
                    component.announcement ??
                    (results) => results.loading
                        ? component.loadingLabel
                        : describeListResults(results),
              ),
            if (component.scrollDownArrow case final arrow?)
              SelectScrollArrow(1, arrow, listId: '$id-list'),
          ],
        ),
      ],
    );
  }
}
