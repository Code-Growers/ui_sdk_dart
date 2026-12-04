@TestOn('vm')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testServer('a typed calendar renders its focused day as the only tab stop', (
    tester,
  ) async {
    final controller = CalendarController(
      today: DateTime.utc(2026, 3, 10),
      initial: [DateTime.utc(2026, 3, 12)],
      locale: 'en-US',
    );
    tester.pumpComponent(
      SdkPrimitive(
        definition: calendarPrimitive,
        options: SdkCalendarOptions(controller: controller),
        builder: (instance) {
          final parts = instance.parts;
          final grid = parts.grid.resolve(0);
          return SdkDomPart(
            slot: 'root',
            tag: 'div',
            children: [
              span(id: 'heading', [.text(parts.heading.resolve(null).text)]),
              for (final week in grid.weeks)
                for (final date in week)
                  SdkPrimitivePart(
                    slot: 'day',
                    properties: {'value': isoDay(date)},
                    builder: (_) {
                      final view = parts.day.resolve(CalendarDayProps(date));
                      return button(
                        attributes: {
                          'data-day': isoDay(date),
                          'tabindex': view.tabStop ? '0' : '-1',
                        },
                        [.text(view.text)],
                      );
                    },
                  ),
            ],
          );
        },
      ),
    );
    for (var i = 0; i < 2; i++) {
      final result = await tester.request('/');
      final document = result.document!;
      expect(document.getElementById('heading')!.text, 'March 2026');
      final stops = document
          .querySelectorAll('[tabindex="0"]')
          .map((e) => e.attributes['data-day']);
      expect(stops, ['2026-03-12']);
      await pumpEventQueue();
      expect(controller.hasListeners, isFalse);
    }
  });
}
