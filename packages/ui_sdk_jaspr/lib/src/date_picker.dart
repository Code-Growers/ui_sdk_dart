import 'input_event.dart' show isKeyEvent;
import 'input_source.dart';
import 'client_render.dart';
import 'component_validity.dart';
import 'popup_return_focus.dart';
import 'popup_focus_target.dart';
import 'dom_observation.dart' show nativeObservationSections;
import 'dialog_layer.dart';
import 'dom_tree.dart' show canUsePopupTrigger, pageLocale;

import 'dart:async';

import 'choice_popup.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'calendar.dart';
import 'controller_view.dart';

class SdkDatePicker extends StatefulComponent {
  const SdkDatePicker({
    super.key,
    required this.id,
    this.container,
    this.onOpenChangeComplete,
    required this.label,
    required this.controller,
    this.observe = true,
    this.name,
    this.endName,
    this.form,
    this.labels,
    this.monthSelectLabel,
    this.yearSelectLabel,
    this.presets = const [],
    String? triggerLabel,
    this.endLabel = 'End date',
    this.clearLabel = 'Clear',
    this.invalidMessage = 'Invalid date',
    this.presentation = PopupPresentation.popover,
    this.side = PopupSide.bottom,
    this.gap = 4,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.anchorElement,
    this.arrow,
    this.arrowPadding = 6,
    this.returnFocus = true,
    this.keepMounted = false,
    this.finalFocusSelector,
    this.finalFocusTarget,
    this.align = PopupAlign.start,
  }) : _triggerLabel = triggerLabel;
  final String? container;
  final void Function(bool)? onOpenChangeComplete;
  final String id, label, endLabel, clearLabel, invalidMessage;
  final String? _triggerLabel;
  String get triggerLabel => _triggerLabel ?? controller.defaultTriggerLabel;
  final List<DatePickerPreset> presets;
  final String? monthSelectLabel, yearSelectLabel;
  final PopupPresentation presentation;
  final PopupSide side;
  final double gap, alignOffset, collisionPadding, arrowPadding;
  final Component? arrow;

  /// Whether the SDK restores focus after dismissal.
  final bool returnFocus;

  /// Keep the calendar mounted and hidden between openings.
  final bool keepMounted;
  final String? finalFocusSelector;
  final PopupFocusTarget? finalFocusTarget;
  final web.HTMLElement? Function()? anchorElement;
  final PopupAlign align;
  final String? name, endName, form;
  final CalendarLabels? labels;

  /// Registers the picker for agent observation. A typed primitive that hosts
  /// the picker observes it instead.
  final bool observe;
  final DatePickerController controller;
  @override
  State<SdkDatePicker> createState() => _PickerState();
}

class _PickerState extends State<SdkDatePicker> {
  final observationRoot = GlobalNodeKey<web.HTMLElement>();
  DatePickerController get c => component.controller;
  String get id => component.id;
  bool wasOpen = false;
  int? closeOrder;
  web.HTMLElement? get trigger =>
      web.document.getElementById('$id-trigger') as web.HTMLElement?;
  final returnPath = PopupReturnPath();
  final inputSource = InputSource();

  late bool sheet = component.presentation.resolvesToSheet;
  web.HTMLInputElement? editor(int i) =>
      web.document.getElementById('$id-field-$i') as web.HTMLInputElement?;
  void validity() {
    if (!mounted || !kIsWeb) return;
    for (var i = 0; i < c.fields; i++) {
      if (editor(i) case final el?) {
        setComponentValidity(el, c.validDraft ? '' : component.invalidMessage);
      }
      final hidden =
          web.document.getElementById('$id-value-$i') as web.HTMLInputElement?;
      if (hidden != null) {
        hidden.value = i < c.value.length ? isoDay(c.value[i]) : '';
      }
    }
  }

  late final reset = ((web.Event event) {
    if (event.target != editor(0)?.form) return;
    scheduleMicrotask(() {
      if (mounted && !event.defaultPrevented) c.reset();
    });
  }).toJS;
  late final submit = ((web.Event event) {
    if (event.target != editor(0)?.form || !c.validDraft) return;
    c.commit(0);
    validity();
  }).toJS;

  void Function()? stopFormEvents;
  void listenForm() {
    stopFormEvents?.call();
    final owner = c;
    stopFormEvents = owner.listenFormEvents(() {
      scheduleMicrotask(() {
        if (!mounted || owner != c) return;
        final proxy =
            web.document.getElementById('$id-value-0') ??
            web.document.getElementById('$id-value-1');
        if (proxy == null) return;
        validity();
        for (final name in ['input', 'change']) {
          proxy.dispatchEvent(
            web.Event(
              name,
              web.EventInit(bubbles: true, composed: name == 'input'),
            ),
          );
        }
      });
    });
  }

  void syncFocus() {
    validity();
    if (wasOpen == c.isOpen) return;
    wasOpen = c.isOpen;
    if (wasOpen) {
      closeOrder = null;
      if (kIsWeb) {
        returnPath.open(
          preferBefore: c.lastOpenReason == DatePopupReason.imperative,
        );
        returnPath.remember(trigger);
      }
      sheet = component.presentation.resolvesToSheet;
      focus('calendar-${isoDay(c.calendar.focused)}');
    } else {
      if (kIsWeb) {
        final active = web.document.activeElement;
        final panel = web.document
            .getElementById('$id-popup')
            ?.closest('[data-slot=choice-popup]');
        final hadFocus =
            active == null ||
            active == web.document.body ||
            panel?.contains(active) == true;
        closeOrder = hadFocus ? PopupFocusOrder.current : null;
        returnPath.close();
        if (hadFocus && !sheet) {
          context.binding.addPostFrameCallback(restoreFocus);
        }
      }
    }
  }

  void restoreFocus() {
    if (!mounted || !kIsWeb) return;
    final order = closeOrder, owner = c;
    if (order == null ||
        (!sheet && c.lastOpenReason == DatePopupReason.outsidePress) ||
        c.lastOpenReason == DatePopupReason.focusOut) {
      return;
    }
    scheduleMicrotask(() {
      if (!mounted ||
          !component.returnFocus ||
          c != owner ||
          c.isOpen ||
          closeOrder != order ||
          PopupFocusOrder.current != order) {
        return;
      }
      final selector = component.finalFocusSelector;
      PopupFocusOrigin.restore(
        resolveChosen: component.finalFocusTarget?.call,
        chosen: selector == null
            ? null
            : web.document.querySelector(selector) as web.HTMLElement?,
        trigger: trigger,
        path: returnPath,
        panel: web.document.getElementById('$id-popup'),
      );
    });
  }

  void readPageLocale() {
    final root = observationRoot.currentNode;
    if (mounted && root != null && c.calendar.locale == null) {
      c.calendar.setInheritedLocale(pageLocale(root));
    }
  }

  @override
  void didUpdateComponent(SdkDatePicker old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(syncFocus);
      if (kIsWeb) listenForm();
      if (rendersOnClient(context)) c.addListener(syncFocus);
      if (kIsWeb) context.binding.addPostFrameCallback(readPageLocale);
      syncFocus();
    }
  }

  late final outside = ((web.Event e) {
    if (!c.isOpen || DialogLayer.isPersistent(e.target)) return;
    final target = e.target;
    if (target != null &&
        target.isA<web.Node>() &&
        web.document
                .getElementById('$id-popup')
                ?.contains(target as web.Node) !=
            true &&
        web.document.getElementById(id)?.contains(target as web.Node) ==
            false) {
      c.setOpen(
        false,
        reason: e.type == 'focusin'
            ? DatePopupReason.focusOut
            : DatePopupReason.outsidePress,
      );
    }
  }).toJS;
  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) c.addListener(syncFocus);
    if (kIsWeb) {
      listenForm();
      inputSource.attach();
      web.document.addEventListener('pointerdown', outside, true.toJS);
      web.document.addEventListener('focusin', outside, true.toJS);
      web.document.addEventListener('reset', reset, true.toJS);
      web.document.addEventListener('submit', submit, true.toJS);
      context.binding.addPostFrameCallback(readPageLocale);
      context.binding.addPostFrameCallback(syncFocus);
    }
  }

  @override
  void dispose() {
    if (kIsWeb && c.isOpen && component.returnFocus) {
      returnPath.restoreOnUnmount(
        selector: component.finalFocusSelector,
        resolveChosen: component.finalFocusTarget?.call,
      );
    }
    returnPath.close();
    stopFormEvents?.call();
    c.removeListener(syncFocus);
    if (kIsWeb) {
      inputSource.dispose();
      web.document.removeEventListener('pointerdown', outside, true.toJS);
      web.document.removeEventListener('focusin', outside, true.toJS);
      web.document.removeEventListener('reset', reset, true.toJS);
      web.document.removeEventListener('submit', submit, true.toJS);
    }
    super.dispose();
  }

  void focus(String suffix) => context.binding.addPostFrameCallback(() {
    if (mounted) {
      (web.document.getElementById('$id-$suffix') as web.HTMLElement?)?.focus();
    }
  });
  void toggle() => c.toggle();
  Component field(int i) {
    final inputId = '$id-field-$i';
    return label(
      attributes: {'for': inputId},
      [
        .text(i == 0 ? component.label : component.endLabel),
        input(
          id: inputId,
          type: InputType.text,
          value: c.text(i),
          disabled: c.calendar.disabled,
          attributes: {
            'placeholder': c.textFormat.placeholder,
            if (c.calendar.readOnly) 'readonly': '',
            if (c.required) 'required': '',
            if (component.form case final form?) 'form': form,
            if (c.invalid(i)) 'aria-invalid': 'true',
          },
          onInput: (String text) => c.edit(i, text),
          events: {
            'blur': (_) => c.commit(i),
            'keydown': (e) {
              // A keydown with no key, like the one autofill sends, isn't a key.
              if (!isKeyEvent(e)) return;
              final key = e as web.KeyboardEvent;
              if (key.key == 'Enter') {
                key.preventDefault();
                c.commit(i);
              } else if (key.key == 'ArrowDown' &&
                  key.altKey &&
                  !c.isOpen &&
                  !c.calendar.disabled) {
                key.preventDefault();
                withChangeSource(ChangeSource.keyboard, () => c.setOpen(true));
              }
            },
          },
        ),
        if (component.name != null || i == 1 && component.endName != null)
          input(
            id: '$id-value-$i',
            type: InputType.hidden,
            name: i == 1 ? component.endName ?? component.name : component.name,
            value: i < c.value.length ? isoDay(c.value[i]) : '',
            disabled: c.calendar.disabled,
            attributes: {if (component.form case final form?) 'form': form},
          ),
      ],
    );
  }

  @override
  Component build(BuildContext context) => ControllerView<List<String>>(
    controller: c,
    bindObservation: (binding, registry) => c.bindObservation(
      binding,
      component.observe ? registry : null,
      label: component.label,
      resolveSections: () =>
          nativeObservationSections(observationRoot.currentNode),
      disabled: () => kIsWeb && editor(0)?.matches(':disabled') == true,
      openingUnavailable: () =>
          kIsWeb &&
          !canUsePopupTrigger(web.document.getElementById('$id-trigger')),
    ),
    builder: () => div(
      key: observationRoot,
      id: id,
      attributes: {'data-date-picker': ''},
      events: {
        'keydown': (e) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(e)) return;
          final key = e as web.KeyboardEvent;
          if (!sheet &&
              key.key == 'Escape' &&
              !key.defaultPrevented &&
              c.setOpen(false, reason: DatePopupReason.escapeKey)) {
            key.preventDefault();
            key.stopPropagation();
          }
        },
      },
      [
        for (var i = 0; i < c.fields; i++) field(i),
        button(
          id: '$id-trigger',
          type: ButtonType.button,
          disabled: c.calendar.disabled,
          attributes: {
            'aria-haspopup': 'dialog',
            'aria-label': c.triggerAccessibleName(component.triggerLabel),
            'aria-expanded': '${c.isOpen}',
            if (c.isOpen) 'aria-controls': '$id-popup',
          },
          onClick: toggle,
          [.text(component.triggerLabel)],
        ),
        button(
          type: ButtonType.button,
          disabled: c.calendar.disabled || c.calendar.readOnly,
          onClick: c.clear,
          [.text(component.clearLabel)],
        ),
        ChoicePopup(
          keepMounted: component.keepMounted,
          returnPath: returnPath,
          onOpenChangeComplete: component.onOpenChangeComplete,
          container: component.container,
          anchorId: '$id-trigger',
          controlsId: '$id-popup',
          sheet: sheet,
          label: component.label,
          onDismiss: (reason) => c.setOpen(
            false,
            reason: switch (reason) {
              PopupReason.escapeKey => DatePopupReason.escapeKey,
              PopupReason.swipe => DatePopupReason.swipe,
              PopupReason.anchorHidden => DatePopupReason.anchorHidden,
              PopupReason.back => DatePopupReason.back,
              _ => DatePopupReason.outsidePress,
            },
          ),
          open: c.isOpen,
          more: false,
          loadMore: () {},
          side: component.side,
          align: component.align,
          gap: component.gap,
          alignOffset: component.alignOffset,
          collisionPadding: component.collisionPadding,
          anchorElement: component.anchorElement,
          arrow: component.arrow,
          arrowPadding: component.arrowPadding,
          returnFocus: restoreFocus,
          children: [
            div(
              id: '$id-popup',
              attributes: {
                if (!sheet) 'role': 'dialog',
                'aria-label': component.label,
                if (!c.isOpen) 'hidden': '',
              },
              [
                for (final preset in component.presets)
                  button(
                    type: ButtonType.button,
                    disabled: !c.canApplyPreset(preset),
                    onClick: () => c.applyPreset(preset),
                    [.text(preset.label)],
                  ),
                SdkCalendar(
                  inheritLocale: false,
                  observe: false,
                  id: '$id-calendar',
                  controller: c.calendar,
                  labels: component.labels,
                  monthSelectLabel: component.monthSelectLabel,
                  yearSelectLabel: component.yearSelectLabel,
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  );
}
