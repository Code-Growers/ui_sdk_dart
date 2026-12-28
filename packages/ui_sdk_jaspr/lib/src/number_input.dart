import 'client_render.dart';
import 'number_form_events.dart';
import 'input_event.dart';
import 'drag_session.dart';
import 'dom_tree.dart' show PageLocaleObserver;
import 'fieldset_state.dart';
import 'primitive.dart';
import 'portal.dart';
import 'pointer_position.dart';
import 'input_source.dart';
import 'repeat_press.dart';
import 'viewport.dart' show isIOS;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

class SdkNumberInput extends StatefulComponent {
  const SdkNumberInput({
    super.key,
    required this.controller,
    required this.id,
    required this.label,
    this.name,
    this.form,
    this.required = false,
    this.incrementDisabled = false,
    this.decrementDisabled = false,
    this.incrementLabel = 'Increase',
    this.decrementLabel = 'Decrease',
    this.scrubLabel,
    this.verticalScrub = false,
    this.pixelsPerStep = 2,
  }) : assert(pixelsPerStep > 0);
  final NumberInputController controller;
  final String id, label, incrementLabel, decrementLabel;
  final String? name, form, scrubLabel;
  final bool required, verticalScrub, incrementDisabled, decrementDisabled;
  final double pixelsPerStep;
  @override
  State<SdkNumberInput> createState() => _NumberState();
}

class _NumberState extends State<SdkNumberInput>
    with FieldsetState<SdkNumberInput> {
  final observation = ValueObservationBinding<double?>();

  NumberInputController get c => component.controller;
  final editor = GlobalNodeKey<web.HTMLInputElement>();
  web.HTMLInputElement? get el => editor.currentNode;
  @override
  web.HTMLElement? get fieldsetControl => el;
  @override
  void onFieldsetDisabledChanged(bool disabled) =>
      c.setFormDisabled(this, disabled);

  final formInput = GlobalNodeKey<web.HTMLInputElement>();
  void Function()? stopFormEvents;
  int request = 0;
  Timer? wheel;
  final stepper = RepeatButtonPointer();
  bool composing = false;
  void refresh() {
    if (kIsWeb) {
      final hidden = formInput.currentNode;
      if (hidden != null && hidden.value != c.formValue) {
        hidden.value = c.formValue;
      }
      if (request != c.focusRequest) {
        request = c.focusRequest;
        el?.focus();
        el?.select();
      }
      if (!composing && el != null && el!.value != c.text) el!.value = c.text;
    }
    setState(() {});
  }

  final localeObserver = PageLocaleObserver();
  void readLocaleAfterBuild() {
    context.binding.addPostFrameCallback(() {
      if (mounted) {
        localeObserver.bind(c.inheritsLocale ? el : null, c.setInheritedLocale);
      }
    });
  }

  void bindFormEvents() {
    stopFormEvents?.call();
    final owner = c;
    stopFormEvents = owner.listenFormEvents(
      (event) => dispatchNumberFormEvent(
        formInput,
        event,
        () => mounted && c == owner ? owner.formValue : null,
      ),
    );
  }

  late final reset = ((web.Event e) {
    final input = el, owner = c;
    if (input == null || e.target != input.form) return;
    // The browser restores its default text after the reset event completes.
    Timer.run(() {
      if (!mounted ||
          e.defaultPrevented ||
          owner != c ||
          el != input ||
          e.target != input.form) {
        return;
      }
      owner.reset();
      input.value = owner.text;
    });
  }).toJS;
  @override
  void initState() {
    super.initState();
    request = c.focusRequest;
    if (rendersOnClient(context)) c.addListener(refresh);
    if (kIsWeb) {
      bindFormEvents();
      readLocaleAfterBuild();
      web.document.addEventListener('reset', reset, true.toJS);
    }
  }

  @override
  void didUpdateComponent(SdkNumberInput old) {
    super.didUpdateComponent(old);
    if (kIsWeb) readLocaleAfterBuild();
    if (old.controller != c) {
      if (kIsWeb) stepper.dispose();
      wheel?.cancel();
      old.controller.removeListener(refresh);
      old.controller.setFormDisabled(this, false);
      scheduleMicrotask(() => old.controller.setFocused(false));
      c.setFormDisabled(this, fieldsetDisabled);
      request = c.focusRequest;
      if (rendersOnClient(context)) c.addListener(refresh);
      if (kIsWeb) {
        bindFormEvents();
        scheduleMicrotask(() {
          if (mounted) c.setFocused(el?.matches(':focus') == true);
        });
      }
    }
  }

  @override
  void dispose() {
    observation.dispose();
    localeObserver.dispose();
    stopFormEvents?.call();
    if (kIsWeb) stepper.dispose();
    wheel?.cancel();
    c.removeListener(refresh);
    c.setFormDisabled(this, false);
    final owner = c;
    scheduleMicrotask(() => owner.setFocused(false));
    if (kIsWeb) web.document.removeEventListener('reset', reset, true.toJS);
    super.dispose();
  }

  Map<String, String> get fieldAttributes => {
    if (c.isDisabled) 'data-disabled': '',
    if (c.readOnly) 'data-readonly': '',
    if (component.required) 'data-required': '',
    if (c.scrubbing) 'data-scrubbing': '',
  };

  bool slotDisabled(int direction) =>
      direction > 0 ? component.incrementDisabled : component.decrementDisabled;

  Component stepButton(int direction) {
    final w = component,
        reason = direction > 0
            ? NumberInputReason.incrementPress
            : NumberInputReason.decrementPress;
    final owner = c;
    final blocked = slotDisabled(direction) || !owner.canStep(direction);
    bool step(web.MouseEvent e) =>
        owner.stepBy(
          direction,
          size: e.shiftKey ? NumberStep.large : NumberStep.normal,
          reason: reason,
        ) &&
        owner.canStep(direction);
    return button(
      type: ButtonType.button,
      disabled:
          c.isDisabled || slotDisabled(direction) || blocked && !c.readOnly,
      attributes: {
        ...fieldAttributes,
        'aria-label': direction > 0 ? w.incrementLabel : w.decrementLabel,
        'aria-controls': w.id,
        'tabindex': '-1',
        if (blocked) 'aria-disabled': 'true',
        if (blocked) 'data-disabled': '',
        if (owner.atBound(direction)) 'data-at-bound': '',
        'style': '--hold-delay:400ms;-webkit-touch-callout:none;user-select:none;-webkit-user-select:none;touch-action:manipulation',
        'data-slot': direction > 0
            ? 'number-input-increment'
            : 'number-input-decrement',
      },
      events: {
        'pointerdown': (event) {
          final button = event.currentTarget as web.HTMLElement;
          stepper.start(
            event as web.PointerEvent,
            disabled: () =>
                button.matches(':disabled') ||
                slotDisabled(direction) ||
                !owner.canStep(direction),
            step: step,
            end: () => owner.endPress(reason),
            mouseFocus: () => el?.focus(web.FocusOptions(preventScroll: true)),
          );
        },
        'click': (event) {
          final e = event as web.MouseEvent;
          if (e.detail == 0 &&
              !e.defaultPrevented &&
              !slotDisabled(direction) &&
              !(e.currentTarget as web.Element).matches(':disabled') &&
              owner.canStep(direction)) {
            InputSource.run(e, () {
              step(e);
              owner.endPress(reason);
            });
          }
        },
      },
      [.text(direction > 0 ? '+' : '−')],
    );
  }

  @override
  Component build(BuildContext context) {
    final m = component.controller;
    observation.bind(
      SdkObservationScope.of(context, placement: observation),
      m,
      component: 'number-input',
      extraActions: m.observationActions,
      key: 'value',
      action: 'setValue',
      read: () => m.value,
      write: m.setValue,
      locked: () => m.locked || kIsWeb && el?.matches(':disabled') == true,
      label: component.label,
    );

    final w = component;
    return div(
      attributes: {'data-slot': 'number-input-root', ...fieldAttributes},
      [
        if (w.scrubLabel != null)
          SdkNumberScrubArea(
            controller: c,
            vertical: w.verticalScrub,
            pixelsPerStep: w.pixelsPerStep,
            child: Component.text(w.scrubLabel!),
          ),
        stepButton(-1),
        input(
          key: editor,
          id: w.id,
          type: InputType.text,
          value: c.text,
          disabled: c.disabled,
          attributes: {
            ...fieldAttributes,
            'role': 'spinbutton',
            'aria-label': w.label,
            'inputmode': c
                .inputMode(
                  ios: kIsWeb && isIOS,
                  android:
                      kIsWeb &&
                      web.window.navigator.userAgent.contains('Android'),
                )
                .name,
            'autocomplete': 'off',
            'autocorrect': 'off',
            'spellcheck': 'false',
            'data-slot': 'number-input-control',
            if (c.min.isFinite) 'aria-valuemin': '${c.min}',
            if (c.max.isFinite) 'aria-valuemax': '${c.max}',
            if (c.value != null) 'aria-valuenow': c.formValue,
            if (c.value != null) 'aria-valuetext': c.display(c.value),
            if (c.readOnly) 'readonly': '',
            if (w.required) 'required': '',
            if (w.form != null) 'form': w.form!,
          },
          events: {
            'beforeinput': (event) {
              final e = event as web.InputEvent, input = el;
              if (input == null ||
                  e.isComposing ||
                  e.data == null ||
                  !e.inputType.startsWith('insert')) {
                return;
              }
              final next = input.value.replaceRange(
                input.selectionStart ?? input.value.length,
                input.selectionEnd ?? input.value.length,
                e.data!,
              );
              if (!c.acceptsDraft(next)) e.preventDefault();
            },
            'input': (event) {
              if (!composing && !isComposingInput(event)) c.type(el!.value);
            },
            'compositionstart': (_) => composing = true,
            'compositionend': (_) {
              composing = false;
              c.type(el!.value);
            },
            'focus': (_) {
              final input = el, owner = c;
              if (input == null) return;
              focusNumberEditor(input, () => owner, () {
                if (mounted && c == owner) owner.setFocused(true);
              });
            },
            'blur': (event) {
              // Chrome blurs a focused field as it leaves the page, in the
              // middle of a render. Commit once the render is done, and not
              // at all if the field left. A script's blur commits at once.
              void leave() {
                c.commitText();
                c.setFocused(false);
              }

              if (!event.isTrusted) {
                leave();
                return;
              }
              scheduleMicrotask(() {
                if (mounted) leave();
              });
            },
            'keydown': (event) {
              // A keydown with no key, like the one autofill sends, isn't a key.
              if (!isKeyEvent(event)) return;
              final e = event as web.KeyboardEvent;
              if (e.metaKey || e.ctrlKey || composing || isComposingKey(e)) {
                return;
              }
              if (c.key(e.key, shift: e.shiftKey, alt: e.altKey)) {
                e.preventDefault();
              }
            },
            'keyup': (_) => c.endInteraction(only: NumberInputReason.stepKey),
            'wheel': (event) {
              final e = event as web.WheelEvent;
              if (!c.wheel ||
                  c.locked ||
                  web.document.activeElement != el ||
                  e.ctrlKey ||
                  e.deltaY == 0 ||
                  e.deltaX.abs() > e.deltaY.abs()) {
                return;
              }
              e.preventDefault();
              c.stepBy(
                e.deltaY < 0 ? 1 : -1,
                size: e.shiftKey
                    ? NumberStep.large
                    : e.altKey
                    ? NumberStep.small
                    : NumberStep.normal,
                reason: NumberInputReason.wheel,
              );
              wheel?.cancel();
              wheel = Timer(
                const Duration(milliseconds: 300),
                () => c.endInteraction(only: NumberInputReason.wheel),
              );
            },
          },
        ),
        stepButton(1),
        input(
          key: formInput,
          id: '${w.id}-form-value',
          type: InputType.hidden,
          name: w.name,
          value: c.formValue,
          disabled: c.disabled,
          attributes: {
            'data-slot': 'number-input-hidden-input',
            if (w.form != null) 'form': w.form!,
          },
        ),
      ],
    );
  }
}

class SdkNumberScrubArea extends StatefulComponent {
  const SdkNumberScrubArea({
    super.key,
    required this.controller,
    required this.child,
    this.vertical = false,
    this.pixelsPerStep = 2,
  });
  final NumberInputController controller;
  final Component child;
  final bool vertical;
  final double pixelsPerStep;
  @override
  State<SdkNumberScrubArea> createState() => _ScrubArea();
}

class _ScrubArea extends State<SdkNumberScrubArea> {
  NumberScrubSession? session;
  web.HTMLElement? handle;
  int? pointer;
  double x = 0, y = 0, originX = 0, originY = 0;
  bool dragged = false, requested = false, locked = false;
  double distance = 0;
  NumberStep size = NumberStep.normal;
  int? frame;
  bool disposing = false;
  late final drag = DomDragSession(
    thresholded: true,
    move: move,
    end: (cancelled) => finish(click: !cancelled),
  );
  late final preventSelection = ((web.Event e) => e.preventDefault()).toJS;

  void flush() {
    final delta = distance;
    distance = 0;
    session?.move(delta, size: size);
  }

  bool move(web.PointerEvent e) {
    final active = session;
    if (active == null) return false;
    locked = web.document.pointerLockElement == handle;
    final dx = locked ? e.movementX.toDouble() : e.viewportX - x;
    final dy = locked ? e.movementY.toDouble() : e.viewportY - y;
    if (locked) {
      x = (x + dx) % web.window.innerWidth;
      y = (y + dy) % web.window.innerHeight;
    } else {
      x = e.viewportX;
      y = e.viewportY;
    }
    dragged |= locked || isDrag(x - originX, y - originY);
    if (dragged && e.pointerType == 'mouse' && !requested) {
      requested = true;
      requestLock(handle!, active);
    }
    size = e.shiftKey
        ? NumberStep.large
        : e.altKey
        ? NumberStep.small
        : NumberStep.normal;
    distance += component.vertical ? -dy : dx;
    frame ??= web.window.requestAnimationFrame(
      ((num _) {
        frame = null;
        flush();
        if (locked && mounted) setState(() {});
      }).toJS,
    );
    return dragged;
  }

  void finish({bool click = false}) {
    final active = session;
    if (active == null) return;
    if (frame case final id?) web.window.cancelAnimationFrame(id);
    frame = null;
    flush();
    session = null;
    web.document.removeEventListener('selectstart', preventSelection);
    if (handle != null && web.document.pointerLockElement == handle) {
      web.document.exitPointerLock();
    }
    if (pointer != null && handle?.hasPointerCapture(pointer!) == true) {
      handle!.releasePointerCapture(pointer!);
    }
    handle = null;
    pointer = null;
    locked = false;
    requested = false;
    active.finish(focusOnClick: click, dragged: dragged);
    if (!disposing && mounted) setState(() {});
  }

  Future<void> requestLock(
    web.HTMLElement element,
    NumberScrubSession active,
  ) async {
    try {
      await element.requestPointerLock().toDart;
      if ((!mounted || session != active) &&
          web.document.pointerLockElement == element) {
        web.document.exitPointerLock();
      }
    } catch (_) {
      // Pointer capture continues when the browser declines pointer lock.
    }
  }

  late final lockChanged = ((web.Event _) {
    if (handle == null) return;
    if (web.document.pointerLockElement == handle) {
      locked = true;
      if (mounted) setState(() {});
    } else if (locked) {
      drag.cancel();
    }
  }).toJS;
  @override
  void initState() {
    super.initState();
    if (kIsWeb) web.document.addEventListener('pointerlockchange', lockChanged);
  }

  @override
  void didUpdateComponent(SdkNumberScrubArea old) {
    super.didUpdateComponent(old);
    if (old.controller != component.controller && kIsWeb) {
      distance = 0;
      drag.cancel();
    }
  }

  @override
  void dispose() {
    disposing = true;
    distance = 0;
    if (kIsWeb) {
      web.document.removeEventListener('pointerlockchange', lockChanged);
      drag.dispose();
    }
    super.dispose();
  }

  @override
  Component build(BuildContext context) => span(
    attributes: {
      'data-slot': 'number-input-scrub-area',
      'style':
          'touch-action:none;user-select:none;cursor:${component.vertical ? "ns-resize" : "ew-resize"}',
      if (session != null) 'data-scrubbing': '',
    },
    events: {
      'pointerdown': (event) {
        final e = event as web.PointerEvent;
        drag.start(e, () {
          final active = component.controller.beginScrub(
            pixelsPerStep: component.pixelsPerStep,
          );
          if (active == null) return false;
          session = active;
          dragged = false;
          pointer = e.pointerId;
          x = originX = e.viewportX;
          y = originY = e.viewportY;
          handle = e.currentTarget as web.HTMLElement;
          try {
            capturePointer(handle!, e.pointerId);
          } catch (_) {
            // Document listeners also follow pointers without native capture.
          }
          web.document.addEventListener('selectstart', preventSelection);
          e.preventDefault();
          setState(() {});
          return true;
        });
      },
    },
    [
      component.child,
      if (session != null)
        SdkPortal(
          container: 'body',
          child: span(
            attributes: {
              'data-slot': 'number-input-scrub-area-cursor',
              'aria-hidden': 'true',
              'style':
                  'position:fixed;left:0;top:0;pointer-events:none;z-index:2147483647;'
                  '${locked ? "translate:${x}px ${y}px" : "visibility:hidden"}',
            },
            [Component.text(component.vertical ? '↕' : '↔')],
          ),
        ),
    ],
  );
}
