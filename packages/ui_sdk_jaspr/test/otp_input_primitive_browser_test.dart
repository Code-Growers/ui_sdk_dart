@TestOn('browser')
library;

import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

Component _otp(OtpInputParts parts) {
  final control = parts.control.resolve(null);
  final root = parts.root.resolve(null);
  return SdkDomPart(
    slot: 'root',
    tag: 'div',
    id: 'root',
    attributes: {if (root.complete) 'data-complete': ''},
    children: [
      SdkDomPart(
        slot: 'control',
        tag: 'input',
        id: 'control',
        attributes: {
          'autocomplete': control.autoComplete,
          'inputmode': control.inputMode,
          'maxlength': '${control.length}',
          if (control.name case final name?) 'name': name,
          if (control.required) 'required': '',
          if (control.disabled) 'disabled': '',
        },
      ),
      SdkDomPart(
        slot: 'group',
        tag: 'div',
        children: [
          for (var i = 0; i < control.length; i++)
            SdkDomPart(
              slot: 'slot',
              tag: 'span',
              id: 'slot-$i',
              attributes: {if (parts.slot.resolve(i).active) 'data-active': ''},
              events: {'click': (_) => parts.slot.resolve(i).press()},
              children: [Component.text(parts.slot.resolve(i).character ?? '')],
            ),
        ],
      ),
    ],
  );
}

void main() {
  testClient('an authored OTP input types, filters, pastes and resets', (
    tester,
  ) async {
    final commits = <String>[];
    tester.pumpComponent(
      form(id: 'form', [
        SdkPrimitive(
          definition: otpInputPrimitive,
          options: SdkOtpInputOptions.declarative(
            maxLength: 4,
            defaultValue: '1',
            name: 'code',
            onValueCommit: (value, _) => commits.add(value),
          ),
          builder: (instance) => _otp(instance.parts),
        ),
      ]),
    );
    await pumpEventQueue();
    web.HTMLElement el(String id) =>
        web.document.getElementById(id) as web.HTMLElement;
    final input = el('control') as web.HTMLInputElement;
    final owner = el('form') as web.HTMLFormElement;
    expect(input.value, '1');
    expect(input.getAttribute('pattern'), isNotNull);

    input.focus();
    // A browser without window focus moves focus without focus events.
    if (!web.document.hasFocus()) {
      input.dispatchEvent(web.FocusEvent('focus'));
    }
    await pumpEventQueue();
    final letter = web.InputEvent(
      'beforeinput',
      web.InputEventInit(
        inputType: 'insertText',
        data: 'a',
        cancelable: true,
        bubbles: true,
      ),
    );
    input.dispatchEvent(letter);
    expect(letter.defaultPrevented, isTrue, reason: 'Digits only.');

    input.value = '12';
    input.setSelectionRange(2, 2);
    input.dispatchEvent(
      web.InputEvent(
        'input',
        web.InputEventInit(inputType: 'insertText', data: '2', bubbles: true),
      ),
    );
    await pumpEventQueue();
    expect(el('slot-1').textContent, '2');
    expect(web.FormData(owner).get('code') as String?, '12');

    // Firefox drops clipboard data passed to the event constructor.
    final data = web.DataTransfer()..setData('text/plain', '9 8 7 6');
    final paste = web.Event(
      'paste',
      web.EventInit(bubbles: true, cancelable: true),
    );
    paste.setProperty('clipboardData'.toJS, data);
    input.dispatchEvent(paste);
    await pumpEventQueue();
    expect(input.value, '9876');
    expect(el('root').hasAttribute('data-complete'), isTrue);
    expect(commits, ['9876']);

    el('slot-0').click();
    await pumpEventQueue();
    expect(el('slot-0').hasAttribute('data-active'), isTrue);
    expect((input.selectionStart, input.selectionEnd), (0, 1));

    owner.reset();
    await pumpEventQueue();
    await Future<void>.delayed(Duration.zero);
    await pumpEventQueue();
    expect(input.value, '1');
  });
}
