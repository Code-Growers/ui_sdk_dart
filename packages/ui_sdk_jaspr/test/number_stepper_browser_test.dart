@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'a word-only unit can be entered, spoken and submitted as a number',
    (tester) async {
      final c = NumberInputController(
        initial: 1,
        formatOptions: const NumberInputFormat(
          style: NumberInputStyle.unit,
          unit: 'day',
          unitDisplay: NumberUnitDisplay.long,
        ),
      );
      tester.pumpComponent(
        form(
          attributes: {'lang': 'ar-EG'},
          [
            SdkNumberInput(
              id: 'days',
              name: 'days',
              label: 'Days',
              controller: c,
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('days')! as web.HTMLInputElement;
      expect(editor.value, 'يوم');
      editor.value = '-يومان';
      editor.dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
      editor.dispatchEvent(web.Event('blur'));
      await pumpEventQueue();
      expect(c.value, -2);
      expect(editor.getAttribute('aria-valuetext'), contains('-يومان'));
      expect(web.FormData(editor.form!).get('days')?.dartify(), '-2');
    },
  );

  testClient(
    'a scrub cursor mounts outside transformed ancestors and stays hidden until pointer lock',
    (tester) async {
      final c = NumberInputController(initial: 2);
      tester.pumpComponent(
        div(
          id: 'transformed',
          attributes: {'style': 'transform:translate(50px,30px)'},
          [
            SdkNumberInput(
              id: 'qty',
              label: 'Quantity',
              controller: c,
              scrubLabel: 'Drag',
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final handle = web.document.querySelector(
        '[data-slot=number-input-scrub-area]',
      )!;
      web.Element? cursor() => web.document.querySelector(
        '[data-slot=number-input-scrub-area-cursor]',
      );
      expect(cursor(), isNull);
      void send(web.EventTarget target, String type, double x) =>
          target.dispatchEvent(
            web.PointerEvent(
              type,
              {
                    'pointerType': 'pen',
                    'pointerId': 6,
                    'isPrimary': true,
                    'clientX': x,
                    'clientY': 12.5,
                    'bubbles': true,
                  }.jsify()
                  as web.PointerEventInit,
            ),
          );
      send(handle, 'pointerdown', 10.25);
      await pumpEventQueue();
      expect(cursor()!.closest('#transformed'), isNull);
      expect(web.document.body!.contains(cursor()), true);
      expect(web.window.getComputedStyle(cursor()!).visibility, 'hidden');
      // A declined pointer lock can release capture while the button is down.
      send(handle, 'lostpointercapture', 10.25);
      send(web.document, 'pointermove', 16.25);
      send(web.document, 'pointerup', 16.25);
      await pumpEventQueue();
      expect(c.value, 5);
      expect(cursor(), isNull);
    },
  );
  testClient(
    'a disabled fieldset locks an external scrub handle and exempts its first legend',
    (tester) async {
      final c = NumberInputController(initial: 2),
          inLegend = NumberInputController(initial: 1);
      tester.pumpComponent(
        form(id: 'order', [
          fieldset(id: 'group', [
            legend([
              SdkNumberInput(
                id: 'legend-qty',
                label: 'Legend quantity',
                controller: inLegend,
                name: 'legend',
              ),
            ]),
            SdkNumberInput(
              id: 'qty',
              label: 'Quantity',
              controller: c,
              name: 'quantity',
            ),
          ]),
          SdkNumberScrubArea(controller: c, child: .text('Drag')),
        ]),
      );
      await pumpEventQueue();
      final group =
          web.document.getElementById('group')! as web.HTMLFieldSetElement;
      final owner =
          web.document.getElementById('order')! as web.HTMLFormElement;
      final handle = web.document.querySelector(
        '[data-slot=number-input-scrub-area]',
      )!;
      group.disabled = true;
      await pumpEventQueue();
      expect(c.isDisabled, true);
      expect(inLegend.isDisabled, false);
      expect(web.FormData(owner).has('quantity'), false);
      expect(web.FormData(owner).has('legend'), true);
      expect(c.stepBy(1), false);
      c.focus();
      expect(c.focusRequest, 0);
      void press() => handle.dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(
            pointerId: 7,
            pointerType: 'pen',
            isPrimary: true,
            clientX: 0,
            bubbles: true,
          ),
        ),
      );
      press();
      expect(c.scrubbing, false);
      group.disabled = false;
      await pumpEventQueue();
      press();
      expect(c.scrubbing, true);
      web.document.dispatchEvent(
        web.PointerEvent(
          'pointermove',
          web.PointerEventInit(
            pointerId: 7,
            pointerType: 'pen',
            clientX: 6,
            bubbles: true,
          ),
        ),
      );
      web.document.dispatchEvent(
        web.PointerEvent(
          'pointerup',
          web.PointerEventInit(pointerId: 7, bubbles: true),
        ),
      );
      expect(c.value, 5);
      expect(web.FormData(owner).get('quantity')?.dartify(), '5');
    },
  );

  testClient(
    'fine percent steps update the localized value and its numeric form entry',
    (tester) async {
      final c = NumberInputController(
        initial: 0.12,
        formatOptions: const NumberInputFormat(style: NumberInputStyle.percent),
      );
      tester.pumpComponent(
        form(
          attributes: {'lang': 'de'},
          [
            SdkNumberInput(
              id: 'rate',
              label: 'Rate',
              name: 'rate',
              controller: c,
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('rate')! as web.HTMLInputElement;
      for (var i = 0; i < 2; i++) {
        editor.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: 'ArrowUp', altKey: true),
          ),
        );
        editor.dispatchEvent(
          web.KeyboardEvent('keyup', web.KeyboardEventInit(key: 'ArrowUp')),
        );
      }
      await pumpEventQueue();
      expect(editor.value, contains('12,2'));
      expect(editor.getAttribute('aria-valuetext'), editor.value);
      expect(web.FormData(editor.form!).get('rate')?.dartify(), '0.122');
    },
  );

  testClient(
    'the nearest page language controls display and parsing while form values stay numeric',
    (tester) async {
      final c = NumberInputController(initial: 1234.5, step: 0.1);
      tester.pumpComponent(
        form(
          id: 'order',
          attributes: {'lang': 'en'},
          [
            div(
              attributes: {'lang': 'de_DE.UTF-8'},
              [
                SdkNumberInput(
                  id: 'qty',
                  label: 'Quantity',
                  controller: c,
                  name: 'qty',
                ),
                SdkNumberInput(
                  id: 'fixed',
                  label: 'Fixed',
                  controller: NumberInputController(initial: 1.5, locale: 'en'),
                ),
              ],
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('qty')! as web.HTMLInputElement;
      final fixed =
          web.document.getElementById('fixed')! as web.HTMLInputElement;
      expect(editor.value, '1.234,5');
      expect(editor.getAttribute('aria-valuetext'), '1.234,5');
      expect(fixed.value, '1.5');
      editor.value = '2,5';
      editor.dispatchEvent(web.InputEvent('input'));
      editor.dispatchEvent(web.FocusEvent('blur'));
      expect(c.value, 2.5);
      expect(editor.value, '2,5');
      expect(web.FormData(editor.form!).get('qty')?.dartify(), '2.5');
      final section = editor.closest('[lang]')!;
      section.setAttribute('lang', 'en-u-nu-arab');
      await pumpEventQueue();
      expect(editor.value, '٢٫٥');
      expect(c.acceptsDraft('٣٫٧'), isTrue);
      expect(c.parse('٣٫٧'), 3.7);
      section.setAttribute('lang', 'en-u-nu-deva');
      await pumpEventQueue();
      expect(editor.value, '२.५');
      expect(editor.getAttribute('aria-valuetext'), '२.५');
      expect(fixed.value, '1.5');
      expect(web.FormData(editor.form!).get('qty')?.dartify(), '2.5');
      expect(parseNumber('४.५', locale: 'en-u-nu-deva'), 4.5);
      expect(isPartialNumber('४.', locale: 'en-u-nu-deva'), isTrue);
    },
  );

  testClient(
    'scrubbing follows its pointer outside the handle and flushes grouped steps at release',
    (tester) async {
      final edits = <double?>[], commits = <double?>[];
      final c = NumberInputController(
        initial: 0,
        onChange: (event) => edits.add(event.value),
        onCommit: (value, _) => commits.add(value),
      );
      tester.pumpComponent(
        SdkNumberInput(
          id: 'qty',
          label: 'Quantity',
          controller: c,
          scrubLabel: 'Drag',
        ),
      );
      await pumpEventQueue();
      final handle = web.document.querySelector(
        '[data-slot=number-input-scrub-area]',
      )!;
      bool send(
        String type,
        int x, {
        int pointer = 2,
        bool primary = true,
        String kind = 'pen',
        int buttons = 1,
      }) => (type == 'pointerdown' ? handle : web.document).dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            pointerId: pointer,
            pointerType: kind,
            isPrimary: primary,
            clientX: x,
            buttons: buttons,
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      send('pointerdown', 10, primary: false);
      expect(c.scrubbing, false);
      send('pointerdown', 10);
      send('pointermove', 12);
      send('pointermove', 18);
      send('pointermove', 50, pointer: 3);
      expect(edits, isEmpty);
      send('pointerup', 18, buttons: 0);
      expect(edits, [4]);
      expect(commits, [4]);
      expect(c.focusRequest, 0);
      expect(c.scrubbing, false);

      send('pointerdown', 10);
      send('pointermove', 12);
      send('pointerup', 12, buttons: 0);
      expect(c.value, 5);
      expect(c.focusRequest, 1);
      expect(web.document.activeElement?.id, 'qty');
      send('pointerdown', 10, kind: 'mouse');
      send('pointermove', 12, kind: 'mouse');
      send('pointermove', 40, kind: 'mouse', buttons: 0);
      expect(c.value, 6);
      expect(c.scrubbing, false);
      send('pointerdown', 10);
      send('pointermove', 14);
      send('pointercancel', 14, buttons: 0);
      expect(commits, [4, 5, 6, 8]);
      expect(c.focusRequest, 2);
      await pumpEventQueue();
      expect(edits, [4, 5, 6, 8]);

      send('pointerdown', 10);
      send('pointermove', 12);
      send('pointermove', 16);
      final nextFrame = Completer<void>();
      web.window.requestAnimationFrame(((num _) => nextFrame.complete()).toJS);
      await nextFrame.future;
      expect(edits.last, 11);
      expect(commits.last, 8);
      send('pointermove', 20);
      send('pointerup', 20, buttons: 0);
      expect(edits, [4, 5, 6, 8, 11, 13]);
      expect(commits.last, 13);
    },
  );
  testClient(
    'candidate selection keys leave both numeric controls and the IME in charge of their values',
    (tester) async {
      final c = NumberInputController(initial: 4);
      final slider = SliderController(initial: [4]);
      tester.pumpComponent(
        div([
          SdkNumberInput(id: 'qty', label: 'Quantity', controller: c),
          SdkSlider(
            id: 'level',
            controller: slider,
            thumbLabel: (_) => 'Level',
          ),
        ]),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('qty')! as web.HTMLInputElement;
      final thumb = web.document.querySelector('#level input[type=range]')!;
      bool arrow(web.Element target, {bool composing = false, int code = 38}) =>
          target.dispatchEvent(
            web.KeyboardEvent(
              'keydown',
              web.KeyboardEventInit(
                key: 'ArrowUp',
                keyCode: code,
                isComposing: composing,
                cancelable: true,
                bubbles: true,
              ),
            ),
          );
      for (final target in [editor, thumb]) {
        expect(arrow(target, composing: true), true);
        expect(arrow(target, code: 229), true);
      }
      editor.value = '２';
      editor.dispatchEvent(
        web.InputEvent('input', web.InputEventInit(isComposing: true)),
      );
      expect(c.value, 4);
      expect(slider.values, [4]);
      editor.dispatchEvent(web.CompositionEvent('compositionend'));
      expect(c.value, 2);
      expect(arrow(editor), false);
      expect(c.value, 3);
      expect(arrow(thumb), false);
      expect(slider.values, [5]);
    },
  );
  testClient(
    'external form reset keeps an owned draft and requests an explicit default',
    (tester) async {
      final reasons = <NumberInputReason>[];
      late final NumberInputController owned;
      owned = NumberInputController(
        initial: 3,
        controlled: true,
        onChange: (event) => reasons.add(event.reason),
      );
      late final NumberInputController amount;
      var accept = false;
      amount = NumberInputController(
        initial: 7,
        defaultValue: 1.5,
        controlled: true,
        onChange: (event) {
          reasons.add(event.reason);
          if (accept) amount.syncValue(event.value);
        },
      );
      tester.pumpComponent(
        div([
          form(id: 'order', []),
          SdkNumberInput(
            id: 'qty',
            label: 'Quantity',
            controller: owned,
            name: 'qty',
            form: 'order',
          ),
          SdkNumberInput(
            id: 'amount',
            label: 'Amount',
            controller: amount,
            name: 'amount',
            form: 'order',
          ),
        ]),
      );
      await pumpEventQueue();
      final owner =
          web.document.getElementById('order')! as web.HTMLFormElement;
      final editor =
          web.document.getElementById('qty')! as web.HTMLInputElement;
      owned.syncValue(5);
      editor.value = '05.';
      editor.dispatchEvent(web.InputEvent('input'));
      owner.reset();
      await pumpEventQueue();
      expect(editor.value, '05.');
      expect(web.FormData(owner).get('qty')?.dartify(), '5');
      expect(web.FormData(owner).get('amount')?.dartify(), '7');
      final cancel = ((web.Event event) => event.preventDefault()).toJS;
      owner.addEventListener('reset', cancel);
      accept = true;
      owner.reset();
      await pumpEventQueue();
      expect(amount.value, 7);
      owner.removeEventListener('reset', cancel);
      owner.reset();
      await pumpEventQueue();
      expect(web.FormData(owner).get('amount')?.dartify(), '1.5');
      expect(reasons, [NumberInputReason.reset, NumberInputReason.reset]);
      amount.setDefault(null);
      expect(web.FormData(owner).get('amount')?.dartify(), '1.5');
      owner.reset();
      await pumpEventQueue();
      expect(amount.value, isNull);
      expect(web.FormData(owner).get('amount')?.dartify(), '');
    },
  );

  testClient(
    'an unnamed number field bubbles its changes without submitting a value',
    (tester) async {
      tester.pumpComponent(
        form(id: 'order', [
          SdkNumberInput(
            id: 'qty',
            label: 'Quantity',
            controller: NumberInputController(),
          ),
        ]),
      );
      await pumpEventQueue();
      final owner =
          web.document.getElementById('order')! as web.HTMLFormElement;
      final targets = <web.EventTarget?>[];
      owner.addEventListener(
        'change',
        ((web.Event event) => targets.add(event.target)).toJS,
      );
      (owner.querySelector('[data-slot=number-input-increment]')!
              as web.HTMLButtonElement)
          .click();
      await pumpEventQueue();
      expect(targets, [
        owner.querySelector('[data-slot=number-input-hidden-input]'),
      ]);
      expect(web.FormData(owner).has('qty'), false);
    },
  );

  testClient('the form receives numeric input events and a single net change', (
    tester,
  ) async {
    var veto = false;
    final c = NumberInputController(
      initial: 0,
      onChange: (event) {
        if (veto) event.cancel();
      },
    );
    tester.pumpComponent(
      form(id: 'order', [
        SdkNumberInput(
          id: 'qty',
          label: 'Quantity',
          controller: c,
          name: 'quantity',
        ),
      ]),
    );
    await pumpEventQueue();
    final owner = web.document.getElementById('order')! as web.HTMLFormElement;
    final hidden = owner.querySelector(
      '[data-slot=number-input-hidden-input]',
    )!;
    final editor = web.document.getElementById('qty')!;
    final events = <(String, String, bool)>[];
    final record = ((web.Event event) {
      if (event.target == hidden) {
        final value = (web.FormData(owner).get('quantity') as JSString).toDart;
        events.add((event.type, value, event.composed));
      }
    }).toJS;
    owner.addEventListener('input', record);
    owner.addEventListener('change', record);
    Future<void> key(String type, String key) async {
      editor.dispatchEvent(
        web.KeyboardEvent(type, web.KeyboardEventInit(key: key, bubbles: true)),
      );
      await pumpEventQueue();
    }

    await key('keydown', 'ArrowUp');
    await key('keydown', 'ArrowUp');
    await key('keyup', 'ArrowUp');
    await key('keyup', 'ArrowUp');
    expect(events, [
      ('input', '1', true),
      ('input', '2', true),
      ('change', '2', false),
    ]);
    events.clear();
    await key('keydown', 'ArrowUp');
    await key('keydown', 'ArrowDown');
    await key('keyup', 'ArrowDown');
    expect(events, [('input', '3', true), ('input', '2', true)]);
    events.clear();
    c.stepBy(1);
    c.endInteraction();
    await pumpEventQueue();
    expect(events, [('input', '3', true)]);
    events.clear();
    c.setValue(8);
    c.syncValue(9);
    veto = true;
    await key('keydown', 'ArrowDown');
    await key('keyup', 'ArrowDown');
    expect(events, isEmpty);
    expect((web.FormData(owner).get('quantity') as JSString).toDart, '9');
  });

  testClient(
    'composition commits full-width decimals and a malformed fractional group is refused',
    (tester) async {
      final c = NumberInputController(initial: 0, step: 0.1);
      tester.pumpComponent(
        SdkNumberInput(
          id: 'qty',
          label: 'Quantity',
          controller: c,
          name: 'qty',
        ),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('qty')! as web.HTMLInputElement;
      editor.dispatchEvent(web.CompositionEvent('compositionstart'));
      editor.value = '－１２．５';
      editor.dispatchEvent(
        web.InputEvent('input', web.InputEventInit(isComposing: true)),
      );
      expect(c.value, 0);
      editor.dispatchEvent(web.CompositionEvent('compositionend'));
      editor.dispatchEvent(web.FocusEvent('blur'));
      expect(c.value, -12.5);
      expect(editor.value, '-12.5');
      final hidden =
          web.document.getElementById('qty-form-value')!
              as web.HTMLInputElement;
      expect(hidden.value, '-12.5');
      editor.setSelectionRange(editor.value.length, editor.value.length);
      final allowed = editor.dispatchEvent(
        web.InputEvent(
          'beforeinput',
          web.InputEventInit(
            data: ',',
            inputType: 'insertText',
            cancelable: true,
          ),
        ),
      );
      expect(allowed, false);
    },
  );

  testClient(
    'each step button reports its own availability and points to the editor',
    (tester) async {
      final c = NumberInputController(initial: 0, min: 0, max: 5);
      late StateSetter update;
      var owner = c, blocked = true;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkNumberInput(
              id: 'qty',
              label: 'Quantity',
              controller: owner,
              incrementDisabled: blocked,
              required: true,
            );
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLButtonElement button(String slot) =>
          web.document.querySelector('[data-slot=number-input-$slot]')!
              as web.HTMLButtonElement;
      final up = button('increment'), down = button('decrement');
      expect(up.disabled, true);
      expect(up.hasAttribute('data-at-bound'), false);
      expect(down.hasAttribute('data-at-bound'), true);
      expect(up.tabIndex, -1);
      expect(up.getAttribute('aria-controls'), 'qty');
      final editor = web.document.getElementById('qty')!;
      expect(editor.getAttribute('inputmode'), 'numeric');
      expect(editor.getAttribute('spellcheck'), 'false');
      expect(up.getAttribute('aria-disabled'), 'true');
      up.click();
      expect(c.value, 0);
      update(() => blocked = false);
      await pumpEventQueue();
      button('increment').click();
      expect(c.value, 1);
      final readOnly = NumberInputController(initial: 2, readOnly: true);
      update(() => owner = readOnly);
      await pumpEventQueue();
      final readonly = button('decrement');
      expect(readonly.disabled, false);
      expect(readonly.getAttribute('aria-disabled'), 'true');
      expect(readonly.hasAttribute('data-readonly'), true);
      expect(readonly.hasAttribute('data-required'), true);
      readonly.click();
      expect(readOnly.value, 2);
    },
  );

  testClient(
    'pointer modality determines the first step, focus and cancellation',
    (tester) async {
      final commits = <double?>[], sources = <ChangeSource>[];
      final c = NumberInputController(
        initial: 0,
        onCommit: (value, _) => commits.add(value),
        onChange: (_) => sources.add(currentChangeSource),
      );
      tester.pumpComponent(
        SdkNumberInput(id: 'qty', label: 'Quantity', controller: c),
      );
      await pumpEventQueue();
      final btn =
          web.document.querySelector('[data-slot=number-input-increment]')!
              as web.HTMLButtonElement;
      final rect = btn.getBoundingClientRect();
      final x = rect.left.round() + 1, y = rect.top.round() + 1;
      void send(
        String type,
        String kind, {
        int pointer = 2,
        int? at,
        bool primary = true,
        bool shift = false,
      }) {
        (type == 'pointerdown' ? btn : web.document).dispatchEvent(
          web.PointerEvent(
            type,
            web.PointerEventInit(
              pointerType: kind,
              pointerId: pointer,
              isPrimary: primary,
              buttons: type == 'pointerup' ? 0 : 1,
              clientX: at ?? x,
              clientY: y,
              cancelable: true,
              bubbles: true,
              shiftKey: shift,
            ),
          ),
        );
      }

      send('pointerdown', 'touch');
      expect(c.value, 0);
      expect(btn.hasAttribute('data-holding'), true);
      send('pointerup', 'touch', pointer: 3);
      expect(commits, isEmpty);
      send('pointerup', 'touch');
      expect(c.value, 1);
      expect(commits, [1]);
      expect(sources, [ChangeSource.programmatic]);
      send('pointerdown', 'pen');
      send('pointercancel', 'pen');
      expect(c.value, 1);
      send('pointerdown', 'pen', primary: false);
      send('pointerup', 'pen');
      expect(c.value, 1);
      send('pointerdown', 'pen');
      send('pointerup', 'pen', shift: true);
      expect(c.value, 11);
      expect(sources.last, ChangeSource.programmatic);
      send('pointerdown', 'mouse');
      expect(c.value, 12);
      expect(web.document.activeElement?.id, 'qty');
      send('pointermove', 'mouse', at: rect.right.round() + 20);
      await Future<void>.delayed(const Duration(milliseconds: 470));
      expect(btn.hasAttribute('data-held'), true);
      expect(c.value, 12);
      send('pointermove', 'mouse');
      await Future<void>.delayed(const Duration(milliseconds: 140));
      expect(c.value, greaterThan(12));
      web.document.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
        ),
      );
      final stopped = c.value;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(c.value, stopped);
      expect(btn.hasAttribute('data-held'), false);
      expect(commits, [1, 11, stopped]);
      send('pointerup', 'mouse');
      await pumpEventQueue();
      btn.click();
      expect(c.value, stopped! + 1);
    },
  );

  testClient(
    'a rejected first step stops repeats even while the button stays enabled',
    (tester) async {
      var changes = 0;
      final c = NumberInputController(
        initial: 0,
        onChange: (change) {
          changes++;
          change.cancel();
        },
      );
      tester.pumpComponent(
        SdkNumberInput(id: 'qty', label: 'Quantity', controller: c),
      );
      await pumpEventQueue();
      final btn = web.document.querySelector(
        '[data-slot=number-input-increment]',
      )!;
      btn.dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(
            pointerType: 'mouse',
            pointerId: 5,
            buttons: 1,
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 520));
      expect(changes, 1);
      expect(c.value, 0);
      web.document.dispatchEvent(
        web.PointerEvent('pointerup', web.PointerEventInit(pointerId: 5)),
      );
      expect(btn.hasAttribute('data-holding'), false);
    },
  );

  testClient(
    'a held touch on a step button swallows the click sent a task after its release',
    (tester) async {
      final c = NumberInputController(initial: 0);
      var clicks = 0;
      tester.pumpComponent(
        div(
          events: {'click': (_) => clicks++},
          [SdkNumberInput(id: 'qty', label: 'Quantity', controller: c)],
        ),
      );
      await pumpEventQueue();
      final btn = web.document.querySelector(
        '[data-slot=number-input-increment]',
      )!;
      final rect = btn.getBoundingClientRect();
      void send(String type) =>
          (type == 'pointerdown' ? btn : web.document).dispatchEvent(
            web.PointerEvent(
              type,
              web.PointerEventInit(
                pointerType: 'touch',
                pointerId: 2,
                isPrimary: true,
                buttons: type == 'pointerup' ? 0 : 1,
                clientX: rect.left.round() + 1,
                clientY: rect.top.round() + 1,
                cancelable: true,
                bubbles: true,
              ),
            ),
          );
      void click() => btn.dispatchEvent(
        web.MouseEvent(
          'click',
          web.MouseEventInit(detail: 1, cancelable: true, bubbles: true),
        ),
      );
      send('pointerdown');
      await Future<void>.delayed(const Duration(milliseconds: 520));
      send('pointerup');
      final held = c.value!;
      expect(held, greaterThan(0));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      click();
      expect(clicks, 0);
      expect(c.value, held);
      send('pointerdown');
      send('pointerup');
      click();
      expect(clicks, 1);
      expect(c.value, held + 1);
    },
  );
}
