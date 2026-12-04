@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored date input steps segments and submits', (
    tester,
  ) async {
    tester.pumpComponent(
      form(id: 'form', [
        SdkPrimitive(
          definition: dateInputPrimitive,
          options: const SdkDateInputOptions.declarative(
            id: 'due',
            name: 'due',
            defaultValue: '2026-03-04',
          ),
          builder: (_) => const SdkDateInputPart(),
        ),
      ]),
    );
    await pumpEventQueue();
    final month =
        web.document.getElementById('due-month') as web.HTMLInputElement;
    expect(month.value, '03');
    month.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'ArrowUp', bubbles: true, cancelable: true),
      ),
    );
    await pumpEventQueue();
    expect(month.value, '04');
    final owner = web.document.getElementById('form') as web.HTMLFormElement;
    expect(web.FormData(owner).get('due') as String?, '2026-04-04');
  });

  testClient('an authored time input renders its segments', (tester) async {
    tester.pumpComponent(
      SdkPrimitive(
        definition: timeInputPrimitive,
        options: const SdkTimeInputOptions.declarative(
          id: 'at',
          hourCycle: HourCycle.h24,
          defaultValue: '09:30',
        ),
        builder: (_) => const SdkDateInputPart(),
      ),
    );
    await pumpEventQueue();
    expect(
      (web.document.getElementById('at-hour') as web.HTMLInputElement).value,
      '09',
    );
    expect(
      (web.document.getElementById('at-minute') as web.HTMLInputElement).value,
      '30',
    );
  });
}
