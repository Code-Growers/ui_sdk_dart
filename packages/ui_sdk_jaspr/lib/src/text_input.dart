import 'client_render.dart';
import 'dom_observation.dart' show sensitiveObservationInput;
import 'input_source.dart';
import 'input_event.dart';
import 'primitive.dart' show SdkObservationScope, stopMarkedBehindModal;
import 'controller_view.dart';
import 'fieldset_state.dart';
import 'textarea_size.dart';
import 'text_value_writes.dart';
import 'dom_tree.dart' show elementInTree;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

class SdkInput extends StatefulComponent {
  const SdkInput({
    super.key,
    required this.id,
    required this.controller,
    this.label,
    this.name,
    this.form,
    this.placeholder,
    this.disabled = false,
    this.readOnly = false,
    this.secret = false,
    this.required = false,
    this.multiline = false,
    this.autoResize = false,
    this.submitShortcut,
    this.onSubmitted,
    this.attributes = const {},
    this.type = InputType.text,
    this.onInvalid,
    this.onValidityChange,
    this.onReset,
    this.autocomplete,
  });
  final String id;
  final InputController controller;
  final bool secret;
  final String? label, name, form, placeholder, autocomplete;
  final bool disabled, readOnly, required, multiline;
  final TextareaSubmitShortcut? submitShortcut;
  final bool autoResize;
  final void Function(String)? onSubmitted;
  final InputType type;
  final Map<String, String> attributes;
  final void Function(String message)? onInvalid, onValidityChange;
  final void Function()? onReset;
  @override
  State<SdkInput> createState() => _InputState();
}

/// The server markup and a browser restoring the form may disagree with the
/// default, and the browser may change a default on its way in, like a
/// number's letters or a single-line field's newlines. An uncontrolled
/// [controller] takes what the bound [field] holds. A field with no text,
/// even in its markup, never had the default, so it's written first.
void readBackDefault(web.HTMLElement field, InputController controller) {
  final String markup;
  final String value;
  if (field.isA<web.HTMLInputElement>()) {
    final input = field as web.HTMLInputElement;
    if (input.type == 'file') return;
    if (input.value.isEmpty && input.defaultValue.isEmpty) {
      input.value = controller.value;
    }
    markup = input.defaultValue;
    value = input.value;
  } else if (field.isA<web.HTMLTextAreaElement>()) {
    final area = field as web.HTMLTextAreaElement;
    if (area.value.isEmpty && area.defaultValue.isEmpty) {
      area.value = controller.value;
    }
    markup = area.defaultValue;
    value = area.value;
  } else {
    return;
  }
  if (value == controller.value) return;
  if (!controller.controlled) {
    controller.syncValue(value);
  } else if (value != markup && !field.matches(':disabled, [readonly]')) {
    controller.setValue(value, reason: InputReason.input);
  }
}

// A composed input group can clear a nested SDK editor through its controller,
// preserving the clear reason, controlled values and change vetoes.
final _editors = Expando<_InputState>();

class _InputState extends State<SdkInput> {
  final source = InputSource();
  final editorKey = GlobalNodeKey<web.HTMLElement>();
  final observation = InputObservationBinding();
  ObservationRegistry? registry;
  void observe() {
    // It stays private while the page shows it as text.
    if (component.type == InputType.password) {
      component.controller.notePassword();
    }
    observation.bind(
      registry,
      component.controller,
      component: component.controller is PasswordController
          ? 'password-input'
          : component.multiline
          ? 'textarea'
          : 'input',
      label: component.label,
      resolveSecret: () => sensitiveObservationInput(node),
      resolvePlaceholder: () => kIsWeb
          ? node?.getAttribute('placeholder')
          : component.placeholder ?? component.attributes['placeholder'],
      locked: () =>
          component.disabled ||
          component.readOnly ||
          (kIsWeb && node?.matches(':disabled, [readonly]') == true),
      secret:
          component.secret ||
          component.type == InputType.password ||
          sensitiveAutofill((component.autocomplete ?? '').split(' ')),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    registry = SdkObservationScope.of(
      context,
      placement: observation,
      anchor: () => editorKey.currentNode,
    );
    if (kIsWeb) {
      stopMarkedBehindModal(observation, () => editorKey.currentNode);
    }
    observe();
  }

  web.HTMLElement? get node => editorKey.currentNode;
  web.HTMLFormElement? get owner => component.multiline
      ? (node as web.HTMLTextAreaElement?)?.form
      : (node as web.HTMLInputElement?)?.form;
  String get message => component.multiline
      ? (node as web.HTMLTextAreaElement).validationMessage
      : (node as web.HTMLInputElement).validationMessage;
  MeasuredTextarea? sizing;
  web.HTMLElement? registered;
  void registerEditor() {
    if (!mounted || registered == node) return;
    if (registered case final old?) _editors[old] = null;
    registered = node;
    if (registered case final field?) _editors[field] = this;
  }

  void updateSizing() {
    if (!mounted) return;
    final el = node;
    if (el == null ||
        !component.multiline ||
        !component.autoResize ||
        web.CSS.supports('field-sizing', 'content')) {
      sizing?.dispose();
      sizing = null;
    } else if (sizing?.area != el) {
      sizing?.dispose();
      sizing = MeasuredTextarea(el as web.HTMLTextAreaElement);
    } else {
      sizing!.fit();
    }
  }

  String? composingDraft;
  void sync() {
    composingDraft = null;
    if (kIsWeb && node != null) {
      final v = component.controller.value;
      if (component.multiline) {
        final el = node as web.HTMLTextAreaElement;
        if (el.value != v) el.value = v;
      } else {
        final el = node as web.HTMLInputElement;
        if (el.value != v) el.value = v;
      }
    }
    setState(() {});
    if (sizing != null) context.binding.addPostFrameCallback(updateSizing);
  }

  late final formEvent = ((web.Event event) {
    if (event.target != owner) return;
    if (event.type == 'reset') {
      scheduleMicrotask(() {
        if (!mounted || event.defaultPrevented) return;
        component.controller.reset();
        sync();
        sizing?.fit();
        component.onReset?.call();
      });
    } else if (component.controller case final PasswordController pwd) {
      pwd.setVisible(false, reason: PasswordReason.submit);
    }
  }).toJS;
  late final hide = ((web.Event _) {
    if (component.controller case final PasswordController c) {
      c.setVisible(false, reason: PasswordReason.pageHidden);
    }
  }).toJS;
  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) component.controller.addListener(sync);
    if (kIsWeb) {
      source.attach();
      context.binding.addPostFrameCallback(registerEditor);
      context.binding.addPostFrameCallback(() {
        final field = node;
        if (mounted && field != null) {
          readBackDefault(field, component.controller);
        }
      });
      if (component.multiline && component.autoResize) {
        context.binding.addPostFrameCallback(updateSizing);
      }
      web.document.addEventListener('reset', formEvent, true.toJS);
      web.document.addEventListener('submit', formEvent, true.toJS);
      web.window.addEventListener('pagehide', hide);
    }
  }

  @override
  void didUpdateComponent(SdkInput old) {
    super.didUpdateComponent(old);
    observe();
    if (kIsWeb && old.multiline != component.multiline) {
      context.binding.addPostFrameCallback(registerEditor);
    }
    if (kIsWeb &&
        (sizing != null || component.multiline && component.autoResize)) {
      context.binding.addPostFrameCallback(updateSizing);
    }
    if (old.controller != component.controller) {
      composingDraft = null;
      old.controller.removeListener(sync);
      if (rendersOnClient(context)) component.controller.addListener(sync);
    }
  }

  @override
  void dispose() {
    if (registered case final field?) _editors[field] = null;
    sizing?.dispose();
    if (kIsWeb) source.dispose();
    observation.dispose();
    component.controller.removeListener(sync);
    if (kIsWeb) {
      web.document.removeEventListener('reset', formEvent, true.toJS);
      web.document.removeEventListener('submit', formEvent, true.toJS);
      web.window.removeEventListener('pagehide', hide);
    }
    super.dispose();
  }

  void edit(web.Event event) {
    final w = component, c = w.controller;
    final el = event.currentTarget as web.HTMLElement;
    final area = w.multiline ? el as web.HTMLTextAreaElement : null;
    final input = w.multiline ? null : el as web.HTMLInputElement;
    final text = area?.value ?? input!.value;
    final composing = isComposingInput(event);
    composingDraft = null;
    if (!w.disabled && !w.readOnly) {
      InputSource.run(
        event,
        () => c.setValue(text, reason: InputReason.input, composing: composing),
      );
    }
    if (text != c.value) {
      if (composing && !w.disabled && !w.readOnly) {
        composingDraft = text;
      } else {
        final selection = area?.selectionStart ?? input?.selectionStart;
        sync();
        if (selection != null) {
          final caret = (selection - text.length + c.value.length).clamp(
            0,
            c.value.length,
          );
          area?.setSelectionRange(caret, caret);
          input?.setSelectionRange(caret, caret);
        }
      }
    }
    sizing?.fit();
    w.onValidityChange?.call(message);
  }

  @override
  Component build(BuildContext context) {
    final w = component, c = w.controller;
    final attrs = {
      ...w.attributes,
      if (w.multiline && w.autoResize)
        'style': "${w.attributes['style'] ?? ''};field-sizing:content",

      if (w.label != null) 'aria-label': w.label!,
      if (w.required) 'required': '',
      if (w.readOnly) 'readonly': '',
      if (w.form != null) 'form': w.form!,
      if (w.autocomplete != null) 'autocomplete': w.autocomplete!,
      if (w.placeholder != null) 'placeholder': w.placeholder!,
      if (c.filled) 'data-filled': '',
    };
    final events = <String, EventCallback>{
      if (w.multiline && w.submitShortcut != null)
        'keydown': (event) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(event)) return;
          final key = event as web.KeyboardEvent;
          if (key.key != 'Enter' ||
              key.defaultPrevented ||
              w.disabled ||
              (w.onSubmitted == null && owner == null)) {
            return;
          }
          final apple = RegExp('Mac|iPhone|iPad|iPod')
              .hasMatch(web.window.navigator.platform);
          if (!w.submitShortcut!.matches(
            shift: key.shiftKey,
            modifier: apple ? key.metaKey : key.ctrlKey,
            alt: key.altKey,
            // Safari ends a composition with isComposing false and key code 229.
            composing: isComposingKey(key),
          )) {
            return;
          }
          key.preventDefault();
          if (w.onSubmitted case final submit?) {
            submit(c.value);
          } else {
            owner?.requestSubmit();
          }
        },
      'invalid': (_) => w.onInvalid?.call(message),
      'input': edit,
      'compositionend': edit,
    };
    if (w.multiline) {
      return textarea(
        key: editorKey,
        id: w.id,
        name: w.name,
        attributes: attrs,
        disabled: w.disabled,
        events: events,
        [.text(composingDraft ?? c.value)],
      );
    }
    return input(
      key: editorKey,
      id: w.id,
      name: w.name,
      type: w.type,
      value: composingDraft ?? c.value,
      disabled: w.disabled,
      attributes: attrs,
      events: events,
    );
  }
}

class SdkPasswordInput extends StatelessComponent {
  const SdkPasswordInput({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.name,
    this.form,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.showLabel = 'Show password',
    this.hideLabel = 'Hide password',
    this.autocomplete = 'current-password',
  });
  final String id, label, showLabel, hideLabel, autocomplete;
  final String? name, form;
  final PasswordController controller;
  final bool disabled, readOnly, required;
  @override
  Component build(BuildContext context) => ControllerView(
    controller: controller,
    builder: () => div(
      attributes: {
        'data-slot': 'password-input-root',
        if (controller.visible) 'data-visible': '',
      },
      [
        SdkInput(
          id: id,
          label: label,
          controller: controller,
          name: name,
          form: form,
          type: controller.visible ? InputType.text : InputType.password,
          disabled: disabled,
          readOnly: readOnly,
          required: required,
          autocomplete: autocomplete,
        ),
        button(
          type: ButtonType.button,
          disabled: disabled,
          attributes: {
            'data-slot': 'password-input-toggle',
            'aria-controls': id,
            'aria-pressed': '${controller.visible}',
          },
          events: {'mousedown': (e) => e.preventDefault()},
          onClick: () => controller.toggleVisible(),
          [.text(controller.visible ? hideLabel : showLabel)],
        ),
      ],
    ),
  );
}

class SdkInputGroup extends StatelessComponent {
  const SdkInputGroup({
    super.key,
    required this.input,
    this.clearLabel = 'Clear',
    this.prefix,
    this.suffix,
  });
  final SdkInput input;
  final Component? prefix, suffix;
  final String clearLabel;

  /// Groups the first native input or textarea inside custom content.
  static Component wrap(
    Component child, {
    Key? key,
    String clearLabel = 'Clear',
  }) => _InputGroup(key: key, child: child, clearLabel: clearLabel);

  @override
  Component build(BuildContext context) => _InputGroup(
    initial: input,
    child: input,
    clearLabel: clearLabel,
    prefix: prefix,
    suffix: suffix,
  );
}

class _InputGroup extends StatefulComponent {
  const _InputGroup({
    super.key,
    required this.child,
    required this.clearLabel,
    this.initial,
    this.prefix,
    this.suffix,
  });
  final Component child;
  final SdkInput? initial;
  final String clearLabel;
  final Component? prefix, suffix;
  @override
  State<_InputGroup> createState() => _InputGroupState();
}

class _InputGroupState extends State<_InputGroup>
    with FieldsetState<_InputGroup> {
  final root = GlobalNodeKey<web.HTMLElement>();
  web.HTMLElement? editor;
  @override
  web.HTMLElement? get fieldsetControl => root.currentNode;
  web.MutationObserver? observer;
  void Function()? unwatch;
  ({bool filled, bool disabled, bool readOnly})? flags;
  void read() {
    final field = editor;
    final next = (
      filled:
          field != null &&
          (field.isA<web.HTMLInputElement>()
                  ? (field as web.HTMLInputElement).value
                  : (field as web.HTMLTextAreaElement).value)
              .isNotEmpty,
      disabled: field?.matches(':disabled') ?? false,
      readOnly: field?.hasAttribute('readonly') ?? false,
    );
    if (flags != next && mounted) setState(() => flags = next);
  }

  void bindEditor() {
    if (!mounted) return;
    final group = root.currentNode;
    if (group == null) return;
    final id = component.initial?.id;
    final found = id == null
        ? group.querySelector('input:not([type=hidden]),textarea')
        : elementInTree(group, id);
    final next = group.contains(found) ? found as web.HTMLElement? : null;
    if (next != editor) {
      unwatch?.call();
      editor = next;
      unwatch = next == null ? null : watchTextWrites(next, read);
    }
    read();
  }

  late final reset = ((web.Event event) {
    final field = editor;
    if (field == null) return;
    final owner = field.isA<web.HTMLInputElement>()
        ? (field as web.HTMLInputElement).form
        : (field as web.HTMLTextAreaElement).form;
    if (event.target == owner) {
      scheduleMicrotask(() {
        if (mounted && !event.defaultPrevented) read();
      });
    }
  }).toJS;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) return;
    web.document.addEventListener('reset', reset, true.toJS);
    context.binding.addPostFrameCallback(() {
      if (!mounted || root.currentNode == null) return;
      bindEditor();
      observer = web.MutationObserver((() => bindEditor()).toJS)
        ..observe(
          root.currentNode!,
          web.MutationObserverInit(
            subtree: true,
            childList: true,
            attributes: true,
            attributeFilter: [
              'disabled'.toJS,
              'readonly'.toJS,
              'type'.toJS,
              'id'.toJS,
            ].toJS,
          ),
        );
    });
  }

  void clear() {
    final field = editor;
    if (field == null || field.matches(':disabled,[readonly]')) return;
    if (_editors[field] case final sdk?) {
      sdk.component.controller.clear();
    } else {
      clearTextAsUser(field);
    }
    field.focus();
  }

  @override
  void dispose() {
    unwatch?.call();
    observer?.disconnect();
    if (kIsWeb) web.document.removeEventListener('reset', reset, true.toJS);
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final initial = component.initial;
    final filled = flags?.filled ?? initial?.controller.filled ?? false;
    final disabled =
        editor?.matches(':disabled') ??
        (fieldsetDisabled || (initial?.disabled ?? false));
    final readOnly = flags?.readOnly ?? initial?.readOnly ?? false;
    final canClear = filled && !disabled && !readOnly;
    return div(
      key: root,
      attributes: {
        'data-slot': 'input-group',
        if (filled) 'data-filled': '',
        if (readOnly) 'data-readonly': '',
        if (disabled) 'data-disabled': '',
      },
      events: {
        'input': (event) {
          if (event.target == editor) read();
        },
        'keydown': (event) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(event)) return;
          final key = event as web.KeyboardEvent;
          if (key.key != 'Escape' ||
              key.isComposing ||
              key.defaultPrevented ||
              key.target != editor ||
              !canClear) {
            return;
          }
          key.preventDefault();
          key.stopPropagation();
          clear();
        },
        // A press on the field's surroundings, like the group's text and
        // icons, focuses the field the way a label would. Presses on anything
        // interactive keep their own behavior, even one that removed what
        // was pressed, like a file's remove button.
        'click': (event) {
          final target = event.target as web.Element?;
          if (target != null &&
              target.isConnected &&
              target.closest(
                    'button,input,textarea,a,select,label,[tabindex],'
                    '[contenteditable]',
                  ) ==
                  null) {
            editor?.focus();
          }
        },
      },
      [
        ?component.prefix,
        component.child,
        ?component.suffix,
        if (canClear)
          button(
            type: ButtonType.button,
            attributes: {'data-slot': 'input-clear', 'data-filled': ''},
            onClick: clear,
            [Component.text(component.clearLabel)],
          ),
      ],
    );
  }
}
