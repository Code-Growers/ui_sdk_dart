import 'controller_form_field.dart';
import 'editor_placeholder.dart';
import 'primitive.dart' show SdkObservationScope;
import 'shortcuts.dart' show behindModal, modalIsOpening;

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;

import 'field.dart' show SdkFieldSet;

import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';
import 'controller_view.dart';

/// A single-line text field.
class SdkInput extends StatefulWidget {
  const SdkInput({
    super.key,
    required this.label,
    required this.controller,
    this.disabled = false,
    this.readOnly = false,
    this.secret = false,
    this.multiline = false,
    this.placeholder,
    this.submitShortcut,
    this.obscure = false,
    this.focusNode,
    this.onSubmitted,
    this.autofillHints = const [],
    this.required = false,
    this.requiredMessage = 'This field is required.',
    this.validator,
    this.onSaved,
  });
  final TextareaSubmitShortcut? submitShortcut;
  final String label;
  final String? placeholder;
  final InputController controller;
  final bool secret;
  final bool disabled, readOnly, multiline, obscure;
  final FocusNode? focusNode;
  final ValueChanged<String>? onSubmitted;
  final List<String> autofillHints;
  final bool required;
  final String requiredMessage;
  final FormFieldValidator<String>? validator;
  final FormFieldSetter<String>? onSaved;
  @override
  State<SdkInput> createState() => _InputState();
}

class _InputState extends State<SdkInput> {
  final observation = InputObservationBinding();
  ObservationRegistry? registry;
  bool inheritedDisabled = false;

  /// Whether the text is a secret, also while a password shows.
  bool get sensitive =>
      widget.secret ||
      widget.obscure ||
      widget.controller is PasswordController ||
      sensitiveAutofill(widget.autofillHints);
  void observe() {
    // It stays private while the page shows it as text.
    if (widget.obscure) widget.controller.notePassword();
    observation.bind(
      registry,
      widget.controller,
      component: widget.controller is PasswordController
          ? 'password-input'
          : widget.multiline
          ? 'textarea'
          : 'input',
      label: widget.label,
      resolvePlaceholder: () => widget.placeholder,
      locked: () => widget.disabled || widget.readOnly || inheritedDisabled,
      secret:
          widget.secret ||
          widget.obscure ||
          sensitiveAutofill(widget.autofillHints),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    inheritedDisabled = SdkFieldSet.disabledOf(context);
    registry = SdkObservationScope.of(context, placement: observation);
    // A person can't write in a text input behind a modal.
    observation.surroundingInert = () => mounted && behindModal(context);
    observation.surroundingOpening = modalIsOpening;
    observe();
  }

  late final editor = TextEditingController(text: widget.controller.value);
  final ownFocus = FocusNode();
  final field = GlobalKey<FormFieldState<String>>();
  bool resetting = false, applyingEdit = false;
  bool get disabled => widget.disabled || inheritedDisabled;
  void sync() {
    final value = widget.controller.value;
    if (!resetting && field.currentState?.value != value) {
      field.currentState?.didChange(value);
    }
    if (!applyingEdit && editor.text != value) {
      editor.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  }

  // EditableText calls formatters when composition commits even if the text
  // stays the same. onChanged only reports changes to the text itself.
  late final formatter = TextInputFormatter.withFunction((previous, next) {
    final composing = next.composing.isValid && !next.composing.isCollapsed;
    final source = currentChangeSource;
    applyingEdit = true;
    try {
      withChangeSource(
        source == ChangeSource.programmatic ? ChangeSource.keyboard : source,
        () => widget.controller.setValue(
          next.text,
          reason: InputReason.input,
          composing: composing,
        ),
      );
    } finally {
      applyingEdit = false;
    }
    final value = widget.controller.value;
    if (composing || next.text == value) return next;
    final caret = (next.selection.start - next.text.length + value.length)
        .clamp(0, value.length);
    return TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: caret),
    );
  });

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(sync);
  }

  @override
  void didUpdateWidget(SdkInput old) {
    super.didUpdateWidget(old);
    observe();
    if (old.controller != widget.controller) {
      old.controller.removeListener(sync);
      widget.controller.addListener(sync);
      sync();
    }
  }

  @override
  void dispose() {
    observation.dispose();
    widget.controller.removeListener(sync);
    editor.dispose();
    ownFocus.dispose();
    super.dispose();
  }

  Widget editorWidget(BuildContext context) {
    final input = Semantics(
      label: widget.label,
      enabled: !disabled,
      child: ExcludeFocus(
        excluding: disabled,
        child: IgnorePointer(
          ignoring: disabled,
          child: EditorPlaceholder(
            placeholder: widget.placeholder,
            child: EditableText(
              controller: editor,
              focusNode: widget.focusNode ?? ownFocus,
              style: DefaultTextStyle.of(context).style,
              cursorColor: const Color(0xff222222),
              backgroundCursorColor: const Color(0xff888888),
              readOnly: widget.readOnly || disabled,
              obscureText: widget.obscure,
              // Null leaves the choice to the platform and autofill hints.
              autocorrect: sensitive ? false : null,
              enableSuggestions: !sensitive,
              enableIMEPersonalizedLearning: !sensitive,
              maxLines: widget.multiline ? null : 1,
              autofillHints: widget.autofillHints,
              keyboardType: widget.multiline
                  ? TextInputType.multiline
                  : TextInputType.text,
              onSubmitted: widget.onSubmitted,
              inputFormatters: [formatter],
            ),
          ),
        ),
      ),
    );
    final shortcut = widget.submitShortcut, submit = widget.onSubmitted;
    if (!widget.multiline ||
        shortcut == null ||
        submit == null ||
        disabled ||
        widget.readOnly) {
      return input;
    }
    return Focus(
      canRequestFocus: false,
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent ||
            (event.logicalKey != LogicalKeyboardKey.enter &&
                event.logicalKey != LogicalKeyboardKey.numpadEnter)) {
          return KeyEventResult.ignored;
        }
        final keys = HardwareKeyboard.instance;
        final apple =
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.iOS;
        final range = editor.value.composing;
        if (!shortcut.matches(
          shift: keys.isShiftPressed,
          modifier: apple ? keys.isMetaPressed : keys.isControlPressed,
          alt: keys.isAltPressed,
          composing: range.isValid && !range.isCollapsed,
        )) {
          return KeyEventResult.ignored;
        }
        submit(widget.controller.value);
        return KeyEventResult.handled;
      },
      child: input,
    );
  }

  @override
  Widget build(BuildContext context) {
    final input = editorWidget(context);
    if (!widget.required &&
        widget.validator == null &&
        widget.onSaved == null) {
      return input;
    }
    return ControllerFormField<String>(
      key: field,
      readValue: () => widget.controller.value,
      enabled: !disabled,
      onSaved: (_) => widget.onSaved?.call(widget.controller.value),
      validator: (_) {
        if (disabled) return null;
        final value = widget.controller.value;
        if (widget.required && !widget.readOnly && value.isEmpty) {
          return widget.requiredMessage;
        }
        return widget.validator?.call(value);
      },
      resetController: () {
        resetting = true;
        try {
          widget.controller.reset();
        } finally {
          resetting = false;
        }
      },
      builder: (state) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          input,
          if (state.errorText case final error?)
            Semantics(liveRegion: true, child: Text(error)),
        ],
      ),
    );
  }
}

/// A password field with a button that shows or hides the password.
class SdkPasswordInput extends StatefulWidget {
  const SdkPasswordInput({
    super.key,
    required this.label,
    required this.controller,
    this.disabled = false,
    this.required = false,
    this.requiredMessage = 'This field is required.',
    this.onSaved,
    this.readOnly = false,
    this.showLabel = 'Show password',
    this.hideLabel = 'Hide password',
    this.autofillHints = const [AutofillHints.password],
  });
  final String label, showLabel, hideLabel, requiredMessage;
  final bool required;
  final FormFieldSetter<String>? onSaved;
  final PasswordController controller;
  final bool disabled, readOnly;
  final List<String> autofillHints;
  @override
  State<SdkPasswordInput> createState() => _PasswordState();
}

class _PasswordState extends State<SdkPasswordInput>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      widget.controller.setVisible(false, reason: PasswordReason.pageHidden);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final disabled = widget.disabled || SdkFieldSet.disabledOf(context);
    return ControllerView(
      controller: c,
      builder: () => ControllerFormField<String>(
        readValue: () => c.value,
        enabled: !disabled,
        onSaved: (_) => widget.onSaved?.call(c.value),
        resetController: c.reset,
        validator: (_) =>
            !disabled && !widget.readOnly && widget.required && c.value.isEmpty
            ? widget.requiredMessage
            : null,
        builder: (field) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SdkInput(
              label: widget.label,
              controller: c,
              disabled: disabled,
              readOnly: widget.readOnly,
              obscure: !c.visible,
              autofillHints: widget.autofillHints,
              onSubmitted: (_) =>
                  c.setVisible(false, reason: PasswordReason.submit),
            ),
            SdkActionControl(
              button: true,
              toggled: c.visible,
              activate: disabled ? null : () => c.toggleVisible(),
              child: Text(c.visible ? widget.hideLabel : widget.showLabel),
            ),
            if (field.errorText case final message?) Text(message),
          ],
        ),
      ),
    );
  }
}

/// A text field with content such as icons or buttons attached to it.
class SdkInputGroup extends StatefulWidget {
  const SdkInputGroup({
    super.key,
    required this.controller,
    required this.label,
    this.clearLabel = 'Clear',
    this.disabled = false,
    this.readOnly = false,
    this.multiline = false,
    this.prefix,
    this.suffix,
  });
  final InputController controller;
  final String label, clearLabel;
  final bool disabled, readOnly, multiline;
  final Widget? prefix, suffix;

  /// Use the controller and focus node of an existing EditableText or TextField.
  /// Pass the editor's read-only and disabled settings to mirror its clear action.
  static Widget wrap(
    Widget child, {
    Key? key,
    required TextEditingController controller,
    required FocusNode focusNode,
    bool readOnly = false,
    bool disabled = false,
    String clearLabel = 'Clear',
    Widget? prefix,
    Widget? suffix,
  }) => ValueListenableBuilder<TextEditingValue>(
    key: key,
    valueListenable: controller,
    child: child,
    builder: (context, value, editor) {
      final blocked = disabled || SdkFieldSet.disabledOf(context);
      void clear() {
        final state = focusNode.context
            ?.findAncestorStateOfType<EditableTextState>();
        if (state == null ||
            state.widget.controller != controller ||
            state.widget.readOnly) {
          return;
        }
        // Submit the edit through the editor so its formatters and onChanged run.
        state.userUpdateTextEditingValue(
          const TextEditingValue(selection: TextSelection.collapsed(offset: 0)),
          null,
        );
      }

      return _inputGroup(
        node: focusNode,
        disabled: blocked,
        canClear: value.text.isNotEmpty && !blocked && !readOnly,
        composing: () => controller.value.composing,
        clear: clear,
        clearLabel: clearLabel,
        prefix: prefix,
        suffix: suffix,
        child: ExcludeFocus(
          excluding: blocked,
          child: IgnorePointer(ignoring: blocked, child: editor),
        ),
      );
    },
  );

  @override
  State<SdkInputGroup> createState() => _InputGroupState();
}

class _InputGroupState extends State<SdkInputGroup> {
  final inputKey = GlobalKey<_InputState>();
  final node = FocusNode();
  @override
  void dispose() {
    node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final disabled = w.disabled || SdkFieldSet.disabledOf(context);
    return ControllerView(
      controller: w.controller,
      builder: () {
        final canClear = w.controller.filled && !w.readOnly && !disabled;
        return _inputGroup(
          node: node,
          disabled: disabled,
          canClear: canClear,
          composing: () =>
              inputKey.currentState?.editor.value.composing ?? TextRange.empty,
          clear: w.controller.clear,
          clearLabel: w.clearLabel,
          prefix: w.prefix,
          suffix: w.suffix,
          child: SdkInput(
            key: inputKey,
            label: w.label,
            controller: w.controller,
            focusNode: node,
            disabled: disabled,
            readOnly: w.readOnly,
            multiline: w.multiline,
          ),
        );
      },
    );
  }
}

Widget _inputGroup({
  required FocusNode node,
  required bool disabled,
  required bool canClear,
  required TextRange Function() composing,
  required VoidCallback clear,
  required String clearLabel,
  required Widget? prefix,
  required Widget? suffix,
  required Widget child,
}) {
  void activate() {
    clear();
    node.requestFocus();
  }

  return Focus(
    canRequestFocus: false,
    onKeyEvent: (_, event) {
      if (event is! KeyDownEvent ||
          event.logicalKey != LogicalKeyboardKey.escape ||
          !canClear ||
          !node.hasPrimaryFocus) {
        return KeyEventResult.ignored;
      }
      final range = composing();
      if (range.isValid && !range.isCollapsed) return KeyEventResult.ignored;
      activate();
      return KeyEventResult.handled;
    },
    child: GestureDetector(
      excludeFromSemantics: true,
      onTap: disabled ? null : node.requestFocus,
      child: Row(
        children: [
          ?prefix,
          Expanded(child: child),
          ?suffix,
          if (canClear)
            SdkActionControl(
              button: true,
              activate: activate,
              child: Text(clearLabel),
            ),
        ],
      ),
    ),
  );
}
