@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream accordion.test.ts renderer cases.
void main() {
  testClient('values with spaces still make valid id references', (
    tester,
  ) async {
    tester.pumpComponent(
      SdkAccordion(
        id: 'x',
        controller: AccordionController(['two words'], initial: ['two words']),
        triggerBuilder: (v, _) => .text(v),
        panelBuilder: (v) => .text('Body of $v'),
      ),
    );
    await pumpEventQueue();
    final trigger = web.document.querySelector(
      '[data-slot="accordion-trigger"]',
    )!;
    final panel = web.document.querySelector('[data-slot="accordion-panel"]')!;
    expect(trigger.id, isNot(contains(' ')));
    expect(panel.id, isNot(contains(' ')));
    expect(panel.getAttribute('aria-labelledby'), trigger.id);
    expect(trigger.getAttribute('aria-controls'), panel.id);
    // The references resolve to the elements themselves.
    expect(web.document.getElementById(trigger.id), trigger);
    expect(
      web.document.getElementById(panel.getAttribute('aria-labelledby')!),
      trigger,
    );
    expect(
      web.document.getElementById(trigger.getAttribute('aria-controls')!),
      panel,
    );
  });
}
