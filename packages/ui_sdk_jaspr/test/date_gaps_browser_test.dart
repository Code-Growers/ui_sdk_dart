@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/segment_submit.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream date-input, date-picker and calendar cases that need a DOM.

web.HTMLInputElement _input(String id) =>
    web.document.getElementById(id) as web.HTMLInputElement;

void _key(web.EventTarget target, String key) => target.dispatchEvent(
  web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(
      key: key,
      bubbles: true,
      cancelable: true,
      composed: true,
    ),
  ),
);

String? _focused() => web.document.activeElement?.id;

void main() {
  group('date input', () {
    testClient("left and right follow the page's direction", (tester) async {
      tester.pumpComponent(
        div(
          attributes: {'dir': 'rtl'},
          [
            SdkDateInput(
              id: 'd',
              label: 'Date',
              controller: DateInputController(initial: '2026-11-02'),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      _input('d-day').focus();
      _key(_input('d-day'), 'ArrowLeft');
      expect(_focused(), 'd-year');
    });

    testClient(
      'Backspace works from the key alone, as WebKit sends no beforeinput on an empty segment',
      (tester) async {
        final c = DateInputController(initial: '2026-11-02');
        tester.pumpComponent(
          SdkDateInput(id: 'd', label: 'Date', controller: c),
        );
        await pumpEventQueue();
        _input('d-day').focus();
        _key(_input('d-day'), 'Backspace');
        expect(c.value, isNull);
        await pumpEventQueue();
        expect(_input('d-day').value, '');
        _key(_input('d-day'), 'Backspace');
        expect(_focused(), 'd-month');
      },
    );

    testClient("the page's language orders the segments", (tester) async {
      tester.pumpComponent(
        div(
          attributes: {'lang': 'de-DE'},
          [
            SdkPrimitive(
              definition: dateInputPrimitive,
              options: const SdkDateInputOptions.declarative(
                id: 'due',
                defaultValue: '2026-11-02',
              ),
              builder: (_) => const SdkDateInputPart(),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('due')!;
      final text = StringBuffer();
      for (
        var node = root.firstElementChild;
        node != null;
        node = node.nextElementSibling
      ) {
        if (node.getAttribute('data-slot') == 'date-input-form-input') continue;
        text.write(
          node.isA<web.HTMLInputElement>()
              ? (node as web.HTMLInputElement).value
              : node.textContent,
        );
      }
      expect(text.toString(), '02.11.2026');
    });

    testClient('an input outside its form still stops that form submitting', (
      tester,
    ) async {
      tester.pumpComponent(
        div([
          form(id: 'outside', []),
          SdkDateInput(
            id: 'required',
            label: 'Date',
            form: 'outside',
            controller: DateInputController(required: true),
          ),
          form(id: 'bounded', []),
          SdkDateInput(
            id: 'early',
            label: 'Date',
            form: 'bounded',
            controller: DateInputController(
              initial: '2026-11-02',
              min: '2026-11-05',
            ),
          ),
        ]),
      );
      await pumpEventQueue();
      final outside =
          web.document.getElementById('outside') as web.HTMLFormElement;
      expect(outside.checkValidity(), false);
      final bounded =
          web.document.getElementById('bounded') as web.HTMLFormElement;
      expect(bounded.checkValidity(), false);
    });

    testClient(
      'Enter keeps a digit still waiting for the next, before the form submits',
      (tester) async {
        final c = TimeInputController(
          initial: '09:30',
          hourCycle: HourCycle.h24,
        );
        String? submitted;
        tester.pumpComponent(
          form(
            id: 'f',
            events: {
              'submit': (e) {
                e.preventDefault();
                submitted = web.FormData(
                  e.target as web.HTMLFormElement,
                ).get('at') as String?;
              },
            },
            [SdkTimeInput(id: 't', label: 'Time', name: 'at', controller: c)],
          ),
        );
        await pumpEventQueue();
        final minute = _input('t-minute')..focus();
        minute.value = '4';
        minute.dispatchEvent(
          web.InputEvent('input', web.InputEventInit(bubbles: true)),
        );
        expect(c.value, '09:30');
        expect(minute.value, '4');
        _key(minute, 'Enter');
        expect(c.value, '09:04');
        expect(submitted, '09:04');
      },
    );
  });

  group('Enter beside segments', () {
    ({int Function() submits, void Function() enter, void Function() dispose})
    formWith(web.Node root, [String extra = '']) {
      final form = web.document.createElement('form') as web.HTMLFormElement;
      form.innerHTML =
          '<input class="segment"><input class="segment"><input class="note">$extra'
              .toJS;
      if (root.isA<web.ShadowRoot>()) {
        (root as web.ShadowRoot).append(form);
      } else {
        (root as web.Element).append(form);
      }
      final segments = form.querySelectorAll('.segment');
      final unbinds = [
        for (var i = 0; i < segments.length; i++)
          bindSegmentSubmit(segments.item(i) as web.HTMLInputElement),
      ];
      var submits = 0;
      form.addEventListener(
        'submit',
        ((web.Event e) {
          e.preventDefault();
          submits++;
        }).toJS,
      );
      return (
        submits: () => submits,
        enter: () => _key(form.querySelector('.note')!, 'Enter'),
        dispose: () {
          for (final unbind in unbinds) {
            unbind();
          }
          form.remove();
        },
      );
    }

    test('submits a form inside a shadow root', () {
      final host = web.document.createElement('div');
      web.document.body!.append(host);
      final f = formWith(host.attachShadow(web.ShadowRootInit(mode: 'open')));
      f.enter();
      expect(f.submits(), 1);
      f.dispose();
      host.remove();
    });

    test('leaves a form with an image button to the browser', () {
      final f = formWith(web.document.body!, '<input type="image">');
      f.enter();
      expect(f.submits(), 0);
      f.dispose();
    });
  });

  testClient(
    "a field a framework rendered before its root read the page's language keeps its date",
    (tester) async {
      final day = DateTime.utc(2026, 10, 16);
      final picker = DatePickerController(initial: [day]);
      tester.pumpComponent(
        div(
          attributes: {'lang': 'de'},
          [SdkDatePicker(id: 'due', label: 'Due', controller: picker)],
        ),
      );
      await pumpEventQueue();
      final field = _input('due-field-0');
      expect(field.value, '16.10.2026');
      expect(field.hasAttribute('aria-invalid'), false);
      expect(field.validity.valid, true);
      expect(picker.value, [day]);
    },
  );

  for (final (name, picker) in [
    (
      'before min',
      () => DatePickerController(
        initial: [DateTime.utc(2027, 3, 10)],
        min: DateTime.utc(2027, 3, 15),
      ),
    ),
    (
      'after max',
      () => DatePickerController(
        initial: [DateTime.utc(2027, 3, 10)],
        max: DateTime.utc(2027, 3, 9),
      ),
    ),
    (
      'unavailable',
      () => DatePickerController(
        initial: [DateTime.utc(2027, 3, 10)],
        unavailable: (day) => day == DateTime.utc(2027, 3, 10),
      ),
    ),
  ]) {
    testClient('a date it holds $name is invalid and blocks its form', (
      tester,
    ) async {
      tester.pumpComponent(
        form(id: 'held-form', [
          SdkDatePicker(
            id: 'end',
            label: 'End',
            name: 'end',
            controller: picker(),
          ),
        ]),
      );
      await pumpEventQueue();
      final field = _input('end-field-0');
      expect(field.getAttribute('aria-invalid'), 'true');
      expect(
        (web.document.getElementById('held-form') as web.HTMLFormElement)
            .checkValidity(),
        false,
      );
    });
  }

  group('calendar', () {
    final today = DateTime.utc(2026, 10, 16);
    web.HTMLElement day(String date) =>
        web.document.getElementById('c-$date') as web.HTMLElement;

    testClient('Left and Right swap in a right-to-left page', (tester) async {
      tester.pumpComponent(
        div(
          attributes: {'dir': 'rtl'},
          [
            SdkCalendar(
              id: 'c',
              controller: CalendarController(today: today, initial: [today]),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      day('2026-10-16').focus();
      _key(day('2026-10-16'), 'ArrowLeft');
      await pumpEventQueue();
      expect(_focused(), 'c-2026-10-17');
    });

    // Safari focuses nothing on mousedown, so the click's own focus call is
    // what moves focus.
    void safariPress(web.HTMLElement el) {
      el.dispatchEvent(
        web.PointerEvent('pointerdown', web.PointerEventInit(bubbles: true)),
      );
      el.dispatchEvent(
        web.PointerEvent('pointerup', web.PointerEventInit(bubbles: true)),
      );
      el.dispatchEvent(
        web.MouseEvent('click', web.MouseEventInit(bubbles: true, detail: 1)),
      );
    }

    void pointer(web.HTMLElement el, String type, {int button = 0}) =>
        el.dispatchEvent(
          web.PointerEvent(
            type,
            web.PointerEventInit(bubbles: true, button: button),
          ),
        );

    testClient('a Safari press focuses the day it clicks', (tester) async {
      final heard = <ValueChange<DateTime, CalendarNavigationReason>>[];
      final c = CalendarController(today: today, onFocusedChange: heard.add);
      tester.pumpComponent(SdkCalendar(id: 'c', controller: c));
      await pumpEventQueue();
      day('2026-10-16').focus();
      safariPress(day('2026-10-20'));
      await pumpEventQueue();
      expect(_focused(), 'c-2026-10-20');
      expect(
        heard.map((change) => (change.value, change.reason)),
        contains((
          DateTime.utc(2026, 10, 20),
          CalendarNavigationReason.itemPress,
        )),
      );
    });

    testClient(
      'a Safari press on a day a refused press left focuses it once focus is allowed',
      (tester) async {
        var refuse = true;
        final c = CalendarController(
          today: today,
          onFocusedChange: (change) {
            if (refuse) change.cancel();
          },
        );
        tester.pumpComponent(SdkCalendar(id: 'c', controller: c));
        await pumpEventQueue();
        day('2026-10-16').focus();
        final target = day('2026-10-20');
        pointer(target, 'pointerdown');
        target.focus();
        pointer(target, 'pointerup');
        target.dispatchEvent(
          web.MouseEvent('click', web.MouseEventInit(bubbles: true, detail: 1)),
        );
        await pumpEventQueue();
        expect(_focused(), 'c-2026-10-16');
        refuse = false;
        safariPress(day('2026-10-20'));
        await pumpEventQueue();
        expect(_focused(), 'c-2026-10-20');
      },
    );

    testClient(
      "a refused press released off its day doesn't keep a later click from focusing it",
      (tester) async {
        var refuse = true;
        final c = CalendarController(
          today: today,
          onFocusedChange: (change) {
            if (refuse) change.cancel();
          },
        );
        tester.pumpComponent(SdkCalendar(id: 'c', controller: c));
        await pumpEventQueue();
        day('2026-10-16').focus();
        pointer(day('2026-10-20'), 'pointerdown');
        day('2026-10-20').focus();
        pointer(day('2026-10-16'), 'pointerup');
        await pumpEventQueue();
        refuse = false;
        day('2026-10-20').click();
        await pumpEventQueue();
        expect(_focused(), 'c-2026-10-20');
      },
    );

    testClient(
      "a refused press that never clicks, like a right-button one, doesn't keep a later click from focusing its day",
      (tester) async {
        var refuse = true;
        final c = CalendarController(
          today: today,
          onFocusedChange: (change) {
            if (refuse) change.cancel();
          },
        );
        tester.pumpComponent(SdkCalendar(id: 'c', controller: c));
        await pumpEventQueue();
        day('2026-10-16').focus();
        pointer(day('2026-10-20'), 'pointerdown', button: 2);
        day('2026-10-20').focus();
        pointer(day('2026-10-20'), 'pointerup', button: 2);
        await pumpEventQueue();
        refuse = false;
        day('2026-10-20').click();
        await pumpEventQueue();
        expect(_focused(), 'c-2026-10-20');
      },
    );
  });
}
