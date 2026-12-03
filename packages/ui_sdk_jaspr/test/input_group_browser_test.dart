@TestOn('browser')
library;

import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:universal_web/js_interop.dart';
import 'package:ui_sdk_jaspr/src/controller_view.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'a composed group follows the first native editor through writes, reset and replacement',
    (tester) async {
      tester.pumpComponent(
        form(id: 'owner', [
          SdkInputGroup.wrap(
            div(id: 'nested', [
              input(type: InputType.hidden, value: 'token'),
              div([
                textarea(id: 'native', [.text('base')]),
              ]),
            ]),
          ),
        ]),
      );
      await pumpEventQueue();
      final host = web.document.getElementById('nested')!;
      final group = host.parentElement!;
      final area =
          web.document.getElementById('native') as web.HTMLTextAreaElement;
      web.HTMLButtonElement? clear() =>
          group.querySelector('[data-slot=input-clear]')
              as web.HTMLButtonElement?;
      expect(clear(), isNotNull);
      var edits = 0;
      area.addEventListener('input', ((web.Event _) => edits++).toJS);
      clear()!.click();
      await pumpEventQueue();
      expect(area.value, '');
      expect(edits, 1);
      expect(web.document.activeElement, area);
      expect(clear(), isNull);
      (web.document.getElementById('owner') as web.HTMLFormElement).reset();
      await pumpEventQueue();
      expect(clear(), isNotNull);
      area.readOnly = true;
      await pumpEventQueue();
      expect(group.hasAttribute('data-readonly'), true);
      expect(clear(), isNull);
      final replacement =
          web.document.createElement('input') as web.HTMLInputElement;
      area.replaceWith(replacement);
      await pumpEventQueue();
      expect(group.hasAttribute('data-filled'), false);
      expect(group.hasAttribute('data-readonly'), false);
      area.value = 'detached';
      replacement.value = 'script';
      await pumpEventQueue();
      expect(group.hasAttribute('data-filled'), true);
      replacement.disabled = true;
      await pumpEventQueue();
      expect(group.hasAttribute('data-disabled'), true);
      expect(clear(), isNull);
      replacement.disabled = false;
      await pumpEventQueue();
      replacement.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
        ),
      );
      expect(replacement.value, '');
      await pumpEventQueue();
      expect(clear(), isNull);
    },
  );
  testClient(
    'clearing a wrapped SDK editor preserves cancellation and the clear reason',
    (tester) async {
      final reasons = <InputReason?>[];
      final c = InputController(
        initial: 'keep',
        onChange: (event) {
          reasons.add(event.reason);
          event.cancel();
        },
      );
      tester.pumpComponent(
        SdkInputGroup.wrap(div([SdkInput(id: 'wrapped', controller: c)])),
      );
      await pumpEventQueue();
      final clear = web.document.querySelector(
        '[data-slot=input-clear]',
      ) as web.HTMLButtonElement;
      clear.click();
      expect(c.value, 'keep');
      expect(reasons, [InputReason.clear]);
      expect(web.document.activeElement?.id, 'wrapped');
    },
  );

  for (final forceFallback in [false, true]) {
    testClient(
      'textarea height follows value, reset, width and a live opt-out (fallback=$forceFallback)',
      (tester) async {
        if (forceFallback) {
          final css = globalContext.getProperty<JSObject>('CSS'.toJS);
          final original = css.getProperty<JSFunction>('supports'.toJS);
          css.setProperty(
            'supports'.toJS,
            ((JSString property, JSString value) =>
                    property.toDart == 'field-sizing'
                    ? false.toJS
                    : original.callAsFunction(css, property, value)
                          as JSBoolean)
                .toJS,
          );
          addTearDown(() => css.setProperty('supports'.toJS, original));
        }
        final c = InputController(), mode = InputController(initial: 'on');
        tester.pumpComponent(
          form(id: 'auto-form', [
            div(
              id: 'width',
              attributes: {'style': 'width:240px'},
              [
                ControllerView(
                  controller: mode,
                  builder: () => SdkInput(
                    id: 'auto',
                    multiline: true,
                    controller: c,
                    autoResize: mode.value == 'on',
                    attributes: {
                      'style':
                          'width:100%;min-height:28px;max-height:110px;box-sizing:border-box;'
                          'font:16px/20px sans-serif;padding:2px;border:1px solid;'
                          '${forceFallback || mode.value == "off" ? "height:28px;" : ""}'
                          '${forceFallback ? "field-sizing:fixed!important;" : ""}',
                    },
                  ),
                ),
              ],
            ),
          ]),
        );
        await Future<void>.delayed(const Duration(milliseconds: 80));
        final area =
            web.document.getElementById('auto') as web.HTMLTextAreaElement;
        final empty = area.offsetHeight;
        c.setValue('one\ntwo\nthree');
        await pumpEventQueue();
        expect(area.offsetHeight, greaterThan(empty + 30));
        area.value = List.filled(20, 'line').join('\n');
        expect(area.offsetHeight, 110);
        expect(area.scrollHeight, greaterThan(area.clientHeight));
        (web.document.getElementById('auto-form') as web.HTMLFormElement)
            .reset();
        await pumpEventQueue();
        expect(area.offsetHeight, empty);
        area.value = 'hello world hello world hello world';
        final wide = area.offsetHeight;
        (web.document.getElementById('width') as web.HTMLElement).style.width =
            '90px';
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(area.offsetHeight, greaterThan(wide));
        mode.setValue('off');
        await pumpEventQueue();
        expect(area.offsetHeight, 28);
        if (forceFallback) {
          final object = globalContext.getProperty<JSObject>('Object'.toJS);
          expect(
            object
                .callMethod<JSBoolean>('hasOwn'.toJS, area, 'value'.toJS)
                .toDart,
            false,
          );
        }
      },
    );
  }

  for (final multiline in [false, true]) {
    testClient(
      'composition retains a vetoed draft and restores the caret at commit (multiline=$multiline)',
      (tester) async {
        final requests = <(String, bool)>[];
        final c = InputController(
          initial: 'ad',
          onChange: (event) {
            requests.add((event.value, event.composing));
            if (event.value.contains('1')) event.cancel();
          },
        );
        tester.pumpComponent(
          SdkInput(id: 'ime', controller: c, multiline: multiline),
        );
        await pumpEventQueue();
        final el = web.document.getElementById('ime')!;
        final area = multiline ? el as web.HTMLTextAreaElement : null;
        final input = multiline ? null : el as web.HTMLInputElement;
        area?.value = 'ax1d';
        input?.value = 'ax1d';
        area?.setSelectionRange(3, 3);
        input?.setSelectionRange(3, 3);
        el.dispatchEvent(
          web.InputEvent(
            'input',
            web.InputEventInit(isComposing: true, bubbles: true),
          ),
        );
        await pumpEventQueue();
        expect(c.value, 'ad');
        expect(area?.value ?? input!.value, 'ax1d');
        el.dispatchEvent(
          web.Event('compositionend', web.EventInit(bubbles: true)),
        );
        expect(area?.value ?? input!.value, 'ad');
        expect(area?.selectionStart ?? input!.selectionStart, 1);
        expect(requests, [('ax1d', true), ('ax1d', false)]);
      },
    );
  }

  testClient(
    'descriptions and only matching field errors name a native invalid input',
    (tester) async {
      final c = InputController();
      tester.pumpComponent(
        SdkField(
          id: 'mail',
          label: 'Email',
          required: true,
          descriptions: const [FieldText('work', 'Use your work address')],
          errors: const [
            FieldErrorMessage(
              'missing',
              'Enter an email',
              match: FieldValidity.valueMissing,
            ),
            FieldErrorMessage(
              'bad',
              'Check the address',
              match: FieldValidity.typeMismatch,
            ),
          ],
          builder: (f) => f.input(c, type: InputType.email),
        ),
      );
      await pumpEventQueue();
      final el = web.document.getElementById('mail') as web.HTMLInputElement;
      expect(el.getAttribute('aria-describedby'), 'work');
      expect(el.checkValidity(), false);
      await pumpEventQueue();
      expect(el.getAttribute('aria-describedby'), 'work missing');
      el.value = 'invalid';
      el.dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
      await pumpEventQueue();
      expect(el.getAttribute('aria-describedby'), 'work bad');
      expect(web.document.getElementById('missing'), isNull);
    },
  );

  testClient(
    'textarea ignores IME and Shift+Enter and submits its owner form',
    (tester) async {
      var submissions = 0;
      tester.pumpComponent(
        form(
          events: {
            'submit': (event) {
              event.preventDefault();
              submissions++;
            },
          },
          [
            SdkInput(
              id: 'body',
              controller: InputController(initial: 'draft'),
              multiline: true,
              autoResize: true,
              submitShortcut: TextareaSubmitShortcut.enter,
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('body') as web.HTMLTextAreaElement;
      void enter({bool composing = false, bool shift = false}) =>
          editor.dispatchEvent(
            web.KeyboardEvent(
              'keydown',
              web.KeyboardEventInit(
                key: 'Enter',
                bubbles: true,
                cancelable: true,
                isComposing: composing,
                shiftKey: shift,
              ),
            ),
          );
      enter(composing: true);
      enter(shift: true);
      expect(submissions, 0);
      enter();
      expect(submissions, 1);
      expect(editor.style.getPropertyValue('field-sizing'), 'content');
    },
  );
  testClient('clear returns focus and native form omits disabled field sets', (
    tester,
  ) async {
    final c = InputController(initial: 'hello');
    tester.pumpComponent(
      form(id: 'form', [
        SdkFieldSet(
          id: 'set',
          legend: 'Contact',
          description: 'Details',
          children: [
            SdkInputGroup(
              input: SdkInput(id: 'query', name: 'q', controller: c),
            ),
          ],
        ),
      ]),
    );
    await pumpEventQueue();
    final field = web.document.getElementById('query')!;
    (web.document.querySelector('#set button') as web.HTMLButtonElement)
        .click();
    await pumpEventQueue();
    expect(c.value, isEmpty);
    expect(web.document.activeElement, field);
    c.setValue('again');
    web.document.getElementById('set')!.setAttribute('disabled', '');
    await pumpEventQueue();
    final data = web.FormData(
      web.document.getElementById('form') as web.HTMLFormElement,
    );
    expect(data.has('q'), false);
    expect(field.matches(':disabled'), true);
    final group = field.closest('[data-slot="input-group"]')!;
    expect(group.hasAttribute('data-disabled'), true);
    expect(group.querySelector('[data-slot="input-clear"]'), isNull);
    web.document.getElementById('set')!.removeAttribute('disabled');
    await pumpEventQueue();
    expect(group.hasAttribute('data-disabled'), false);
    expect(group.querySelector('[data-slot="input-clear"]'), isNotNull);
  });
  testClient(
    'input groups in a first legend still inherit an outer disabled fieldset',
    (tester) async {
      final c = InputController(initial: 'draft');
      tester.pumpComponent(
        fieldset(id: 'outer', [
          fieldset(disabled: true, [
            legend([
              SdkInputGroup(
                input: SdkInput(id: 'in-legend', controller: c),
              ),
            ]),
          ]),
        ]),
      );
      await pumpEventQueue();
      final editor = web.document.getElementById('in-legend')!;
      final group = editor.closest('[data-slot="input-group"]')!;
      expect(group.hasAttribute('data-disabled'), false);
      expect(group.querySelector('button'), isNotNull);
      web.document.getElementById('outer')!.setAttribute('disabled', '');
      await pumpEventQueue();
      expect(group.hasAttribute('data-disabled'), true);
      expect(group.querySelector('button'), isNull);
      expect(c.value, 'draft');
    },
  );
}
