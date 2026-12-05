@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:ui_sdk_jaspr/testing.dart' show settle;
import 'package:ui_sdk_jaspr/src/input_event.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

@JS('Object.defineProperty')
external void _defineProperty(JSObject target, String name, JSObject spec);
@JS('Reflect.deleteProperty')
external bool _deleteProperty(JSObject target, String name);

/// Reports [platform] as navigator.platform until the returned undo runs.
void Function() _setPlatform(String platform) {
  final spec = JSObject()
    ..setProperty('configurable'.toJS, true.toJS)
    ..setProperty('get'.toJS, (() => platform.toJS).toJS);
  _defineProperty(web.window.navigator, 'platform', spec);
  return () => _deleteProperty(web.window.navigator, 'platform');
}

web.KeyboardEvent _enter({
  bool ctrl = false,
  bool meta = false,
  bool composing = false,
  int keyCode = 13,
}) => web.KeyboardEvent(
  'keydown',
  web.KeyboardEventInit(
    key: 'Enter',
    keyCode: keyCode,
    ctrlKey: ctrl,
    metaKey: meta,
    isComposing: composing,
    bubbles: true,
    cancelable: true,
  ),
);

void main() {
  // text-field-default
  for (final (type, defaultValue, value) in [
    ('number', 'abc', ''),
    ('text', 'Ada\nLovelace', 'AdaLovelace'),
  ]) {
    testClient(
      'the default of a $type input reads back as the browser keeps it',
      (tester) async {
        late TextInputApi api;
        tester.pumpComponent(
          SdkPrimitive(
            definition: inputPrimitive,
            options: SdkInputOptions.declarative(defaultValue: defaultValue),
            builder: (instance) {
              api = instance.api;
              final view = instance.parts.root.resolve(null);
              return SdkDomPart(
                slot: 'root',
                tag: 'input',
                id: 'control',
                attributes: {'type': type, if (view.filled) 'data-filled': ''},
              );
            },
          ),
        );
        await settle();
        final el =
            web.document.getElementById('control') as web.HTMLInputElement;
        expect(el.value, value);
        expect(api.value, value);
        expect(el.hasAttribute('data-filled'), value.isNotEmpty);
      },
    );
  }

  testClient('SdkInput reads back a default the browser sanitized', (
    tester,
  ) async {
    final c = InputController(initial: 'abc');
    tester.pumpComponent(
      SdkInput(id: 'n', controller: c, type: InputType.number),
    );
    await settle();
    final el = web.document.getElementById('n') as web.HTMLInputElement;
    expect(el.value, '');
    expect(c.value, '');
    expect(el.hasAttribute('data-filled'), isFalse);
  });

  // textarea submitShortcut
  testClient(
    'submitShortcut: with mod+enter on Apple platforms, Command+Enter submits',
    (tester) async {
      final restore = _setPlatform('MacIntel');
      addTearDown(restore);
      var submissions = 0;
      tester.pumpComponent(
        form(
          events: {
            'submit': (e) {
              e.preventDefault();
              submissions++;
            },
          },
          [
            SdkInput(
              id: 'body',
              controller: InputController(initial: 'Hi Hollis'),
              multiline: true,
              submitShortcut: TextareaSubmitShortcut.modEnter,
            ),
          ],
        ),
      );
      await settle();
      final el = web.document.getElementById('body')!;
      final ctrl = _enter(ctrl: true);
      el.dispatchEvent(ctrl);
      expect(ctrl.defaultPrevented, isFalse);
      final meta = _enter(meta: true);
      el.dispatchEvent(meta);
      expect(meta.defaultPrevented, isTrue);
      expect(submissions, 1);
    },
  );

  testClient(
    'submitShortcut: outside a form and without onSubmit, the shortcut leaves Enter to add a line',
    (tester) async {
      tester.pumpComponent(
        SdkInput(
          id: 'body',
          controller: InputController(initial: 'Hi Hollis'),
          multiline: true,
          submitShortcut: TextareaSubmitShortcut.enter,
        ),
      );
      await settle();
      final press = _enter();
      web.document.getElementById('body')!.dispatchEvent(press);
      expect(press.defaultPrevented, isFalse);
    },
  );

  testClient(
    "submitShortcut: Safari's last composing Enter (key code 229) submits nothing",
    (tester) async {
      final submitted = <String>[];
      tester.pumpComponent(
        SdkInput(
          id: 'body',
          controller: InputController(initial: 'Hi'),
          multiline: true,
          submitShortcut: TextareaSubmitShortcut.enter,
          onSubmitted: submitted.add,
        ),
      );
      await settle();
      final el = web.document.getElementById('body')!;
      final composing = _enter(composing: true), safari = _enter(keyCode: 229);
      el.dispatchEvent(composing);
      el.dispatchEvent(safari);
      expect(composing.defaultPrevented, isFalse);
      expect(safari.defaultPrevented, isFalse);
      expect(submitted, isEmpty);
      el.dispatchEvent(_enter());
      expect(submitted, ['Hi']);
    },
  );

  // is-composing
  test("isComposing: an Enter during composition, and Safari's last one, belong to the input method", () {
    expect(isComposingKey(_enter(composing: true)), isTrue);
    expect(isComposingKey(_enter(keyCode: 229)), isTrue);
    expect(isComposingKey(_enter()), isFalse);
    expect(isComposingKey(_enter(keyCode: 13)), isFalse);
  });

  test(
    'isComposing: reads an input event for a half-typed word, from the DOM',
    () {
      expect(
        isComposingInput(
          web.InputEvent('input', web.InputEventInit(isComposing: true)),
        ),
        isTrue,
      );
      expect(isComposingInput(web.InputEvent('input')), isFalse);
    },
  );

  // text-field-stopped-input
  test("an edit whose input event a listener stops is read later, still as a program's", () async {
    final sent = <web.Event>{};
    final field = web.document.body!.appendChild(
      web.document.createElement('input'),
    ) as web.HTMLInputElement;
    final adapter = TextFieldAdapter(
      field,
      trusted: (event) => event.isTrusted || sent.contains(event),
    );
    final users = <bool>[];
    final off = adapter.subscribe((change) {
      if (change.isInput) users.add(change.user);
    });
    field.addEventListener(
      'input',
      ((web.Event event) => event.stopPropagation()).toJS,
    );
    field.value = '@';
    final typed = web.InputEvent('input', web.InputEventInit(bubbles: true));
    sent.add(typed);
    field.dispatchEvent(typed);
    adapter.replace((start: 1, end: 1), 'ada ');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(users, [true, false]);
    expect(field.value, '@ada ');
    off();
    field.remove();
  });

  // caret-composition
  test('a committed composition reports the whole commit, as Chrome fires no input after it', () {
    final field = web.document.body!.appendChild(
      web.document.createElement('input'),
    ) as web.HTMLInputElement;
    field.value = 'hi @';
    final adapter = TextFieldAdapter(field);
    final changes = <TextFieldChange>[];
    final off = adapter.subscribe(changes.add);
    void compose(String value) {
      field.dispatchEvent(
        web.InputEvent('beforeinput', web.InputEventInit(isComposing: true)),
      );
      field.value = value;
      field.dispatchEvent(
        web.InputEvent('input', web.InputEventInit(isComposing: true)),
      );
    }

    field.dispatchEvent(web.CompositionEvent('compositionstart'));
    compose('hi @やまだ');
    compose('hi @山田');
    field.dispatchEvent(web.CompositionEvent('compositionend'));
    final inputs = changes.where((change) => change.isInput).toList();
    expect(inputs, hasLength(1));
    expect(inputs.single.range, (start: 4, end: 4));
    expect(inputs.single.inserted, '山田');
    expect(inputs.single.user, isTrue);
    off();
    field.remove();
  });
}
