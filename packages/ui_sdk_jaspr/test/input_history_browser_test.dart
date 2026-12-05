@TestOn('browser')
library;

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Mounts a real field with an input history on its keydown, as upstream's
/// input-history tests do.
({
  web.HTMLElement el,
  void Function(String) type,
  bool Function(String, {bool shift}) press,
})
_mount(String tag, {List<String>? history}) {
  final el = web.document.createElement(tag) as web.HTMLElement;
  web.document.body!.append(el);
  addTearDown(() => el.remove());
  String read() => tag == 'input'
      ? (el as web.HTMLInputElement).value
      : (el as web.HTMLTextAreaElement).value;
  void write(String value) => tag == 'input'
      ? (el as web.HTMLInputElement).value = value
      : (el as web.HTMLTextAreaElement).value = value;
  final input = InputHistory<String>(
    entries: () => history,
    read: read,
    write: (value, _) {
      write(value);
      return true;
    },
  );
  el.addEventListener(
    'keydown',
    ((web.KeyboardEvent e) => inputHistoryKeydown(input, e)).toJS,
  );
  bool press(String key, {bool shift = false}) {
    final event = web.KeyboardEvent(
      'keydown',
      web.KeyboardEventInit(
        key: key,
        shiftKey: shift,
        cancelable: true,
        bubbles: true,
      ),
    );
    el.dispatchEvent(event);
    return event.defaultPrevented;
  }

  return (el: el, type: write, press: press);
}

void main() {
  test('an input steps through entries and puts the caret at the end', () {
    final f = _mount('input', history: ['one', 'hello']);
    final input = f.el as web.HTMLInputElement;
    f.type('dra');
    expect(f.press('ArrowUp'), isTrue);
    expect(input.value, 'hello');
    expect([input.selectionStart, input.selectionEnd], [5, 5]);
    expect(f.press('ArrowUp', shift: true), isFalse);
    f.press('ArrowUp');
    expect(input.value, 'one');
    f.press('ArrowDown');
    f.press('ArrowDown');
    expect(input.value, 'dra');
    input.readOnly = true;
    expect(f.press('ArrowUp'), isFalse);
    input.readOnly = false;
    input.setAttribute('aria-expanded', 'true');
    expect(f.press('ArrowUp'), isFalse);
    input.removeAttribute('aria-expanded');
    input.type = 'email';
    expect(f.press('ArrowUp'), isFalse);
    expect(input.value, 'dra');
  });

  test('a textarea reaches the entries only from its edge rows', () {
    final f = _mount('textarea', history: ['one']);
    final area = f.el as web.HTMLTextAreaElement;
    f.type('first\nsecond');
    area.setSelectionRange(9, 9);
    expect(f.press('ArrowUp'), isFalse);
    area.setSelectionRange(2, 2);
    expect(f.press('ArrowDown'), isFalse);
    area.setAttribute('data-open', '');
    expect(f.press('ArrowUp'), isFalse);
    area.removeAttribute('data-open');
    expect(f.press('ArrowUp'), isTrue);
    expect(area.value, 'one');
    f.press('ArrowDown');
    expect(area.value, 'first\nsecond');
  });

  test('a wrapped line reaches the entries only from its first row', () {
    final f = _mount('textarea', history: ['one']);
    final area = f.el as web.HTMLTextAreaElement;
    area.style.width = '60px';
    area.style.font = '16px monospace';
    f.type('a long line that wraps over several rows');
    area.setSelectionRange(30, 30);
    expect(f.press('ArrowUp'), isFalse);
    area.setSelectionRange(1, 1);
    expect(f.press('ArrowUp'), isTrue);
    expect(area.value, 'one');
  });
}
