@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'external owner validates and resets the segmented 12-hour clock',
    (tester) async {
      final c = DateInputController(
        timeOnly: true,
        initial: '00:15',
        hourCycle: HourCycle.h12,
        required: true,
        max: '12:30',
      );
      tester.pumpComponent(
        div([
          form(id: 'owner', []),
          SdkDateInput(
            id: 'time',
            label: 'Start',
            controller: c,
            name: 'start',
            form: 'owner',
          ),
        ]),
      );
      await pumpEventQueue();
      final f = web.document.getElementById('owner') as web.HTMLFormElement;
      final period =
          web.document.getElementById('time-dayPeriod') as web.HTMLInputElement;
      expect(period.value, 'AM');
      period.value = 'p';
      period.dispatchEvent(web.Event('input'));
      await pumpEventQueue();
      expect(c.value, '12:15');
      expect((web.FormData(f).get('start') as JSString).toDart, '12:15');
      c.setValue('13:45');
      expect(f.checkValidity(), false);
      f.reset();
      await pumpEventQueue();
      expect(f.checkValidity(), true);
      expect(c.value, '00:15');
      expect(period.value, 'AM');
    },
  );
}
