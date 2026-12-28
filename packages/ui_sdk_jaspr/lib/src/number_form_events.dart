import 'dart:async';

import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart'
    show NumberFormEvent, NumberInputController;
import 'package:universal_web/web.dart' as web;

/// Dispatches from the form proxy after a controlled owner has rendered.
void dispatchNumberFormEvent(
  GlobalNodeKey<web.HTMLInputElement> proxy,
  NumberFormEvent event,
  String? Function() readValue,
) {
  final input = proxy.currentNode;
  if (input == null) return;
  scheduleMicrotask(() {
    if (!input.isConnected || proxy.currentNode != input) return;
    final value = readValue();
    if (value == null) return;
    input.value = value;
    input.dispatchEvent(
      web.Event(
        event.name,
        web.EventInit(bubbles: true, composed: event == NumberFormEvent.input),
      ),
    );
  });
}

/// Drops the group separators as [input] gains focus, unless it's being edited.
/// Waits for focus to settle, since the browser drops a selection made as focus
/// lands, like `select()` before `focus()`, once the text changes.
void focusNumberEditor(
  web.HTMLInputElement input,
  NumberInputController Function() controller,
  void Function() focused,
) => scheduleMicrotask(() {
  if (!input.matches(':focus')) return;
  final owner = controller();
  if (!owner.editing && input.value == owner.text) {
    _removeGroups(input, owner.displayUngrouped(owner.value));
  }
  focused();
});

// In place, so the selection and caret stay on the same digits.
void _removeGroups(web.HTMLInputElement input, String ungrouped) {
  final grouped = input.value;
  final removed = <int>[];
  var kept = 0;
  for (var index = 0; index < grouped.length; index++) {
    if (kept < ungrouped.length && grouped[index] == ungrouped[kept]) {
      kept++;
    } else {
      removed.add(index);
    }
  }
  if (kept != ungrouped.length) return;
  for (final index in removed.reversed) {
    input.setRangeText('', index, index + 1, 'preserve');
  }
}
