@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

DateTime _day(int y, int m, int d) => DateTime.utc(y, m, d);

const _keys = {
  'ArrowLeft': CalendarKey.left,
  'ArrowRight': CalendarKey.right,
  'ArrowUp': CalendarKey.up,
  'ArrowDown': CalendarKey.down,
  'Home': CalendarKey.home,
  'End': CalendarKey.end,
  'PageUp': CalendarKey.pageUp,
  'PageDown': CalendarKey.pageDown,
};

/// A calendar rendered entirely from authored parts.
class _Calendar extends StatelessComponent {
  const _Calendar(this.options);
  final SdkCalendarOptions options;

  @override
  Component build(BuildContext context) => SdkPrimitive(
    definition: calendarPrimitive,
    options: options,
    builder: (instance) {
      final parts = instance.parts;
      Component pager(String slot, CalendarPageState view) => SdkDomPart(
        slot: slot,
        tag: 'button',
        id: slot,
        attributes: {'type': 'button', if (view.disabled) 'disabled': ''},
        events: {'click': (_) => view.press()},
        children: [Component.text(view.label)],
      );
      Component day(DateTime date, int offset) {
        final view = parts.day.resolve(CalendarDayProps(date, offset: offset));
        if (!view.visible) return td(const []);
        // The part binds the focusable button, not its cell.
        return td(
          attributes: {'aria-selected': '${view.selected}'},
          [
            SdkPrimitivePart(
              slot: 'day',
              properties: {'value': isoDay(date), 'offset': offset},
              builder: (_) => button(
                id: 'd-${isoDay(date)}${view.outside ? '-out' : ''}',
                attributes: {
                  'type': 'button',
                  'aria-label': view.label,
                  'tabindex': view.tabStop ? '0' : '-1',
                  if (!view.pickable) 'aria-disabled': 'true',
                  if (view.today) 'aria-current': 'date',
                },
                events: {
                  'focus': (_) => view.didFocus(),
                  'click': (_) => view.press(),
                  'keydown': (event) {
                    final e = event as web.KeyboardEvent;
                    if (e.key == 'Enter' || e.key == ' ') {
                      e.preventDefault();
                      view.press();
                    } else if (_keys[e.key] case final key?) {
                      e.preventDefault();
                      view.navigate(key, shift: e.shiftKey);
                    }
                  },
                },
                [Component.text(view.text)],
              ),
            ),
          ],
        );
      }

      return SdkDomPart(
        slot: 'root',
        tag: 'div',
        id: 'cal',
        children: [
          pager('previous', parts.previous.resolve(null)),
          SdkDomPart(
            slot: 'heading',
            tag: 'span',
            id: 'heading',
            attributes: const {'aria-live': 'polite'},
            children: [Component.text(parts.heading.resolve(null).text)],
          ),
          pager('next', parts.next.resolve(null)),
          for (var i = 0; i < instance.api.controller.months; i++)
            SdkPrimitivePart(
              slot: 'grid',
              properties: {'offset': i},
              builder: (_) {
                final grid = parts.grid.resolve(i);
                return table(
                  attributes: {'role': 'grid', 'aria-label': grid.label},
                  [
                    thead([
                      tr([
                        for (var p = 0; p < 7; p++)
                          th(
                            attributes: {
                              'aria-label': parts.weekday.resolve(p).name,
                            },
                            [Component.text(parts.weekday.resolve(p).label)],
                          ),
                      ]),
                    ]),
                    tbody([
                      for (final week in grid.weeks)
                        tr([for (final date in week) day(date, i)]),
                    ]),
                  ],
                );
              },
            ),
        ],
      );
    },
  );
}

void main() {
  testClient(
    'authored calendar parts select, move focus across months and respect bounds',
    (tester) async {
      final controller = CalendarController(
        today: _day(2026, 3, 10),
        initial: [_day(2026, 3, 30)],
        max: _day(2026, 4, 30),
        weekStartsOn: 1,
        locale: 'en-US',
      );
      tester.pumpComponent(
        _Calendar(SdkCalendarOptions(controller: controller)),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      web.Element? active() => web.document.activeElement;
      void key(String key) => active()!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
        ),
      );
      List<String> stops() {
        final nodes = el('cal').querySelectorAll('[tabindex="0"]');
        return [
          for (var i = 0; i < nodes.length; i++)
            (nodes.item(i) as web.Element).id,
        ];
      }

      expect(el('heading').textContent, 'March 2026');
      expect(stops(), ['d-2026-03-30']);
      expect(el('d-2026-03-10').getAttribute('aria-current'), 'date');
      expect(
        web.document.querySelector('th')!.getAttribute('aria-label'),
        'Monday',
      );

      el('d-2026-03-30').focus();
      key('ArrowDown');
      await pumpEventQueue();
      expect(el('heading').textContent, 'April 2026');
      expect(active(), el('d-2026-04-06'));
      expect(stops(), ['d-2026-04-06']);
      expect(el('next').hasAttribute('disabled'), isTrue);
      key('Enter');
      await pumpEventQueue();
      expect(controller.value, [_day(2026, 4, 6)]);
      expect(
        el('d-2026-04-06').parentElement!.getAttribute('aria-selected'),
        'true',
      );

      key('PageUp');
      await pumpEventQueue();
      expect(active(), el('d-2026-03-06'));
      el('d-2026-03-12').click();
      await pumpEventQueue();
      expect(controller.value, [_day(2026, 3, 12)]);
      expect(active(), el('d-2026-03-12'));

      el('previous').click();
      await pumpEventQueue();
      expect(el('heading').textContent, 'February 2026');
      // Focusing a day in the grid moves the calendar's focus to it.
      el('d-2026-02-03').focus();
      // Firefox skips focus events while its window is inactive.
      el('d-2026-02-03').dispatchEvent(web.FocusEvent('focus'));
      await pumpEventQueue();
      expect(controller.focused, _day(2026, 2, 3));
      expect(stops(), ['d-2026-02-03']);
    },
  );

  testClient('a declarative calendar follows the page language', (
    tester,
  ) async {
    web.document.documentElement!.setAttribute('lang', 'de-DE');
    addTearDown(() => web.document.documentElement!.removeAttribute('lang'));
    tester.pumpComponent(
      _Calendar(
        SdkCalendarOptions.declarative(
          today: _day(2026, 3, 10),
          defaultMonth: _day(2026, 3, 1),
        ),
      ),
    );
    await pumpEventQueue();
    expect(web.document.getElementById('heading')!.textContent, 'März 2026');
  });
}
