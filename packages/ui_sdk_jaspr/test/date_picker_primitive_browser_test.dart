@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored date picker opens, picks and submits', (
    tester,
  ) async {
    late DatePickerApi api;
    tester.pumpComponent(
      form(id: 'form', [
        SdkPrimitive(
          definition: datePickerPrimitive,
          options: SdkDatePickerOptions.declarative(
            id: 'due',
            name: 'due',
            defaultValue: [DateTime(2026, 3, 4)],
          ),
          builder: (instance) {
            api = instance.api;
            return const SdkDatePickerPart();
          },
        ),
      ]),
    );
    await pumpEventQueue();
    final owner = web.document.getElementById('form') as web.HTMLFormElement;
    expect(web.FormData(owner).get('due') as String?, '2026-03-04');
    (web.document.getElementById('due-trigger') as web.HTMLElement).click();
    await pumpEventQueue();
    expect(api.controller.isOpen, isTrue);
    final nine = web.document.getElementById('due-calendar-2026-03-09');
    expect(nine, isNotNull);
    (nine! as web.HTMLElement).click();
    await pumpEventQueue();
    expect(api.controller.value.map(isoDay), ['2026-03-09']);
    expect(web.FormData(owner).get('due') as String?, '2026-03-09');
  });
}
