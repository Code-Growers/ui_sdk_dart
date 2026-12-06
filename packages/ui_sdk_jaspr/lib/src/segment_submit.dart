import 'input_event.dart' show isKeyEvent;

import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Input types a browser counts as text fields that block implicit submission.
const _blocksImplicitSubmission = {
  'text',
  'search',
  'url',
  'tel',
  'email',
  'password',
  'date',
  'month',
  'week',
  'time',
  'datetime-local',
  'number',
};

/// How many bindings count each element as a Date Input or Time Input segment.
final _segments = Expando<int>();

/// Keydown events a segment binding already looked at.
final _nudged = Expando<bool>();

bool _isSegment(web.HTMLInputElement el) => (_segments[el] ?? 0) > 0;

List<web.HTMLInputElement> _blocking(web.HTMLFormElement form) {
  final elements = form.elements, result = <web.HTMLInputElement>[];
  for (var i = 0; i < elements.length; i++) {
    final el = elements.item(i);
    if (el != null &&
        el.isA<web.HTMLInputElement>() &&
        _blocksImplicitSubmission.contains((el as web.HTMLInputElement).type)) {
      result.add(el);
    }
  }
  return result;
}

/// `form.elements` leaves out image buttons, so this reads the form's tree.
bool _hasDefaultButton(web.HTMLFormElement form) {
  final root = form.getRootNode();
  const selector = 'button, input[type=submit], input[type=image]';
  final found = root.isA<web.Document>()
      ? (root as web.Document).querySelectorAll(selector)
      : root.isA<web.DocumentFragment>()
      ? (root as web.DocumentFragment).querySelectorAll(selector)
      : null;
  if (found == null) return false;
  for (var i = 0; i < found.length; i++) {
    final el = found.item(i);
    if (el == null) continue;
    if (el.isA<web.HTMLButtonElement>()) {
      final button = el as web.HTMLButtonElement;
      if (button.form == form && button.type == 'submit') return true;
    } else if (el.isA<web.HTMLInputElement>()) {
      final input = el as web.HTMLInputElement;
      if (input.form == form &&
          (input.type == 'submit' || input.type == 'image')) {
        return true;
      }
    }
  }
  return false;
}

/// Counts [input] as a segment, and submits its form on Enter in a form whose
/// only text field sits beside segments, or in a segment of a form with no
/// other, which the browser doesn't, as each segment is a text field to it.
/// A form with a submit or image button is left to the browser.
void Function() bindSegmentSubmit(web.HTMLInputElement input) {
  _segments[input] = (_segments[input] ?? 0) + 1;
  final doc = input.ownerDocument ?? web.document;
  final listener = ((web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    final path = event.composedPath().toDart;
    final target = path.isEmpty ? null : path.first;
    final form = input.form;
    if (form == null ||
        event.key != 'Enter' ||
        event.defaultPrevented ||
        event.isComposing ||
        _nudged[event] == true ||
        target == null ||
        !target.isA<web.HTMLInputElement>() ||
        (target as web.HTMLInputElement).form != form ||
        !_blocksImplicitSubmission.contains(target.type)) {
      return;
    }
    _nudged[event] = true;
    final fields = _blocking(form);
    if (!_hasDefaultButton(form) &&
        fields.length > 1 &&
        fields.where((el) => !_isSegment(el)).length <= 1) {
      form.requestSubmit();
    }
  }).toJS;
  doc.addEventListener('keydown', listener);
  return () {
    _segments[input] = (_segments[input] ?? 1) - 1;
    doc.removeEventListener('keydown', listener);
  };
}
