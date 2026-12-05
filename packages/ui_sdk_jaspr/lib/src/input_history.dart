import 'package:ui_sdk_core/ui_sdk_core.dart' show HistoryField, HistoryKey;
import 'package:ui_sdk_core/ui_sdk_core.dart' as core show InputHistory;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'input_event.dart' show isComposingKey;

/// Reads a DOM keydown into the [HistoryKey] an input history takes.
///
/// The field is the event's target when it is an `input` or a `textarea`.
HistoryKey historyKeyOf(web.KeyboardEvent event) {
  final target = event.target;
  HistoryField? field;
  if (target != null && target.isA<web.HTMLInputElement>()) {
    final input = target as web.HTMLInputElement;
    field = HistoryField(
      type: input.type,
      value: input.value,
      selectionStart: _offset(() => input.selectionStart),
      selectionEnd: _offset(() => input.selectionEnd),
      readOnly: input.readOnly,
      expanded: input.getAttribute('aria-expanded') == 'true',
      open: input.hasAttribute('data-open'),
      setCaret: (offset) {
        final end = input.value.length;
        _select(() => input.setSelectionRange(end, end));
      },
    );
  } else if (target != null && target.isA<web.HTMLTextAreaElement>()) {
    final area = target as web.HTMLTextAreaElement;
    field = HistoryField(
      type: 'textarea',
      value: area.value,
      selectionStart: area.selectionStart,
      selectionEnd: area.selectionEnd,
      readOnly: area.readOnly,
      expanded: area.getAttribute('aria-expanded') == 'true',
      open: area.hasAttribute('data-open'),
      sameRow: (a, b) => _rowOf(area, a) == _rowOf(area, b),
      setCaret: (offset) {
        final end = area.value.length;
        area.setSelectionRange(end, end);
      },
    );
  } else if (target != null && target.isA<web.Element>()) {
    final el = target as web.Element;
    field = HistoryField(
      // Not a text field: the default edge lets any key through.
      type: 'text',
      value: '',
      expanded: el.getAttribute('aria-expanded') == 'true',
      open: el.hasAttribute('data-open'),
    );
  }
  return HistoryKey(
    event.key,
    field: field,
    alt: event.altKey,
    ctrl: event.ctrlKey,
    meta: event.metaKey,
    shift: event.shiftKey,
    composing: isComposingKey(event),
    defaultPrevented: event.defaultPrevented,
    event: event,
  );
}

/// Hands a keydown to [history], preventing the key's default when it
/// brought back a value. Returns whether it did.
bool inputHistoryKeydown<T>(
  core.InputHistory<T> history,
  web.KeyboardEvent event,
) {
  if (!history.keydown(historyKeyOf(event))) return false;
  event.preventDefault();
  return true;
}

// Some input types throw on reading or setting the selection.
int? _offset(int? Function() read) {
  try {
    return read();
  } catch (_) {
    return null;
  }
}

void _select(void Function() run) {
  try {
    run();
  } catch (_) {}
}

/// The top of the caret at [offset] in a textarea, through a hidden copy that
/// wraps the same way.
double _rowOf(web.HTMLTextAreaElement area, int offset) {
  final css = web.window.getComputedStyle(area);
  final mirror = web.document.createElement('div') as web.HTMLElement;
  mirror.style.cssText =
      'position:absolute;visibility:hidden;pointer-events:none;'
      'white-space:pre-wrap;overflow-wrap:break-word;top:0;left:0';
  for (final prop in [
    'font',
    'letter-spacing',
    'text-transform',
    'word-spacing',
    'padding',
    'border',
    'box-sizing',
    'width',
    'line-height',
    'tab-size',
    'direction',
  ]) {
    mirror.style.setProperty(prop, css.getPropertyValue(prop));
  }
  mirror.appendChild(
    web.document.createTextNode(area.value.substring(0, offset)),
  );
  final marker = web.document.createElement('span')..textContent = '​';
  mirror.appendChild(marker);
  mirror.appendChild(web.document.createTextNode(area.value.substring(offset)));
  web.document.body?.appendChild(mirror);
  try {
    return marker.getBoundingClientRect().top;
  } finally {
    mirror.remove();
  }
}
