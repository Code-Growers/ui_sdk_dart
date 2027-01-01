@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

Component _control(
  String slot,
  TextControlState view, {
  String tag = 'input',
}) => SdkDomPart(
  slot: slot,
  tag: tag,
  id: 'control',
  attributes: {
    if (tag == 'input') 'type': view.type,
    if (view.name case final name?) 'name': name,
    if (view.disabled) 'disabled': '',
    if (view.filled) 'data-filled': '',
  },
  events: {
    'input': (event) {
      final target = event.target!;
      final text = tag == 'input'
          ? (target as web.HTMLInputElement).value
          : (target as web.HTMLTextAreaElement).value;
      view.edit(text);
    },
  },
);

void main() {
  test('controlled input and textarea report edits made before binding', () {
    for (final element in <web.HTMLElement>[
      web.HTMLInputElement()..value = 'Ada',
      web.HTMLTextAreaElement()..value = 'Ada',
    ]) {
      final edits = <InputChange>[];
      final c = InputController(controlled: true, onChange: edits.add);
      readBackDefault(element, c);
      expect(edits.single.value, 'Ada');
      expect(edits.single.reason, InputReason.input);
      expect(c.value, '');
    }
  });
  testClient('an authored password field edits, toggles, hides and resets', (
    tester,
  ) async {
    tester.pumpComponent(
      form(id: 'form', [
        SdkPrimitive(
          definition: passwordInputPrimitive,
          options: const SdkInputOptions.declarative(
            defaultValue: 'abc',
            name: 'secret',
          ),
          builder: (instance) {
            final parts = instance.parts;
            final toggle = parts.toggle.resolve(null);
            return SdkDomPart(
              slot: 'root',
              tag: 'div',
              children: [
                _control('control', parts.control.resolve(null)),
                SdkDomPart(
                  slot: 'toggle',
                  tag: 'button',
                  id: 'toggle',
                  attributes: {
                    'type': 'button',
                    'aria-pressed': '${toggle.visible}',
                  },
                  events: {'click': (_) => toggle.press()},
                ),
              ],
            );
          },
        ),
      ]),
    );
    await pumpEventQueue();
    final owner = web.document.getElementById('form') as web.HTMLFormElement;
    final control =
        web.document.getElementById('control') as web.HTMLInputElement;
    expect(control.value, 'abc');
    expect(control.type, 'password');

    control.value = 'hunter2';
    control.dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
    await pumpEventQueue();
    expect(web.FormData(owner).get('secret') as String?, 'hunter2');
    expect(control.hasAttribute('data-filled'), isTrue);

    (web.document.getElementById('toggle') as web.HTMLElement).click();
    await pumpEventQueue();
    expect(control.type, 'text');
    // Firefox submits a form for a dispatched submit event; stay on the page.
    owner.addEventListener(
      'submit',
      ((web.Event e) => e.preventDefault()).toJS,
    );
    owner.requestSubmit();
    await pumpEventQueue();
    expect(control.type, 'password', reason: 'Submitting hides it.');

    owner.reset();
    await pumpEventQueue();
    expect(control.value, 'abc');
  });

  testClient('an authored textarea keeps its text and submits by shortcut', (
    tester,
  ) async {
    final submitted = <String>[];
    tester.pumpComponent(
      SdkPrimitive(
        definition: textareaPrimitive,
        options: SdkInputOptions.declarative(
          defaultValue: 'one',
          submitShortcut: TextareaSubmitShortcut.enter,
          onSubmit: submitted.add,
        ),
        builder: (instance) {
          final view = instance.parts.root.resolve(null);
          return SdkDomPart(
            slot: 'root',
            tag: 'textarea',
            id: 'control',
            events: {
              'input': (event) =>
                  view.edit((event.target as web.HTMLTextAreaElement).value),
              'keydown': (event) {
                final key = event as web.KeyboardEvent;
                if (key.key != 'Enter') return;
                final result = view.submitKey(
                  shift: key.shiftKey,
                  modifier: key.ctrlKey || key.metaKey,
                  alt: key.altKey,
                  composing: key.isComposing,
                );
                if (result != TextSubmitResult.none) key.preventDefault();
              },
            },
          );
        },
      ),
    );
    await pumpEventQueue();
    final area =
        web.document.getElementById('control') as web.HTMLTextAreaElement;
    expect(area.value, 'one', reason: 'The binding fills the textarea.');
    area.value = 'two';
    area.dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
    await pumpEventQueue();
    final enter = web.KeyboardEvent(
      'keydown',
      web.KeyboardEventInit(key: 'Enter', cancelable: true),
    );
    area.dispatchEvent(enter);
    expect(enter.defaultPrevented, isTrue);
    expect(submitted, ['two']);
    area.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'Enter', shiftKey: true),
      ),
    );
    expect(submitted, ['two'], reason: 'Shift+Enter adds a line.');
  });

  testClient('an authored textarea with autoResize grows with its text', (
    tester,
  ) async {
    final text = InputController(initial: 'one');
    var autoResize = true, color = 'red';
    Component field() => SdkPrimitive(
      definition: textareaPrimitive,
      options: SdkInputOptions(controller: text, autoResize: autoResize),
      builder: (_) => SdkDomPart(
        slot: 'root',
        tag: 'textarea',
        id: 'grows',
        attributes: {'rows': '1', 'style': 'color: $color'},
      ),
    );
    late void Function(void Function()) update;
    tester.pumpComponent(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return field();
        },
      ),
    );
    await pumpEventQueue();
    final area =
        web.document.getElementById('grows') as web.HTMLTextAreaElement;
    final one = area.offsetHeight;
    text.setValue('one\ntwo\nthree');
    await pumpEventQueue();
    expect(area.offsetHeight, greaterThan(one + 20));
    update(() => color = 'blue');
    await pumpEventQueue();
    expect(area.style.color, 'blue');
    expect(area.offsetHeight, greaterThan(one + 20));
    update(() => autoResize = false);
    await pumpEventQueue();
    expect(area.style.getPropertyValue('field-sizing'), isEmpty);
  });
}
