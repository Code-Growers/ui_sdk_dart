@TestOn('browser')
library;

import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('stepper labels, focus, disabled steps and retained panels', (
    tester,
  ) async {
    final c = StepperController(
      items: const [
        StepperItem('a', 'Address', description: 'Where it ships'),
        StepperItem('b', 'Billing'),
        StepperItem('c', 'Confirm'),
      ],
    );
    tester.pumpComponent(
      SdkStepper(
        controller: c,
        id: 'order',
        label: 'Order',
        keepMounted: true,
        panelBuilder: (i) => Component.text(i.title),
      ),
    );
    await pumpEventQueue();
    web.HTMLElement part(String id) =>
        web.document.getElementById('order-$id') as web.HTMLElement;
    final a = part('trigger-a');
    expect(a.getAttribute('aria-describedby'), 'order-description-a');
    expect(a.getAttribute('aria-current'), 'step');
    c.focus();
    expect(web.document.activeElement, a);
    a.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'End', bubbles: true),
      ),
    );
    await pumpEventQueue();
    expect(web.document.activeElement, part('trigger-c'));
    expect(part('trigger-c').tabIndex, 0);
    part('trigger-c').click();
    expect(c.current, 'a');
    part('trigger-b').click();
    await pumpEventQueue();
    expect(c.current, 'b');
    expect(part('panel-a').hasAttribute('hidden'), true);
    expect(part('trigger-a').hasAttribute('data-complete'), true);
  });
}
