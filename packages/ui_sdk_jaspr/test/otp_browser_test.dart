@TestOn('browser')
library;

import 'dart:async';

import 'dart:js_interop_unsafe';

import 'package:universal_web/js_interop.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show StatefulBuilder;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  void paste(web.HTMLInputElement input, String text) {
    final data = web.DataTransfer()..setData('text/plain', text);
    final event = web.Event(
      'paste',
      web.EventInit(bubbles: true, cancelable: true),
    );
    event.setProperty('clipboardData'.toJS, data);
    input.dispatchEvent(event);
  }

  testClient(
    'committing a partial code from an input method normalizes it once',
    (tester) async {
      final changes = <String>[];
      final c = OtpController(onChange: (change) => changes.add(change.value));
      tester.pumpComponent(
        SdkOtpInput(id: 'ime-code', label: 'Code', controller: c),
      );
      await pumpEventQueue();
      final input =
          web.document.getElementById('ime-code') as web.HTMLInputElement;
      input.dispatchEvent(web.Event('compositionstart'));
      input.value = '１２３';
      input.dispatchEvent(
        web.InputEvent(
          'input',
          web.InputEventInit(
            inputType: 'insertCompositionText',
            isComposing: true,
          ),
        ),
      );
      expect(changes, isEmpty);
      expect(input.value, '１２３');
      input.dispatchEvent(web.Event('compositionend'));
      input.dispatchEvent(web.Event('input'));
      expect(input.value, '123');
      expect(changes, ['123']);
    },
  );

  testClient('controlled typing keeps the draft until its owner responds', (
    tester,
  ) async {
    late final OtpController c;
    var echo = true;
    c = OtpController(
      initial: '12345',
      controlled: true,
      onChange: (change) {
        if (echo) scheduleMicrotask(() => c.syncValue(change.value));
      },
    );
    tester.pumpComponent(
      SdkOtpInput(id: 'async-code', label: 'Code', controller: c),
    );
    await pumpEventQueue();
    final input =
        web.document.getElementById('async-code') as web.HTMLInputElement;
    input.focus();
    if (!web.document.hasFocus()) input.dispatchEvent(web.FocusEvent('focus'));
    c.pressSlot(1);
    expect(web.document.execCommand('insertText', false, '8'), true);
    expect(c.value, '12345');
    expect(input.value, '18345');
    expect((input.selectionStart, input.selectionEnd), (2, 3));
    await pumpEventQueue();
    expect(c.value, '18345');
    expect((input.selectionStart, input.selectionEnd), (2, 3));
    echo = false;
    expect(web.document.execCommand('insertText', false, '9'), true);
    expect(input.value, '18945');
    await pumpEventQueue();
    expect(input.value, '18345');
    expect((input.selectionStart, input.selectionEnd), (2, 3));
  });

  testClient('regrouping a focused code keeps the editor and selected digit', (
    tester,
  ) async {
    final c = OtpController(initial: '12345');
    var starts = <int>[];
    late void Function(List<int>) regroup;
    tester.pumpComponent(
      StatefulBuilder(
        builder: (_, setState) {
          regroup = (value) => setState(() => starts = value);
          return SdkOtpInput(
            id: 'regroup',
            label: 'Code',
            controller: c,
            groupStarts: starts,
          );
        },
      ),
    );
    await pumpEventQueue();
    final input =
        web.document.getElementById('regroup') as web.HTMLInputElement;
    input.focus();
    if (!web.document.hasFocus()) input.dispatchEvent(web.FocusEvent('focus'));
    c.pressSlot(2);
    for (final boundaries in [
      <int>[2, 4],
      <int>[],
    ]) {
      regroup(boundaries);
      await pumpEventQueue();
      expect(web.document.getElementById('regroup'), input);
      expect(web.document.activeElement, input);
      expect((input.selectionStart, input.selectionEnd), (2, 3));
      expect(input.value, '12345');
    }
  });

  testClient(
    'OTP parts reflect value and inherited fieldset state with a first-legend exception',
    (tester) async {
      final c = OtpController(initial: '12', length: 4);
      tester.pumpComponent(
        fieldset(id: 'set', disabled: true, [
          legend([
            SdkOtpInput(
              id: 'exception',
              label: 'Legend code',
              controller: OtpController(),
            ),
          ]),
          SdkOtpInput(
            id: 'state',
            label: 'Code',
            controller: c,
            groupStarts: const [2],
          ),
        ]),
      );
      await pumpEventQueue();
      web.Element el(String id) => web.document.getElementById(id)!;
      final input = el('state') as web.HTMLInputElement;
      final root = input.parentElement!;
      final group = root.querySelector('[data-slot=otp-input-group]')!;
      final separator = root.querySelector('[data-slot=otp-input-separator]')!;
      expect(separator.textContent, '–');
      expect(separator.getAttribute('aria-hidden'), 'true');
      final parts = [root, group, input];
      for (final part in [
        ...parts,
        separator,
        el('state-slot-0'),
        el('state-slot-3'),
      ]) {
        expect(part.hasAttribute('data-disabled'), true);
      }
      expect(el('exception').hasAttribute('data-disabled'), false);
      expect(input.spellcheck, false);
      input.value = '9999';
      input.dispatchEvent(web.Event('input'));
      expect(c.value, '12');
      expect(input.value, '12');
      for (final part in parts) {
        expect(part.hasAttribute('data-filled'), true);
      }
      expect(el('state-slot-0').hasAttribute('data-filled'), true);
      expect(el('state-slot-3').hasAttribute('data-filled'), false);
      el('set').removeAttribute('disabled');
      await pumpEventQueue();
      for (final part in [...parts, separator]) {
        expect(part.hasAttribute('data-disabled'), false);
      }
      input.focus();
      if (!web.document.hasFocus()) {
        input.dispatchEvent(web.FocusEvent('focus'));
      }
      await pumpEventQueue();
      expect(el('state-slot-2').hasAttribute('data-fake-caret'), true);
      c.setValue('1234');
      await pumpEventQueue();
      for (final part in parts) {
        expect(part.hasAttribute('data-complete'), true);
      }
    },
  );

  testClient(
    'deleting and retyping a middle digit preserves the rest of the code',
    (tester) async {
      final c = OtpController(initial: '123456');
      tester.pumpComponent(
        SdkOtpInput(id: 'middle', label: 'Code', controller: c),
      );
      await pumpEventQueue();
      final input =
          web.document.getElementById('middle') as web.HTMLInputElement;
      input.focus();
      if (!web.document.hasFocus()) {
        input.dispatchEvent(web.FocusEvent('focus'));
      }
      c.pressSlot(2);
      expect(web.document.execCommand('delete'), true);
      expect(input.value, '12456');
      expect((input.selectionStart, input.selectionEnd), (2, 2));
      expect(web.document.execCommand('insertText', false, '9'), true);
      expect(c.value, '129456');
      expect((input.selectionStart, input.selectionEnd), (3, 4));
    },
  );
  for (final custom in [false, true]) {
    testClient(
      'incomplete defaults block submission and typed OTPs report only tooShort (custom=$custom)',
      (tester) async {
        final c = OtpController(
          length: 4,
          initial: '12',
          customPattern: custom ? RegExp('[0-9]') : null,
        );
        var submits = 0;
        tester.pumpComponent(
          form(
            id: 'otp-form',
            events: {
              'submit': (e) {
                e.preventDefault();
                submits++;
              },
            },
            [
              SdkOtpInput(
                id: 'validity',
                label: 'Code',
                controller: c,
                name: 'code',
              ),
            ],
          ),
        );
        await pumpEventQueue();
        final input =
            web.document.getElementById('validity') as web.HTMLInputElement;
        final owner = input.form!;
        owner.requestSubmit();
        expect(submits, 0);
        expect(input.validity.valid, false);
        c.clear();
        await pumpEventQueue();
        input.focus();
        // A scripted insert counts as user typing in Firefox. Chromium reserves
        // tooShort for keyboard input, which is covered by the browser keyboard check.
        bool? nativeTooShort;
        input.addEventListener(
          'input',
          ((web.Event _) {
            nativeTooShort = input.validity.tooShort;
          }).toJS,
          true.toJS,
        );
        expect(web.document.execCommand('insertText', false, '1'), true);
        await pumpEventQueue();
        expect(input.value, '1');
        expect(nativeTooShort, isNotNull);
        expect(input.validity.tooShort, nativeTooShort);
        expect(input.validity.patternMismatch, !nativeTooShort!);
        owner.requestSubmit();
        expect(submits, 0);
        c.setValue('1234');
        await pumpEventQueue();
        owner.requestSubmit();
        expect(submits, 1);
        expect(web.FormData(owner).get('code').toString(), '1234');
        owner.reset();
        await pumpEventQueue();
        expect(input.value, '12');
        expect(input.validity.valid, false);
      },
    );
  }

  for (final pointer in ['touch', 'pen', 'mouse']) {
    testClient(
      'a $pointer press selects the displayed RTL code slot for replacement',
      (tester) async {
        final c = OtpController(initial: '1234', length: 4);
        tester.pumpComponent(
          div(
            attributes: {'dir': 'rtl'},
            [
              SdkOtpInput(
                id: 'slots',
                label: 'Code',
                controller: c,
                groupStarts: const [1, 3],
                separatorBuilder: (index) => .text('break $index'),
                slotBuilder: (index, slot) => span(
                  attributes: {
                    'style':
                        'display:inline-block;width:${24 + index * 3}px;height:32px',
                  },
                  [.text(slot.character ?? '')],
                ),
              ),
            ],
          ),
        );
        await pumpEventQueue();
        final input =
            web.document.getElementById('slots') as web.HTMLInputElement;
        input.focus();
        if (!web.document.hasFocus()) {
          input.dispatchEvent(web.FocusEvent('focus'));
        }
        final root = input.parentElement!;
        expect(root.querySelectorAll('input').length, 1);
        expect(root.querySelectorAll('[data-slot=otp-input-group]').length, 3);
        expect(
          root.querySelector('[data-slot=otp-input-separator]')!.textContent,
          'break 1',
        );
        final r = web.document
            .getElementById('slots-slot-1')!
            .getBoundingClientRect();
        final x = (r.left + r.width / 2).round(),
            y = (r.top + r.height / 2).round();
        final down = web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(
            pointerType: pointer,
            clientX: x,
            clientY: y,
            bubbles: true,
            cancelable: true,
          ),
        );
        input.dispatchEvent(down);
        expect(down.defaultPrevented, false);
        final mouse = web.MouseEvent(
          'mousedown',
          web.MouseEventInit(
            clientX: x,
            clientY: y,
            bubbles: true,
            cancelable: true,
          ),
        );
        input.dispatchEvent(mouse);
        expect(mouse.defaultPrevented, pointer == 'mouse');
        if (pointer != 'mouse') expect(c.selection.start, 3);
        input.dispatchEvent(
          web.MouseEvent(
            'click',
            web.MouseEventInit(clientX: x, clientY: y, bubbles: true),
          ),
        );
        expect((input.selectionStart, input.selectionEnd), (1, 2));
        paste(input, '9');
        expect(c.value, '1934');
      },
    );
  }

  testClient(
    'a normalized OTP paste makes one native edit with undo and redo reasons',
    (tester) async {
      final reasons = <OtpReason?>[];
      final c = OtpController(
        initial: '12',
        length: 4,
        onChange: (event) => reasons.add(event.reason),
      );
      tester.pumpComponent(
        SdkOtpInput(id: 'history', label: 'Code', controller: c),
      );
      await pumpEventQueue();
      final input =
          web.document.getElementById('history') as web.HTMLInputElement;
      input.focus();
      if (!web.document.hasFocus()) {
        input.dispatchEvent(web.FocusEvent('focus'));
      }
      input.setSelectionRange(2, 2);
      paste(input, '３-٤');
      await pumpEventQueue();
      expect(c.value, '1234');
      expect(reasons, [OtpReason.paste]);
      expect(web.document.execCommand('undo'), true);
      await pumpEventQueue();
      expect(input.value, '12');
      expect(c.value, '12');
      expect(web.document.execCommand('redo'), true);
      await pumpEventQueue();
      expect(c.value, '1234');
      expect(reasons, [OtpReason.paste, OtpReason.undo, OtpReason.redo]);
    },
  );
  testClient('a vetoed OTP paste requests its change once', (tester) async {
    final reasons = <OtpReason?>[];
    final c = OtpController(
      initial: '12',
      length: 4,
      onChange: (event) {
        reasons.add(event.reason);
        event.cancel();
      },
    );
    tester.pumpComponent(SdkOtpInput(id: 'veto', label: 'Code', controller: c));
    await pumpEventQueue();
    final input = web.document.getElementById('veto') as web.HTMLInputElement;
    input.focus();
    paste(input, '３４５６');
    expect(input.value, '12');
    expect(c.value, '12');
    expect(reasons, [OtpReason.paste]);
  });

  testClient('field naming, state and help references reach the OTP editor', (
    tester,
  ) async {
    final controller = OtpController();
    tester.pumpComponent(
      SdkField(
        id: 'otp',
        label: 'Verification code',
        description: 'Enter the code.',
        error: 'Request another code.',
        invalid: true,
        builder: (field) => SdkOtpInput(
          id: field.id,
          label: 'Code',
          controller: controller,
          inputAttributes: {
            ...field.attributes,
            'aria-labelledby': 'otp-label',
            'aria-busy': 'true',
            'aria-required': 'true',
            'aria-errormessage': 'otp-error',
            'aria-details': 'otp-description',
          },
        ),
      ),
    );
    await pumpEventQueue();
    final input = web.document.getElementById('otp') as web.HTMLInputElement;
    final root = input.parentElement!;
    for (final entry in {
      'aria-label': 'Code',
      'aria-labelledby': 'otp-label',
      'aria-describedby': 'otp-description otp-error',
      'aria-invalid': 'true',
      'aria-busy': 'true',
      'aria-required': 'true',
      'aria-errormessage': 'otp-error',
      'aria-details': 'otp-description',
    }.entries) {
      expect(input.getAttribute(entry.key), entry.value);
      expect(root.hasAttribute(entry.key), isFalse);
    }
    expect(input.required, isFalse);
  });

  testClient(
    'password manager badge reserves space while the editor is focused',
    (tester) async {
      tester.pumpComponent(
        SdkOtpInput(id: 'code', label: 'Code', controller: OtpController()),
      );
      await pumpEventQueue();
      final input = web.document.getElementById('code') as web.HTMLInputElement;
      input.focus();
      expect(web.document.activeElement, input);
      // An inactive Firefox test window updates activeElement without delivering focus.
      if (!web.document.hasFocus()) {
        input.dispatchEvent(web.FocusEvent('focus'));
      }
      final badge = web.document.createElement('com-1password-button');
      web.document.body!.appendChild(badge);
      try {
        await pumpEventQueue();
        expect(
          input.style.width,
          contains('40px'),
          reason:
              'focus=${web.document.activeElement?.id} view=${web.window.innerWidth} right=${input.parentElement!.getBoundingClientRect().right} focused=${input.parentElement!.hasAttribute('data-focused')}',
        );
        badge.remove();
        await pumpEventQueue();
        expect(input.style.width, '100%');
      } finally {
        badge.remove();
      }
    },
  );

  testClient(
    "the browser's selection color is hidden over the slots from the first render",
    (tester) async {
      tester.pumpComponent(
        SdkOtpInput(
          id: 'hidden-code',
          label: 'Code',
          controller: OtpController(initial: '12'),
        ),
      );
      final input =
          web.document.getElementById('hidden-code') as web.HTMLInputElement;
      // The editor draws nothing, so neither its selection nor autofill
      // colors show over the slots; nothing waits for it to bind.
      expect(web.window.getComputedStyle(input).opacity, '0');
      input.select();
      expect(web.window.getComputedStyle(input).opacity, '0');
    },
  );
}
