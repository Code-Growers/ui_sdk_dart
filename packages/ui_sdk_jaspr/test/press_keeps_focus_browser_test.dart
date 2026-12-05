@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Ported from upstream packages/core/test/press-keeps-focus.test.ts.

web.PointerEvent press(web.Element target) {
  final event = web.PointerEvent(
    'pointerdown',
    web.PointerEventInit(bubbles: true, cancelable: true),
  );
  target.dispatchEvent(event);
  return event;
}

web.HTMLElement list(String html) {
  final el = web.document.createElement('div') as web.HTMLElement;
  el.innerHTML = html.toJS;
  web.document.body!.append(el);
  el.addEventListener(
    'pointerdown',
    ((web.Event event) => holdFocus(event, el)).toJS,
  );
  return el;
}

void main() {
  tearDown(() => web.document.body!.textContent = '');

  test('a press on the element keeps focus where it is', () {
    final el = list('<span>Apple</span>');
    expect(press(el.querySelector('span')!).defaultPrevented, isTrue);
  });

  test('a press on a field inside the element focuses the field', () {
    final el = list(
      '<input aria-label="Search"><div contenteditable="true"><b>Note</b></div>',
    );
    expect(press(el.querySelector('input')!).defaultPrevented, isFalse);
    expect(press(el.querySelector('b')!).defaultPrevented, isFalse);
  });

  test(
    'a press on a field a portal renders from inside the element focuses the '
    'field',
    () {
      final el = list('<span>Apple</span>');
      final input = web.document.createElement('input');
      web.document.body!.append(input);
      // A portal's events reach the parts around it in the component tree.
      input.addEventListener(
        'pointerdown',
        ((web.Event event) => holdFocus(event, el)).toJS,
      );
      expect(press(input).defaultPrevented, isFalse);
    },
  );

  test("a press on a part's non-editable item inside an editor keeps the caret "
      'in the editor', () {
    final editor = web.document.createElement('div') as web.HTMLElement;
    editor.contentEditable = 'true';
    web.document.body!.append(editor);
    final el = web.document.createElement('div') as web.HTMLElement;
    el.innerHTML = '<span contenteditable="false"><b>Item</b></span>'.toJS;
    editor.append(el);
    el.addEventListener(
      'pointerdown',
      ((web.Event event) => holdFocus(event, el)).toJS,
    );
    expect(press(el.querySelector('b')!).defaultPrevented, isTrue);
  });

  test(
    "a press on a token's remove button keeps the caret in the editor around "
    'it',
    () {
      final editor = web.document.createElement('div') as web.HTMLElement;
      editor.contentEditable = 'true';
      editor.innerHTML = '<span contenteditable="false"><button type="button">Remove</button></span>'
          .toJS;
      web.document.body!.append(editor);
      final button = editor.querySelector('button')!;
      final events = pressKeepsFocus();
      for (final type in events.keys) {
        button.addEventListener(type, events[type]!.toJS);
      }
      expect(press(button).defaultPrevented, isTrue);
    },
  );
}
