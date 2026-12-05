import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Reads a key event on a text field into the [HistoryKey] an
/// [InputHistory] takes.
///
/// [multiline] marks a field with more than one line, which reaches its
/// entries only from its first line going up and its last going down.
/// [expanded] marks a field with a popup open on it, like a combobox, which
/// keeps its arrow keys.
HistoryKey flutterHistoryKey(
  KeyEvent event,
  TextEditingController controller, {
  bool multiline = false,
  bool readOnly = false,
  bool expanded = false,
}) {
  final keys = HardwareKeyboard.instance;
  final selection = controller.selection;
  final value = controller.text;
  return HistoryKey(
    switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => 'ArrowUp',
      LogicalKeyboardKey.arrowDown => 'ArrowDown',
      final key => key.keyLabel,
    },
    alt: keys.isAltPressed,
    ctrl: keys.isControlPressed,
    meta: keys.isMetaPressed,
    shift: keys.isShiftPressed,
    composing:
        controller.value.composing.isValid &&
        !controller.value.composing.isCollapsed,
    event: event,
    field: HistoryField(
      type: multiline ? 'textarea' : 'text',
      value: value,
      selectionStart: selection.isValid ? selection.start : value.length,
      selectionEnd: selection.isValid ? selection.end : value.length,
      readOnly: readOnly,
      expanded: expanded,
      setCaret: (_) => controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      ),
    ),
  );
}

/// Hands a key-down to [history] from a [Focus.onKeyEvent] around a text
/// field, and handles the key when it brought back a value.
KeyEventResult inputHistoryKeyEvent<T>(
  InputHistory<T> history,
  KeyEvent event,
  TextEditingController controller, {
  bool multiline = false,
  bool readOnly = false,
  bool expanded = false,
}) {
  if (event is KeyUpEvent) return KeyEventResult.ignored;
  final key = flutterHistoryKey(
    event,
    controller,
    multiline: multiline,
    readOnly: readOnly,
    expanded: expanded,
  );
  return history.keydown(key) ? KeyEventResult.handled : KeyEventResult.ignored;
}
