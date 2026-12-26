import 'controller_form_field.dart';
import 'field.dart' show SdkFieldSet;
import 'shortcuts.dart' show appleShortcuts, shortcutPress;
import 'primitive.dart' show SdkObservationScope;

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A text editor that mixes text with tokens such as mentions.
class SdkTokenInput extends StatefulWidget {
  const SdkTokenInput({
    super.key,
    required this.label,
    required this.controller,
    this.observe = true,
    this.placeholder,
    this.disabled = false,
    this.readOnly = false,
    this.tokenBuilder,
    this.removeIcon,
    this.getTokenDescription = describeInputToken,
    this.plainText = false,
    this.editorKey,
    this.required = false,
    this.requiredMessage = 'Enter a value.',
    this.onSaved,
    this.validator,
    this.onSubmit,
    this.submitShortcut = 'mod+enter',
  });
  final GlobalKey<EditableTextState>? editorKey;
  final String label, requiredMessage, submitShortcut;
  final String? placeholder;
  final bool required;
  final FormFieldSetter<List<TokenInputSegment>>? onSaved;
  final FormFieldValidator<List<TokenInputSegment>>? validator;
  final VoidCallback? onSubmit;
  final bool disabled, readOnly, plainText;

  /// Registers the field for agent observation. A typed primitive that hosts
  /// the field observes it instead.
  final bool observe;
  final TokenInputController controller;
  final Widget Function(InputToken token)? tokenBuilder;
  final Widget? removeIcon;
  final String Function(InputToken) getTokenDescription;
  @override
  State<SdkTokenInput> createState() => _Editor();
}

class _TokenTextController extends TextEditingController {
  _TokenTextController(this.model, this.builder);
  TokenInputController model;
  final Widget Function(InputToken token, bool selected) builder;
  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (text != model.offsetText) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    final selected = model.selectedTokenIds;
    return TextSpan(
      style: style,
      children: [
        for (final s in model.value)
          if (s is InputToken)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: builder(s, selected.contains(s.id)),
            )
          else
            TextSpan(text: s.label),
      ],
    );
  }
}

class _Editor extends State<SdkTokenInput> {
  final observation = ValueObservationBinding<List<Object?>>();
  TokenInputController get c => widget.controller;
  bool get disabled => widget.disabled || SdkFieldSet.disabledOf(context);
  late final editor = _TokenTextController(c, buildToken);
  late TokenAnnouncements announcements;
  String announcement = '';
  final focus = FocusNode();
  late void Function() releaseLocked;
  // A menu on the same controller doesn't write into a locked editor.
  void bindLocked() => releaseLocked = c.bindLocked(
    () => mounted && (disabled || widget.readOnly),
  );
  final field = GlobalKey<FormFieldState<List<TokenInputSegment>>>();
  bool resetting = false;
  void syncField() {
    final state = field.currentState;
    if (!resetting && state != null) {
      if (!identical(state.value, c.value)) state.didChange(c.value);
    }
  }

  bool busy = false;
  void sync() {
    if (busy) return;
    busy = true;
    try {
      final text = c.offsetText, selection = editor.selection;
      if (editor.text != text ||
          !selection.isValid ||
          selection.start != c.start ||
          selection.end != c.end) {
        editor.value = TextEditingValue(
          text: text,
          selection: TextSelection(baseOffset: c.start, extentOffset: c.end),
        );
      }
      syncField();
      announcement =
          announcements.update(c.value, widget.getTokenDescription) ??
          announcement;
      setState(() {});
    } finally {
      busy = false;
    }
  }

  void edit() {
    if (busy) return;
    busy = true;
    try {
      final old = c.offsetText,
          next = editor.text,
          selection = editor.selection;
      bool accepted = true;
      if (old != next) {
        int a = 0, b = old.length, j = next.length;
        // Anchor the difference to the old selection when identical tokens are adjacent.
        while (a < c.start && a < next.length && old[a] == next[a]) {
          a++;
        }
        while (b > c.end && j > a && old[b - 1] == next[j - 1]) {
          b--;
          j--;
        }
        while (a < b && a < j && old[a] == next[a]) {
          a++;
        }
        if (c.start == c.end &&
            j == a &&
            b == a + 1 &&
            old[a] == '\uFFFC' &&
            (c.start == b || c.start == a)) {
          c.delete(backward: c.start == b);
          // Selecting or reverting a token sets its own selection.
          accepted = false;
        } else {
          accepted = c.replace(a, b, [
            TokenText(next.substring(a, j)),
          ], reason: TokenChangeReason.input);
        }
      }
      if (accepted && selection.isValid) {
        c.select(selection.start, selection.end);
      }
    } finally {
      busy = false;
    }
    sync();
  }

  @override
  void initState() {
    super.initState();
    announcements = TokenAnnouncements(c.value);
    sync();
    bindLocked();
    editor.addListener(edit);
    c.addListener(sync);
  }

  @override
  void didUpdateWidget(SdkTokenInput old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(sync);
      releaseLocked();
      bindLocked();
      editor.model = c;
      announcements = TokenAnnouncements(c.value);
      announcement = '';
      c.addListener(sync);
      sync();
    }
  }

  @override
  void dispose() {
    observation.dispose();
    releaseLocked();
    c.removeListener(sync);
    editor.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> paste() async {
    if (widget.readOnly || disabled) return;
    final model = c, original = c.value, start = c.start, end = c.end;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted ||
        c != model ||
        !identical(c.value, original) ||
        c.start != start ||
        c.end != end ||
        widget.readOnly ||
        disabled ||
        data?.text == null) {
      return;
    }
    c.paste(data!.text!);
  }

  Widget buildToken(InputToken token, bool selected) {
    final label = widget.tokenBuilder?.call(token) ?? Text(token.label);
    return Semantics(
      label: '${token.label}, ${widget.getTokenDescription(token)}',
      selected: selected ? true : null,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          label,
          if (widget.removeIcon case final icon?)
            GestureDetector(
              excludeFromSemantics: true,
              onTap: disabled || widget.readOnly
                  ? null
                  : () {
                      focus.requestFocus();
                      c.removeToken(token.id!, pointer: true);
                    },
              child: icon,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    c.bindObservation(
      observation,
      widget.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      label: widget.label,
      locked: () => disabled || widget.readOnly,
    );
    final editable = Focus(
      canRequestFocus: false,
      onKeyEvent: (_, event) {
        if (disabled ||
            widget.readOnly ||
            widget.onSubmit == null ||
            event is! KeyDownEvent ||
            // An open suggestion menu on this editor takes the key.
            c.submitHeld ||
            editor.value.composing.isValid &&
                !editor.value.composing.isCollapsed ||
            !matchesShortcut(
              shortcutPress(event),
              widget.submitShortcut,
              apple: appleShortcuts,
            )) {
          return KeyEventResult.ignored;
        }
        if (!widget.required || c.value.isNotEmpty) widget.onSubmit!();
        return KeyEventResult.handled;
      },
      child: Semantics(
        label: widget.label,
        hint: c.value.isEmpty ? widget.placeholder : null,
        enabled: !disabled,
        child: ExcludeFocus(
          excluding: disabled,
          child: IgnorePointer(
            ignoring: disabled,
            child: Actions(
              actions: {
                if (!widget.plainText) ...{
                  CopySelectionTextIntent:
                      CallbackAction<CopySelectionTextIntent>(
                        onInvoke: (intent) {
                          if (c.start != c.end &&
                              (!intent.collapseSelection || !widget.readOnly)) {
                            Clipboard.setData(
                              ClipboardData(text: c.clipboard().plain),
                            );
                            if (intent.collapseSelection) {
                              c.insert([], reason: TokenChangeReason.cut);
                            }
                          }
                          return null;
                        },
                      ),
                  PasteTextIntent: CallbackAction<PasteTextIntent>(
                    onInvoke: (_) => paste(),
                  ),
                  UndoTextIntent: CallbackAction<UndoTextIntent>(
                    onInvoke: (_) => !widget.readOnly && c.history(),
                  ),
                  RedoTextIntent: CallbackAction<RedoTextIntent>(
                    onInvoke: (_) => !widget.readOnly && c.history(redo: true),
                  ),
                },
              },
              child: EditableText(
                key: widget.editorKey,
                controller: editor,
                focusNode: focus,
                readOnly: widget.readOnly || disabled,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                style: DefaultTextStyle.of(context).style,
                cursorColor: const Color(0xff222222),
                backgroundCursorColor: const Color(0xff888888),
              ),
            ),
          ),
        ),
      ),
    );
    final input = Stack(
      children: [
        editable,
        if (widget.placeholder case final placeholder? when c.value.isEmpty)
          PositionedDirectional(
            start: 0,
            top: 0,
            child: ExcludeSemantics(
              child: IgnorePointer(child: Text(placeholder)),
            ),
          ),
        Positioned(
          left: 0,
          top: 0,
          child: IgnorePointer(
            child: Semantics(
              container: true,
              liveRegion: true,
              label: announcement,
              child: const SizedBox(width: 1, height: 1),
            ),
          ),
        ),
      ],
    );
    if (!widget.required &&
        widget.onSaved == null &&
        widget.validator == null) {
      return input;
    }
    return ControllerFormField<List<TokenInputSegment>>(
      key: field,
      readValue: () => c.value,
      enabled: !disabled,
      onSaved: (_) => widget.onSaved?.call(c.value),
      validator: (_) => disabled
          ? null
          : widget.required && !widget.readOnly && c.value.isEmpty
          ? widget.requiredMessage
          : widget.validator?.call(c.value),
      resetController: () {
        resetting = true;
        try {
          c.reset();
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
