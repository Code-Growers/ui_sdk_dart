@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('two-letter weekdays keep full accessible names in week order', (
    tester,
  ) async {
    final calendar = CalendarController(
      locale: 'en-GB',
      weekdayFormat: CalendarWeekdayFormat.twoLetter,
    );
    tester.pumpComponent(SdkCalendar(id: 'compact', controller: calendar));
    await pumpEventQueue();
    final headings = web.document.querySelectorAll('#compact thead th');
    final first = headings.item(0) as web.Element;
    expect(first.textContent, 'Mo');
    expect(first.getAttribute('aria-label'), 'Monday');
    expect(headings.item(6)!.textContent, 'Su');
  });

  testClient(
    'a range previews to the focused day once the pointer leaves the days',
    (tester) async {
      final c = CalendarController(
        mode: CalendarMode.range,
        today: DateTime.utc(2026, 10, 16),
      );
      tester.pumpComponent(SdkCalendar(id: 'leave', controller: c));
      await pumpEventQueue();
      web.HTMLElement day(String iso) =>
          web.document.getElementById('leave-$iso') as web.HTMLElement;
      day('2026-10-16').click();
      day('2026-10-19').dispatchEvent(web.PointerEvent('pointerenter'));
      await pumpEventQueue();
      expect(day('2026-10-19').hasAttribute('data-preview'), isTrue);
      web.document
          .querySelector('#leave [role=grid]')!
          .dispatchEvent(web.PointerEvent('pointerleave'));
      await pumpEventQueue();
      final previewed = web.document.querySelectorAll('#leave [data-preview]');
      expect(previewed.length, 1);
      expect(day('2026-10-16').hasAttribute('data-preview'), isTrue);
    },
  );

  testClient(
    'range heading crosses a Japanese era and each month keeps its own grid name',
    (tester) async {
      final c = CalendarController(
        locale: 'ja-JP-u-ca-japanese',
        months: 2,
        today: DateTime.utc(2019, 4, 1),
      );
      tester.pumpComponent(SdkCalendar(id: 'range', controller: c));
      await pumpEventQueue();
      expect(
        web.document.getElementById('range-heading')!.textContent,
        '平成31年4月～令和元年5月',
      );
      final grids = web.document.querySelectorAll('#range [role=grid]');
      expect(
        (grids.item(0) as web.Element).getAttribute('aria-label'),
        '平成31年4月',
      );
      expect(
        (grids.item(1) as web.Element).getAttribute('aria-label'),
        '令和元年5月',
      );
      c.page(1);
      await pumpEventQueue();
      expect(
        web.document.getElementById('range-heading')!.textContent,
        '令和元年5月～6月',
      );
    },
  );
  testClient(
    'a narrow month heading leaves a full accessible name on the grid',
    (tester) async {
      final c = CalendarController(
        locale: 'en',
        monthFormat: CalendarNameFormat.narrow,
        today: DateTime.utc(2026, 10, 1),
      );
      tester.pumpComponent(SdkCalendar(id: 'narrow', controller: c));
      await pumpEventQueue();
      expect(
        web.document.getElementById('narrow-heading')!.textContent,
        'O 2026',
      );
      final grid = web.document.querySelector('#narrow [role=grid]')!;
      expect(grid.getAttribute('aria-label'), 'October 2026');
      expect(grid.hasAttribute('aria-labelledby'), false);
    },
  );
  testClient('the era year selector submits the corresponding civil year', (
    tester,
  ) async {
    final c = CalendarController(
      locale: 'ja-JP-u-ca-japanese',
      today: DateTime.utc(2019, 5, 1),
    );
    tester.pumpComponent(
      SdkCalendar(id: 'era', controller: c, yearSelectLabel: 'Year'),
    );
    await pumpEventQueue();
    final selector =
        web.document.querySelector('#era select') as web.HTMLSelectElement;
    expect(selector.selectedOptions.item(0)!.textContent, '平成31年');
    expect(selector.querySelector('option[value="2020"]')!.textContent, '令和2年');
    selector.value = '2020';
    selector.dispatchEvent(web.Event('change', web.EventInit(bubbles: true)));
    await pumpEventQueue();
    expect(c.month, DateTime.utc(2020, 5));
    expect(selector.value, '2020');
  });
  testClient(
    'script focus respects a veto and rapid keys keep the logical day across a month',
    (tester) async {
      final reasons = <CalendarNavigationReason>[];
      final c = CalendarController(
        today: DateTime.utc(2026, 10, 16),
        onFocusedChange: (event) {
          reasons.add(event.reason);
          if (event.value.day == 30) event.cancel();
        },
      );
      tester.pumpComponent(SdkCalendar(id: 'rapid', controller: c));
      await pumpEventQueue();
      web.HTMLElement cell(String date) =>
          web.document.getElementById('rapid-$date') as web.HTMLElement;
      web.HTMLElement focusCell(String date) {
        final node = cell(date)..focus();
        // Firefox's background test frame changes activeElement silently.
        if (!web.document.hasFocus()) {
          node.dispatchEvent(web.FocusEvent('focus'));
        }
        return node;
      }

      focusCell('2026-10-16');
      focusCell('2026-10-30');
      await pumpEventQueue();
      expect(web.document.activeElement?.id, 'rapid-2026-10-16');
      final last = focusCell('2026-10-31');
      expect(c.focused, DateTime.utc(2026, 10, 31));
      for (final key in ['ArrowRight', 'ArrowRight', 'Enter']) {
        last.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
          ),
        );
      }
      await pumpEventQueue();
      expect(reasons, [
        CalendarNavigationReason.focusIn,
        CalendarNavigationReason.focusIn,
        CalendarNavigationReason.listNavigation,
        CalendarNavigationReason.listNavigation,
      ]);
      expect(c.value, [DateTime.utc(2026, 11, 2)]);
      expect(web.document.activeElement?.id, 'rapid-2026-11-02');
    },
  );
  testClient('pressing dates beyond the bounds preserves keyboard focus', (
    tester,
  ) async {
    final today = DateTime.utc(2026, 10, 16);
    final c = CalendarController(
      today: today,
      min: DateTime.utc(2026, 10, 10),
      max: DateTime.utc(2026, 10, 20),
    );
    tester.pumpComponent(SdkCalendar(id: 'bounded', controller: c));
    await pumpEventQueue();
    final active =
        web.document.getElementById('bounded-2026-10-16') as web.HTMLElement;
    active.focus();
    for (final n in ['09', '21']) {
      final blocked =
          web.document.getElementById('bounded-2026-10-$n') as web.HTMLElement;
      expect(
        blocked.dispatchEvent(
          web.MouseEvent(
            'mousedown',
            web.MouseEventInit(cancelable: true, bubbles: true),
          ),
        ),
        false,
      );
      blocked.click();
      await pumpEventQueue();
      expect(c.focused, today);
      expect(c.value, isEmpty);
      expect(web.document.activeElement, active);
    }
    active.dispatchEvent(
      web.KeyboardEvent('keydown', web.KeyboardEventInit(key: 'ArrowRight')),
    );
    await pumpEventQueue();
    expect(web.document.activeElement?.id, 'bounded-2026-10-17');
  });
  testClient(
    'standalone calendar inherits week start and language from its ancestor',
    (tester) async {
      final c = CalendarController(today: DateTime.utc(2026, 10, 16));
      tester.pumpComponent(
        div(
          attributes: {'lang': 'de_DE.UTF-8'},
          [SdkCalendar(id: 'local', controller: c)],
        ),
      );
      await pumpEventQueue();
      expect(c.weekStartsOn, 1);
      expect(
        web.document.querySelector('#local th')!.getAttribute('aria-label'),
        'Montag',
      );
      expect(
        web.document.querySelector('#local th')!.textContent,
        isNot('Montag'),
      );
      expect(
        web.document
            .querySelector('#local [role=grid]')!
            .getAttribute('aria-label'),
        'Oktober 2026',
      );
      expect(
        web.document
            .getElementById('local-2026-10-16')!
            .getAttribute('aria-label'),
        'Freitag, 16. Oktober 2026',
      );
    },
  );
  testClient('multiple calendar grids share one keyboard focus target', (
    tester,
  ) async {
    final c = CalendarController(
      today: DateTime.utc(2024, 1, 31),
      months: 2,
      locale: 'cs-CZ',
    );
    tester.pumpComponent(SdkCalendar(id: 'cal', controller: c));
    await pumpEventQueue();
    expect(web.document.querySelectorAll('#cal [role=grid]').length, 2);
    expect(web.document.querySelectorAll('#cal-2024-02-01').length, 1);
    final day =
        web.document.getElementById('cal-2024-01-31') as web.HTMLElement;
    expect(day.textContent, '31.');
    expect(day.getAttribute('aria-label'), 'středa 31. ledna 2024');
    day.focus();
    day.dispatchEvent(
      web.KeyboardEvent('keydown', web.KeyboardEventInit(key: 'ArrowRight')),
    );
    await pumpEventQueue();
    expect(web.document.activeElement?.id, 'cal-2024-02-01');
    expect(web.document.querySelectorAll('#cal [tabindex="0"]').length, 1);
    expect(c.month, DateTime.utc(2024, 1));
  });
}
