import 'primitive.dart' show SdkObservationScope;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

class SdkOtpInput extends StatefulWidget {
  const SdkOtpInput({
    super.key,
    required this.controller,
    required this.label,
    this.slotBuilder,
    this.keyboardType,
    this.autofillHints = const [AutofillHints.oneTimeCode],
  });
  final OtpController controller;
  final String label;
  final Widget Function(BuildContext, int, OtpSlot)? slotBuilder;
  final TextInputType? keyboardType;
  final List<String> autofillHints;
  @override
  State<SdkOtpInput> createState() => _OtpState();
}

class _OtpState extends State<SdkOtpInput> {
  final observation = ValueObservationBinding<String>();
  OtpController get c => widget.controller;
  late final editor = TextEditingController(text: c.value);
  final node = FocusNode();
  bool writing = false;
  int request = 0;
  void update() {
    if (writing) return;
    writing = true;
    try {
      if (request != c.focusRequest) {
        request = c.focusRequest;
        node.requestFocus();
      }
      editor.value = TextEditingValue(
        text: c.value,
        selection: TextSelection(
          baseOffset: c.selection.start,
          extentOffset: c.selection.end,
        ),
      );
    } finally {
      writing = false;
    }
    if (mounted) setState(() {});
  }

  void nativeEdit() {
    if (writing ||
        editor.value.composing.isValid && !editor.value.composing.isCollapsed)
      return;
    writing = true;
    try {
      final edit = editor.value;
      if (edit.text != c.value) {
        final prefix = c.value.substring(0, c.selection.start);
        final suffix = c.value.substring(c.selection.end);
        if (edit.text.startsWith(prefix) &&
            edit.text.endsWith(suffix) &&
            edit.text.length > prefix.length + suffix.length) {
          final inserted = edit.text.substring(
            prefix.length,
            edit.text.length - suffix.length,
          );
          c.insert(inserted, reason: OtpReason.input);
        } else {
          final normalized = c.normalizeInsertion(edit.text);
          if (normalized != null &&
              normalized != edit.text &&
              normalized.length == c.length) {
            c.edit(normalized, normalized.length);
          } else {
            c.edit(edit.text, edit.selection.extentOffset);
          }
        }
      } else if (edit.selection.isValid) {
        c.select(edit.selection.start, edit.selection.end);
      }
    } finally {
      writing = false;
    }
    update();
  }

  void focusChanged() {
    c.didFocus(node.hasFocus);
  }

  @override
  void initState() {
    super.initState();
    request = c.focusRequest;
    c.addListener(update);
    node.addListener(focusChanged);
    editor.addListener(nativeEdit);
  }

  @override
  void didUpdateWidget(SdkOtpInput old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      request = c.focusRequest;
      c.addListener(update);
      update();
    }
  }

  @override
  void dispose() {
    observation.dispose();
    c.removeListener(update);
    node.removeListener(focusChanged);
    editor.dispose();
    node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    observation.bind(
      SdkObservationScope.of(context, placement: observation),
      c,
      component: 'otp-input',
      key: 'value',
      action: 'setValue',
      extraActions: () => {'clear': (args) => args.isEmpty && c.clear()},
      label: widget.label,
      read: () => c.value,
      write: c.setValue,
      locked: () => true,
    );

    final slots = c.slots;
    return Semantics(
      label: widget.label,
      enabled: !c.disabled,
      child: Stack(
        children: [
          ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, slot) in slots.indexed)
                  widget.slotBuilder?.call(context, i, slot) ??
                      Container(
                        alignment: Alignment.center,
                        width: 32,
                        height: 40,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(width: slot.active ? 2 : 1),
                          ),
                        ),
                        child: Text(slot.character ?? ''),
                      ),
              ],
            ),
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              alwaysIncludeSemantics: true,
              child: ExcludeFocus(
                excluding: c.disabled,
                child: IgnorePointer(
                  ignoring: c.disabled,
                  child: Focus(
                    canRequestFocus: false,
                    onKeyEvent: (_, event) {
                      if (event is KeyUpEvent) return KeyEventResult.ignored;
                      final kb = HardwareKeyboard.instance;
                      if (kb.isAltPressed ||
                          kb.isControlPressed ||
                          kb.isShiftPressed ||
                          kb.isMetaPressed)
                        return KeyEventResult.ignored;
                      final key = {
                        LogicalKeyboardKey.home: 'Home',
                        LogicalKeyboardKey.end: 'End',
                        LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
                        LogicalKeyboardKey.arrowRight: 'ArrowRight',
                      }[event.logicalKey];
                      return key != null &&
                              c.key(
                                key,
                                rtl:
                                    Directionality.of(context) ==
                                    TextDirection.rtl,
                              )
                          ? KeyEventResult.handled
                          : KeyEventResult.ignored;
                    },
                    child: EditableText(
                      controller: editor,
                      focusNode: node,
                      readOnly: c.disabled || c.readOnly,
                      style: DefaultTextStyle.of(context).style,
                      cursorColor: const Color(0xff000000),
                      backgroundCursorColor: const Color(0xff777777),
                      autofillHints: widget.autofillHints,
                      autocorrect: false,
                      enableSuggestions: false,
                      keyboardType:
                          widget.keyboardType ??
                          (c.customPattern == null &&
                                  c.pattern == OtpPattern.digits
                              ? TextInputType.number
                              : TextInputType.text),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
