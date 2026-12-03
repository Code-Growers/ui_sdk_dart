import 'dom_observation.dart' show sensitiveObservationInput;
import 'input_source.dart';
import 'input_event.dart';
import 'primitive.dart' show SdkObservationScope;
import 'controller_view.dart';
import 'fieldset_state.dart';
import 'textarea_size.dart';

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

class _InputState extends State<SdkInput> {
  final source = InputSource();
  final editorKey = GlobalNodeKey<web.HTMLElement>();
  final observation = InputObservationBinding();
  ObservationRegistry? registry;
  void observe() => observation.bind(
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
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    registry = SdkObservationScope.of(
      context,
      placement: observation,
      anchor: () => editorKey.currentNode,
    );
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
    if (component.controller case final PasswordController c)
      c.setVisible(false, reason: PasswordReason.pageHidden);
  }).toJS;
  @override
  void initState() {
    super.initState();
    component.controller.addListener(sync);
    if (kIsWeb) {
      source.attach();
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
    if (kIsWeb &&
        (sizing != null || component.multiline && component.autoResize)) {
      context.binding.addPostFrameCallback(updateSizing);
    }
    if (old.controller != component.controller) {
      composingDraft = null;
      old.controller.removeListener(sync);
      component.controller.addListener(sync);
    }
  }

  @override
  void dispose() {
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
      source.run(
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
          final key = event as web.KeyboardEvent;
          if (key.key != 'Enter' ||
              key.defaultPrevented ||
              w.disabled ||
              (w.onSubmitted == null && owner == null))
            return;
          final apple = RegExp('Mac|iPhone|iPad|iPod')
              .hasMatch(web.window.navigator.platform);
          if (!w.submitShortcut!.matches(
            shift: key.shiftKey,
            modifier: apple ? key.metaKey : key.ctrlKey,
            alt: key.altKey,
            composing: key.isComposing,
          ))
            return;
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
    if (w.multiline)
      return textarea(
        key: editorKey,
        id: w.id,
        name: w.name,
        attributes: attrs,
        disabled: w.disabled,
        events: events,
        [.text(composingDraft ?? c.value)],
      );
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
          onClick: () => controller.setVisible(
            !controller.visible,
            reason: PasswordReason.toggle,
          ),
          [.text(controller.visible ? hideLabel : showLabel)],
        ),
      ],
    ),
  );
}

class SdkInputGroup extends StatefulComponent {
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
  @override
  State<SdkInputGroup> createState() => _InputGroupState();
}

class _InputGroupState extends State<SdkInputGroup>
    with FieldsetState<SdkInputGroup> {
  final root = GlobalNodeKey<web.HTMLElement>();
  @override
  web.HTMLElement? get fieldsetControl => root.currentNode;

  SdkInput get input => component.input;

  @override
  Component build(BuildContext context) => ControllerView(
    controller: input.controller,
    builder: () {
      final disabled = input.disabled || fieldsetDisabled;
      final canClear = input.controller.filled && !input.readOnly && !disabled;
      web.HTMLElement? field() =>
          web.document.getElementById(input.id) as web.HTMLElement?;
      void clear() {
        final control = field();
        if (!canClear || control == null || control.matches(':disabled'))
          return;
        input.controller.clear();
        control.focus();
      }

      return div(
        key: root,
        attributes: {
          'data-slot': 'input-group',
          if (input.controller.filled) 'data-filled': '',
          if (input.readOnly) 'data-readonly': '',
          if (disabled) 'data-disabled': '',
        },
        events: {
          'keydown': (event) {
            final key = event as web.KeyboardEvent;
            if (key.key != 'Escape' ||
                key.isComposing ||
                key.defaultPrevented ||
                key.target != field() ||
                !canClear)
              return;
            key.preventDefault();
            key.stopPropagation();
            clear();
          },
          'click': (event) {
            final target = event.target as web.Element?;
            if (target != null &&
                target.closest(
                      'button,input,textarea,a,select,[contenteditable]',
                    ) ==
                    null)
              field()?.focus();
          },
        },
        [
          ?component.prefix,
          input,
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
    },
  );
}
