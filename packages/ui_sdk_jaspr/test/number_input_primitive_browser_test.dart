@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

Component _number(NumberInputParts parts) {
  final control = parts.control.resolve(null);
  final hidden = parts.hiddenInput.resolve(null);
  Component step(String slot, NumberInputStepState view) => SdkDomPart(
    slot: slot,
    tag: 'button',
    id: slot,
    attributes: {'type': 'button', if (view.disabled) 'disabled': ''},
    events: {
      'pointerdown': (_) => view.pressStart(),
      'pointerup': (_) => view.pressEnd(),
    },
    children: [Component.text(slot == 'increment' ? '+' : '-')],
  );
  return SdkDomPart(
    slot: 'root',
    tag: 'div',
    id: 'root',
    children: [
      SdkDomPart(
        slot: 'group',
        tag: 'div',
        children: [
          step('decrement', parts.decrement.resolve(false)),
          SdkDomPart(
            slot: 'control',
            tag: 'input',
            id: 'control',
            attributes: {
              'type': 'text',
              'role': 'spinbutton',
              'value': control.text,
              'inputmode': control.inputMode.name,
              if (control.valueText case final text?) 'aria-valuetext': text,
              if (control.disabled) 'disabled': '',
            },
            events: {
              'input': (event) =>
                  control.type((event.target as web.HTMLInputElement).value),
              'blur': (_) => control.commit(),
              'keydown': (event) {
                final e = event as web.KeyboardEvent;
                if (control.key(e.key, shift: e.shiftKey, alt: e.altKey)) {
                  e.preventDefault();
                }
              },
              'keyup': (_) => control.keyUp(),
            },
          ),
          step('increment', parts.increment.resolve(false)),
        ],
      ),
      SdkDomPart(
        slot: 'hidden-input',
        tag: 'input',
        id: 'hidden',
        attributes: {
          'type': 'hidden',
          if (hidden.name case final name?) 'name': name,
          'value': hidden.value,
          if (hidden.disabled) 'disabled': '',
        },
      ),
    ],
  );
}

void main() {
  testClient(
    'authored number input parts type, step, submit, reset and follow the page language',
    (tester) async {
      web.document.documentElement!.setAttribute('lang', 'de-DE');
      addTearDown(() => web.document.documentElement!.removeAttribute('lang'));
      late void Function(void Function()) update;
      var locked = false;
      final commits = <double?>[];
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return form(id: 'form', [
              fieldset(disabled: locked, [
                SdkPrimitive(
                  definition: numberInputPrimitive,
                  options: SdkNumberInputOptions.declarative(
                    defaultValue: 1.5,
                    max: 3,
                    step: 0.5,
                    name: 'amount',
                    onValueCommit: (value, _) => commits.add(value),
                  ),
                  builder: (instance) => _number(instance.parts),
                ),
              ]),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      web.HTMLInputElement control() => el('control') as web.HTMLInputElement;
      String? submitted() =>
          web.FormData(el('form') as web.HTMLFormElement).get('amount')
              as String?;
      final events = <String>[];
      for (final name in ['input', 'change']) {
        el('hidden').addEventListener(
          name,
          ((web.Event _) => events.add(
            '$name ${(el('hidden') as web.HTMLInputElement).value}',
          )).toJS,
        );
      }

      expect(control().value, '1,5', reason: 'German decimals.');
      expect(submitted(), '1.5');

      control().focus();
      control().value = '2,5';
      control().dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
      // An unfocused test window sends no blur event.
      control().dispatchEvent(web.Event('blur'));
      await pumpEventQueue();
      expect(submitted(), '2.5');
      expect(commits, [2.5]);
      expect(events, [
        'input 2.5',
        'change 2.5',
      ], reason: 'Listeners read the new value.');

      el('increment').dispatchEvent(web.PointerEvent('pointerdown'));
      el('increment').dispatchEvent(web.PointerEvent('pointerup'));
      await pumpEventQueue();
      expect(control().value, '3');
      expect(submitted(), '3');
      expect(el('increment').hasAttribute('disabled'), isTrue);

      (el('form') as web.HTMLFormElement).reset();
      await pumpEventQueue();
      expect(submitted(), '1.5');
      expect(control().value, '1,5');

      update(() => locked = true);
      await pumpEventQueue();
      expect(el('increment').hasAttribute('disabled'), isTrue);
      expect(el('decrement').hasAttribute('disabled'), isTrue);
    },
  );

  testClient(
    'a reset restores the default text after the browser resets fields',
    (tester) async {
      // Without a page language the browser's language formats the text.
      web.document.documentElement!.setAttribute('lang', 'en');
      addTearDown(() => web.document.documentElement!.removeAttribute('lang'));
      final controller = NumberInputController(
        initial: 2,
        defaultValue: 1.5,
        step: 0.5,
      );
      tester.pumpComponent(
        form(id: 'form', [
          SdkPrimitive(
            definition: numberInputPrimitive,
            options: SdkNumberInputOptions(
              controller: controller,
              name: 'amount',
            ),
            builder: (instance) => _number(instance.parts),
          ),
        ]),
      );
      await pumpEventQueue();
      final owner = web.document.getElementById('form') as web.HTMLFormElement;
      final control =
          web.document.getElementById('control') as web.HTMLInputElement;
      control.value = '1.5';
      control.dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
      control.dispatchEvent(web.Event('blur'));
      await pumpEventQueue();
      expect(controller.value, 1.5);
      expect(
        control.defaultValue,
        isNot('1.5'),
        reason: 'Jaspr sets the property, not the value attribute.',
      );

      // A reset button fires reset, runs microtasks, then resets each field to
      // its default value.
      owner.dispatchEvent(web.Event('reset', web.EventInit(cancelable: true)));
      await Future<void>.microtask(() {});
      control.value = control.defaultValue;
      await pumpEventQueue();
      expect(controller.value, 1.5);
      expect(control.value, '1.5');
      expect(web.FormData(owner).get('amount') as String?, '1.5');
    },
  );
}
