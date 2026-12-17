@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

void main() {
  testClient(
    'preset and clear bubble native events with the updated form value',
    (tester) async {
      final changes = <String>[];
      final c = DatePickerController();
      tester.pumpComponent(
        form(
          events: {
            for (final name in ['input', 'change'])
              name: (event) => changes.add(
                '$name:${(event.target as web.HTMLInputElement).value}',
              ),
          },
          [
            SdkDatePicker(
              id: 'delivery',
              label: 'Delivery',
              controller: c,
              name: 'day',
            ),
          ],
        ),
      );
      await pumpEventQueue();
      c.applyPreset(DatePickerPreset('Today', [DateTime(2026, 12, 17)]));
      await pumpEventQueue();
      c.clear();
      await pumpEventQueue();
      c.setValue([DateTime(2026, 12, 18)]);
      await pumpEventQueue();
      expect(changes, [
        'input:2026-12-17',
        'change:2026-12-17',
        'input:',
        'change:',
      ]);
    },
  );

  for (final retain in [false, true]) {
    testClient('date picker calendar lifetime follows keepMounted=$retain', (
      tester,
    ) async {
      final owner = DatePickerController();
      tester.pumpComponent(
        retain
            ? SdkDatePicker(
                id: 'day',
                label: 'Day',
                controller: owner,
                keepMounted: true,
              )
            : SdkDatePicker(id: 'day', label: 'Day', controller: owner),
      );
      await pumpEventQueue();
      web.Element? calendar() => web.document.getElementById('day-calendar');
      final trigger = web.document.getElementById('day-trigger')!;
      expect(trigger.hasAttribute('aria-controls'), isFalse);
      expect(calendar() != null, retain);
      owner.setOpen(true);
      await pumpEventQueue();
      expect(trigger.getAttribute('aria-controls'), 'day-popup');
      final first = calendar()!;
      owner.setOpen(false);
      await pumpEventQueue();
      expect(trigger.hasAttribute('aria-controls'), isFalse);
      expect(first.isConnected, retain);
      if (retain) expect(first.closest('[hidden]'), isNotNull);
      owner.setOpen(true);
      await pumpEventQueue();
      expect(calendar() == first, retain);
    });
  }
  testClient('owner close preserves focus outside the date picker', (
    tester,
  ) async {
    final c = DatePickerController(controlledOpen: false, dismissible: false);
    tester.pumpComponent(
      div([
        input(id: 'outside'),
        button(id: 'preferred', [.text('Preferred return')]),
        SdkDatePicker(
          id: 'day',
          label: 'Day',
          controller: c,
          finalFocusSelector: '#preferred',
        ),
      ]),
    );
    await pumpEventQueue();
    c.syncOpen(true);
    await pumpEventQueue();
    final outside = web.document.getElementById('outside') as web.HTMLElement;
    outside.focus();
    expect(web.document.activeElement, outside);
    c.syncOpen(false);
    await pumpEventQueue();
    expect(web.document.activeElement, outside);
  });
  testClient(
    'a closing date sheet can animate while the next popover takes focus',
    (tester) async {
      final picker = DatePickerController(controlledOpen: false);
      final next = PopoverController<void, void>();
      final completed = <bool>[];
      tester.pumpComponent(
        div([
          Component.element(
            tag: 'style',
            children: [
              .text(
                '@keyframes sdkDateExit {to{opacity:0}} [data-slot=choice-popup][data-closed]:not([hidden]){animation:sdkDateExit 10s linear}',
              ),
            ],
          ),
          SdkDatePicker(
            id: 'date',
            label: 'Date',
            controller: picker,
            presentation: PopupPresentation.sheet,
            keepMounted: true,
            onOpenChangeComplete: completed.add,
          ),
          SdkPopover<void, void>(
            id: 'next',
            label: 'Next',
            trigger: 'More',
            controller: next,
            initialFocusSelector: '#action',
            content: (_) => input(id: 'action'),
          ),
        ]),
      );
      await pumpEventQueue();
      picker.syncOpen(true);
      await pumpEventQueue();
      final panel = web.document.querySelector(
        '[data-slot=choice-popup]',
      ) as web.HTMLDialogElement;
      expect(panel.matches(':modal'), isTrue);
      picker.syncOpen(false);
      next.open();
      await pumpEventQueue();
      expect(panel.hasAttribute('inert'), isTrue);
      expect(panel.hasAttribute('hidden'), isFalse);
      expect(completed, [true]);
      expect(web.document.activeElement?.id, 'action');
      panel.getAnimations().toDart.single.finish();
      await pumpEventQueue();
      expect(panel.hasAttribute('hidden'), isTrue);
      expect(completed, [true, false]);
      expect(web.document.activeElement?.id, 'action');
      next.close();
      picker.syncOpen(true);
      await pumpEventQueue();
      picker.syncOpen(false);
      await pumpEventQueue();
      expect(panel.matches(':popover-open'), isTrue);
      picker.syncOpen(true);
      await pumpEventQueue();
      expect(panel.matches(':modal'), isTrue);
      expect(panel.hasAttribute('inert'), isFalse);
      expect(completed, [true, false, true, true]);
    },
  );
  for (final sheet in [false, true]) {
    testClient(
      'owner-closed date picker yields focus to the next popup (sheet=$sheet)',
      (tester) async {
        final picker = DatePickerController(controlledOpen: false);
        final next = PopoverController<void, void>();
        var visits = 0;
        tester.pumpComponent(
          div([
            button(id: 'destination', [.text('Destination')]),
            SdkDatePicker(
              id: 'date',
              label: 'Date',
              controller: picker,
              presentation: sheet
                  ? PopupPresentation.sheet
                  : PopupPresentation.popover,
              finalFocusTarget: PopupFocusTarget.resolve(() {
                visits++;
                return web.document.getElementById('destination')
                    as web.HTMLElement?;
              }),
            ),
            SdkPopover<void, void>(
              id: 'next',
              label: 'Next',
              trigger: 'More',
              controller: next,
              initialFocusSelector: '#action',
              content: (_) => input(id: 'action'),
            ),
          ]),
        );
        await pumpEventQueue();
        picker.syncOpen(true);
        await pumpEventQueue();
        picker.syncOpen(false);
        next.open();
        await pumpEventQueue();
        expect(visits, 0);
        expect(web.document.activeElement?.id, 'action');
        next.close();
        await pumpEventQueue();
        picker.syncOpen(true);
        await pumpEventQueue();
        picker.syncOpen(false);
        await pumpEventQueue();
        expect(web.document.activeElement?.id, 'destination');
      },
    );
  }
  testClient(
    'typing the start and clicking the end submits a single ISO range',
    (tester) async {
      final day = DateTime.utc(2026, 10, 1);
      final picker = DatePickerController(
        today: day,
        range: true,
        locale: 'de',
      );
      tester.pumpComponent(
        SdkDatePicker(
          id: 'stay',
          label: 'Arrival',
          controller: picker,
          name: 'checkin',
          endName: 'checkout',
        ),
      );
      await pumpEventQueue();
      final start =
          web.document.getElementById('stay-field-0') as web.HTMLInputElement;
      start.focus();
      start.value = '20. Oktober';
      start.dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
      start.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Enter', bubbles: true),
        ),
      );
      final trigger =
          web.document.getElementById('stay-trigger') as web.HTMLElement;
      expect(trigger.getAttribute('aria-label'), 'Choose dates');
      trigger.click();
      await pumpEventQueue();
      expect(picker.value, isEmpty);
      expect(
        web.document
            .getElementById('stay-calendar-2026-10-20')!
            .hasAttribute('data-anchor'),
        true,
      );
      final endDay = web.document.getElementById(
        'stay-calendar-2026-10-23',
      ) as web.HTMLElement;
      endDay.dispatchEvent(web.Event('pointerenter'));
      await pumpEventQueue();
      expect(endDay.hasAttribute('data-range-end'), true);
      expect(endDay.hasAttribute('data-preview'), true);
      expect(
        web.document
            .getElementById('stay-calendar-2026-10-21')!
            .hasAttribute('data-range-middle'),
        true,
      );
      expect(picker.value, isEmpty);
      endDay.click();
      await pumpEventQueue();
      expect(picker.isOpen, false);
      expect(
        trigger.getAttribute('aria-label'),
        'Choose dates, Dienstag, 20. Oktober 2026 to Freitag, 23. Oktober 2026',
      );
      expect(
        (web.document.getElementById(
          'stay-field-1',
        ) as web.HTMLInputElement).value,
        '23.10.2026',
      );
      expect(
        (web.document.querySelector(
          '[name=checkin]',
        ) as web.HTMLInputElement).value,
        '2026-10-20',
      );
      expect(
        (web.document.querySelector(
          '[name=checkout]',
        ) as web.HTMLInputElement).value,
        '2026-10-23',
      );
    },
  );
  testClient(
    'picker inherits the nearest language for its editor and calendar',
    (tester) async {
      final day = DateTime.utc(2026, 12, 7);
      final picker = DatePickerController(initial: [day]);
      tester.pumpComponent(
        div(
          attributes: {'lang': 'en'},
          [
            div(
              attributes: {'lang': 'de_DE.UTF-8'},
              [
                SdkDatePicker(
                  id: 'language',
                  label: 'Date',
                  controller: picker,
                ),
              ],
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final editor = web.document.getElementById(
        'language-field-0',
      ) as web.HTMLInputElement;
      expect(editor.value, '07.12.2026');
      expect(editor.placeholder, 'TT.MM.JJJJ');
      expect(
        web.document
            .getElementById('language-trigger')!
            .getAttribute('aria-label'),
        'Choose date, Montag, 7. Dezember 2026',
      );
      editor.focus();
      editor.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 'ArrowDown',
            altKey: true,
            bubbles: true,
            cancelable: true,
          ),
        ),
      );

      await pumpEventQueue();
      expect(picker.isOpen, true);
      expect(web.document.activeElement?.id, 'language-calendar-2026-12-07');
      void pressDay(String key) {
        web.document.activeElement!.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
          ),
        );
      }

      pressDay('PageUp');
      await pumpEventQueue();
      expect(web.document.activeElement?.id, 'language-calendar-2026-11-07');
      pressDay('Escape');
      await pumpEventQueue();
      (web.document.getElementById('language-trigger') as web.HTMLElement)
          .click();
      await pumpEventQueue();
      expect(web.document.activeElement?.id, 'language-calendar-2026-12-07');
      expect(picker.calendar.weekStartsOn, 1);
      expect(
        web.document.querySelector('[role=grid]')!.getAttribute('aria-label'),
        'Dezember 2026',
      );
    },
  );
  testClient(
    'period selectors respect bounds and presets commit back to the editor',
    (tester) async {
      final day = DateTime.utc(2026, 4, 16);
      final c = DatePickerController(
        today: DateTime.utc(2026, 3, 1),
        min: DateTime.utc(2026, 3, 1),
        max: DateTime.utc(2026, 12, 1),
      );
      final preset = DatePickerPreset('Release day', [day]);
      tester.pumpComponent(
        SdkDatePicker(
          id: 'period',
          presentation: PopupPresentation.sheet,
          label: 'Release',
          controller: c,
          monthSelectLabel: 'Month',
          yearSelectLabel: 'Year',
          presets: [preset],
        ),
      );
      await pumpEventQueue();
      (web.document.getElementById('period-trigger') as web.HTMLButtonElement)
          .click();
      await pumpEventQueue();
      expect(web.document.querySelector('dialog:modal'), isNotNull);
      final month = web.document.querySelector(
        'select[aria-label="Month"]',
      ) as web.HTMLSelectElement;
      expect(
        (month.querySelector(
          'option[value="1"]',
        ) as web.HTMLOptionElement).disabled,
        true,
      );
      month.value = '5';
      month.dispatchEvent(web.Event('change', web.EventInit(bubbles: true)));
      await pumpEventQueue();
      expect(c.calendar.month, DateTime.utc(2026, 5));
      (web.document.querySelector(
        '#period-popup button',
      ) as web.HTMLButtonElement).click();
      await pumpEventQueue();
      expect(c.value, [day]);
      expect(c.isOpen, false);
      expect(web.document.querySelector('dialog:modal'), isNull);
      expect(web.document.activeElement?.id, 'period-trigger');
      expect(c.text(0), '04/16/2026');
    },
  );
  testClient(
    'external form validates current date drafts, commits on submit and resets stale drafts',
    (tester) async {
      final original = DateTime.utc(2026, 11, 1);
      final c = DatePickerController(
        initial: [original],
        required: true,
        locale: 'ja-JP-u-ca-japanese',
      );
      var submits = 0;
      tester.pumpComponent(
        div([
          form(
            id: 'release-form',
            events: {
              'submit': (e) {
                e.preventDefault();
                submits++;
              },
            },
            [],
          ),
          SdkDatePicker(
            id: 'release',
            label: 'Date',
            name: 'date',
            form: 'release-form',
            controller: c,
          ),
        ]),
      );
      await pumpEventQueue();
      final formEl =
          web.document.getElementById('release-form') as web.HTMLFormElement;
      final editor = web.document.getElementById(
        'release-field-0',
      ) as web.HTMLInputElement;
      void edit(String value) {
        editor.value = value;
        editor.dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
      }

      edit('2026-11-31');
      expect(formEl.checkValidity(), false);
      formEl.requestSubmit();
      expect(submits, 0);
      formEl.reset();
      await pumpEventQueue();
      expect(c.text(0), 'R8/11/01');
      expect(editor.value, 'R8/11/01');
      edit('令和8年12月7日');
      expect(formEl.checkValidity(), true);
      formEl.requestSubmit();
      expect(submits, 1);
      expect(c.value.single, DateTime.utc(2026, 12, 7));
      expect(c.text(0), 'R8/12/07');
      expect(
        (web.document.getElementById(
          'release-value-0',
        ) as web.HTMLInputElement).value,
        '2026-12-07',
      );
    },
  );
}
