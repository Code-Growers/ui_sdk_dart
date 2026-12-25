import 'client_render.dart';
import 'pointer_position.dart';
import 'fieldset_state.dart';
import 'dom_tree.dart' show hasTreeFocus;
import 'input_event.dart';
import 'primitive.dart' show SdkObservationScope;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

class SdkOtpInput extends StatefulComponent {
  const SdkOtpInput({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.name,
    this.form,
    this.required = false,
    this.inputMode,
    this.inputAttributes = const {},
    this.autoComplete = 'one-time-code',
    this.textAlign = 'start',
    this.slotBuilder,
    this.groupStarts = const [],
    this.separatorBuilder,
  });
  final String id, label, autoComplete, textAlign;
  final String? name, form, inputMode;

  /// Attributes for the native editor, including ARIA state and field references.
  final Map<String, String> inputAttributes;
  final bool required;
  final OtpController controller;
  final Component Function(int, OtpSlot)? slotBuilder;

  /// Zero-based slot indexes that start another group. Duplicates and indexes
  /// outside the code are ignored.
  final List<int> groupStarts;

  /// Builds the separator before the given slot. Defaults to an en dash.
  final Component Function(int)? separatorBuilder;

  @override
  State<SdkOtpInput> createState() => _OtpState();
}

class _OtpState extends State<SdkOtpInput> with FieldsetState<SdkOtpInput> {
  @override
  web.HTMLElement? get fieldsetControl => el;
  bool get disabled => c.disabled || fieldsetDisabled;

  final observation = ValueObservationBinding<String>();
  OtpController get c => component.controller;
  final editorKey = GlobalNodeKey<web.HTMLInputElement>();
  web.HTMLInputElement? get el => editorKey.currentNode;
  int request = 0;
  bool composing = false, pushBadge = false;
  web.MutationObserver? badgeObserver;
  late final resize = ((web.Event _) => checkBadge()).toJS;
  void checkBadge() {
    if (!mounted) return;
    final root = el?.parentElement;
    final badge = web.document.querySelector(
      '[data-lastpass-icon-root],com-1password-button,[data-dashlanecreated]',
    );
    final next =
        root != null &&
        badge != null &&
        root.getBoundingClientRect().right + 40 <= web.window.innerWidth;
    if (next != pushBadge) setState(() => pushBadge = next);
  }

  void watchBadge(bool focused) {
    badgeObserver?.disconnect();
    web.window.removeEventListener('resize', resize);
    if (focused) {
      final observer = badgeObserver ??= web.MutationObserver(
        (() {
          checkBadge();
        }).toJS,
      );
      final body = web.document.body;
      if (body != null) {
        observer.observe(
          body,
          web.MutationObserverInit(childList: true, subtree: true),
        );
      }
      web.window.addEventListener('resize', resize);
      checkBadge();
    } else if (pushBadge) {
      setState(() => pushBadge = false);
    }
  }

  String? validationPattern(bool tooShort) {
    if (!tooShort) return '${c.characterClass}{${c.length}}';
    return c.customPattern == null ? '${c.characterClass}*' : null;
  }

  void sync() {
    final input = el;
    if (input == null || composing) return;
    if (input.value != c.editingValue) input.value = c.editingValue;
    final pattern = validationPattern(input.validity.tooShort);
    if (input.getAttribute('pattern') != pattern) {
      if (pattern == null) {
        input.removeAttribute('pattern');
      } else {
        input.setAttribute('pattern', pattern);
      }
    }
    if (c.focused &&
        (input.selectionStart != c.editingSelection.start ||
            input.selectionEnd != c.editingSelection.end)) {
      input.setSelectionRange(c.editingSelection.start, c.editingSelection.end);
    }
  }

  void refresh() {
    if (kIsWeb) {
      if (request != c.focusRequest) {
        request = c.focusRequest;
        el?.focus();
      }
      sync();
    }
    setState(() {});
  }

  bool afterDelete = false;
  void read() {
    final input = el;
    if (input != null && c.focused && !composing) {
      c.selectNative(
        input.selectionStart ?? 0,
        input.selectionEnd ?? 0,
        afterDelete: afterDelete,
      );
      // A caret mapped onto the selection the code already had changes no
      // state, so the editor takes it here.
      sync();
    }
  }

  void edit(OtpReason reason, {bool deleting = false}) {
    final input = el;
    if (input == null || composing) return;
    if (input.matches(':disabled,[readonly]')) {
      sync();
      return;
    }
    final text = input.value;
    if (text != c.editingValue) {
      c.edit(
        text,
        input.selectionStart ?? text.length,
        reason: reason,
        deleting: deleting,
      );
    }
    sync();
  }

  void Function()? acceptInsertion;
  void insert(String text, OtpReason reason) {
    final input = el;
    if (input == null || input.matches(':disabled,[readonly]')) return;
    read();
    final next = c.insertion(text);
    if (next == null || next.value == c.editingValue) return;
    var handled = false;
    acceptInsertion = () {
      if (handled) return;
      handled = true;
      c.edit(next.value, next.caret, reason: reason);
      sync();
    };
    try {
      // Use the focused editor's native transaction so Undo restores the old code.
      if (hasTreeFocus(input)) {
        input.setSelectionRange(0, input.value.length);
        input.ownerDocument?.execCommand('insertText', false, next.value);
      }
      if (!handled) {
        input.value = next.value;
        input.dispatchEvent(
          web.Event('input', web.EventInit(bubbles: true, composed: true)),
        );
      }
    } finally {
      acceptInsertion = null;
    }
  }

  String pointerType = '';

  void pressSlot(web.MouseEvent event, {bool mouseDown = false}) {
    final input = el;
    if (input == null || input.matches(':disabled')) return;
    for (var i = 0; i < c.length; i++) {
      final slot = input.ownerDocument?.getElementById(
        '${component.id}-slot-$i',
      );
      final rect = slot?.getBoundingClientRect();
      if (rect == null ||
          event.viewportX < rect.left ||
          event.viewportX >= rect.right ||
          event.viewportY < rect.top ||
          event.viewportY >= rect.bottom) {
        continue;
      }
      if (mouseDown) event.preventDefault();
      c.pressSlot(i);
      return;
    }
  }

  late final reset = ((web.Event event) {
    if (event.target != el?.form) return;
    scheduleMicrotask(() {
      if (mounted && !event.defaultPrevented) {
        c.reset();
        sync();
      }
    });
  }).toJS;
  late final selection = ((web.Event _) {
    if (web.document.activeElement == el) read();
  }).toJS;
  @override
  void initState() {
    super.initState();
    request = c.focusRequest;
    if (rendersOnClient(context)) c.addListener(refresh);
    if (kIsWeb) {
      context.binding.addPostFrameCallback(() {
        if (!mounted) return;
        final input = el;
        if (input == null) return;
        if (!c.controlled && input.value.isNotEmpty && input.value != c.value) {
          c.edit(input.value, input.value.length, reason: OtpReason.restore);
        }
        sync();
      });
      web.document.addEventListener('reset', reset, true.toJS);
      web.document.addEventListener('selectionchange', selection);
    }
  }

  @override
  void didUpdateComponent(SdkOtpInput old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(refresh);
      request = c.focusRequest;
      if (rendersOnClient(context)) c.addListener(refresh);
      if (kIsWeb) {
        context.binding.addPostFrameCallback(() {
          if (mounted) sync();
        });
      }
    }
  }

  @override
  void dispose() {
    observation.dispose();
    c.removeListener(refresh);
    if (kIsWeb) {
      badgeObserver?.disconnect();
      web.window.removeEventListener('resize', resize);
      web.document.removeEventListener('reset', reset, true.toJS);
      web.document.removeEventListener('selectionchange', selection);
    }
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    observation.bind(
      SdkObservationScope.of(
        context,
        placement: observation,
        attributes: component.inputAttributes,
      ),
      c,
      component: 'otp-input',
      key: 'value',
      action: 'setValue',
      extraActions: () => {'clear': (args) => args.isEmpty && c.clear()},
      label: component.label,
      read: () => c.value,
      write: c.setValue,
      locked: () => true,
    );

    final w = component, slots = c.slots;
    final state = {
      if (c.complete) 'data-complete': '',
      if (c.value.isNotEmpty) 'data-filled': '',
      if (c.focused && !disabled) 'data-focused': '',
      if (disabled) 'data-disabled': '',
    };
    return div(
      attributes: {
        'data-slot': 'otp-input-root',
        'style': 'position:relative;display:inline-flex',
        ...state,
      },
      [
        for (final group in c.slotGroups(w.groupStarts)) ...[
          if (group.start > 0)
            span(
              attributes: {
                'data-slot': 'otp-input-separator',
                'aria-hidden': 'true',
                if (disabled) 'data-disabled': '',
              },
              [w.separatorBuilder?.call(group.start) ?? Component.text('–')],
            ),
          div(
            attributes: {
              'aria-hidden': 'true',
              'data-slot': 'otp-input-group',
              ...state,
              'style': 'display:flex',
            },
            [
              for (var i = group.start; i < group.end; i++)
                span(
                  id: '${w.id}-slot-$i',
                  attributes: {
                    'data-slot': 'otp-input-slot',
                    'aria-hidden': 'true',
                    if (slots[i].character != null) 'data-filled': '',
                    if (disabled) 'data-disabled': '',
                    if (slots[i].active && !disabled) 'data-active': '',
                    if (slots[i].caret && !disabled) ...{
                      'data-caret': '',
                      'data-fake-caret': '',
                    },
                  },
                  [
                    w.slotBuilder?.call(i, slots[i]) ??
                        Component.text(slots[i].character ?? '\u00a0'),
                  ],
                ),
            ],
          ),
        ],
        input(
          key: editorKey,
          id: w.id,
          type: InputType.text,
          name: w.name,
          value: c.editingValue,
          disabled: c.disabled,
          attributes: {
            'aria-label': w.label,
            ...w.inputAttributes,
            'data-slot': 'otp-input-control',
            ...state,
            'style':
                'position:absolute;inset:0;width:${pushBadge ? 'calc(100% + 40px)' : '100%'};${pushBadge ? 'clip-path:inset(0 40px 0 0);' : ''}height:100%;opacity:0;text-align:${w.textAlign};box-sizing:border-box',
            'autocorrect': 'off',
            'autocapitalize': 'off',
            'spellcheck': 'false',
            'autocomplete': w.autoComplete,
            'inputmode':
                w.inputMode ??
                (c.pattern == OtpPattern.digits && c.customPattern == null
                    ? 'numeric'
                    : 'text'),
            'maxlength': '${c.length}',
            'minlength': '${c.length}',
            if (validationPattern(kIsWeb && el?.validity.tooShort == true)
                case final pattern?)
              'pattern': pattern,
            if (w.form != null) 'form': w.form!,
            if (w.required) 'required': '',
            if (c.readOnly) 'readonly': '',
          },
          events: {
            'focus': (_) {
              watchBadge(true);
              c.didFocus(true);
              sync();
            },
            'blur': (_) {
              watchBadge(false);
              c.didFocus(false);
            },
            'compositionstart': (_) => composing = true,
            'compositionend': (_) {
              composing = false;
              edit(OtpReason.input);
            },
            'input': (event) {
              if (acceptInsertion case final accept?) {
                accept();
                return;
              }
              if (isComposingInput(event)) return;
              final type = event.isA<web.InputEvent>()
                  ? (event as web.InputEvent).inputType
                  : null;
              afterDelete = type?.startsWith('delete') ?? false;
              edit(switch (type) {
                'historyUndo' => OtpReason.undo,
                'historyRedo' => OtpReason.redo,
                _ => OtpReason.input,
              }, deleting: type?.startsWith('delete') ?? false);
            },
            'paste': (event) {
              final text = (event as web.ClipboardEvent).clipboardData?.getData(
                'text/plain',
              );
              if (text == null || text.isEmpty || disabled || c.readOnly) {
                return;
              }
              event.preventDefault();
              insert(text, OtpReason.paste);
            },
            'beforeinput': (event) {
              final e = event as web.InputEvent;
              if (acceptInsertion != null ||
                  e.isComposing ||
                  composing ||
                  !e.cancelable ||
                  e.inputType == 'insertFromPaste') {
                return;
              }
              final text = e.data;
              if (text == null || !e.inputType.startsWith('insert')) return;
              final clean = c.normalizeInsertion(text);
              if (clean == null) {
                e.preventDefault();
                return;
              }
              if (clean != text || text.length > 1) {
                e.preventDefault();
                insert(text, OtpReason.input);
              }
            },
            'pointerdown': (event) =>
                pointerType = (event as web.PointerEvent).pointerType,
            'mousedown': (event) {
              final e = event as web.MouseEvent;
              if (pointerType == 'mouse' && e.button == 0) {
                pressSlot(e, mouseDown: true);
              }
            },
            'click': (event) {
              if (pointerType != 'mouse') pressSlot(event as web.MouseEvent);
            },
            'keydown': (event) {
              // A keydown with no key, like the one autofill sends, isn't a key.
              if (!isKeyEvent(event)) return;
              final e = event as web.KeyboardEvent;
              if (disabled ||
                  composing ||
                  e.altKey ||
                  e.shiftKey ||
                  e.ctrlKey ||
                  e.metaKey ||
                  e.isComposing) {
                return;
              }
              if (c.key(
                e.key,
                rtl: web.window.getComputedStyle(el!).direction == 'rtl',
              )) {
                e.preventDefault();
                sync();
              }
            },
          },
        ),
      ],
    );
  }
}
