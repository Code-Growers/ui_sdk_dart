@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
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
