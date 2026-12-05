@TestOn('vm')
library;

import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testServer(
    'server markup has one tab stop and no today, which waits for the client',
    (tester) async {
      final month = DateTime.now().toUtc();
      final c = CalendarController(
        initialMonth: DateTime.utc(month.year, month.month),
      );
      tester.pumpComponent(SdkCalendar(id: 's', controller: c));
      final document = (await tester.request('/')).document!;
      final stops = document
          .querySelectorAll('[tabindex="0"]')
          .map((e) => e.id)
          .toList();
      final first = DateTime.utc(month.year, month.month);
      expect(stops, ['s-${isoDay(first)}']);
      expect(document.querySelectorAll('[aria-current]'), isEmpty);
    },
  );

  testServer('a today the app gives is server markup too', (tester) async {
    final today = DateTime.utc(2026, 10, 16);
    tester.pumpComponent(
      SdkCalendar(
        id: 's',
        controller: CalendarController(today: today),
      ),
    );
    final document = (await tester.request('/')).document!;
    expect(
      document.querySelectorAll('[tabindex="0"]').map((e) => e.id).toList(),
      ['s-2026-10-16'],
    );
    expect(
      document.getElementById('s-2026-10-16')!.attributes['aria-current'],
      'date',
    );
  });
}
