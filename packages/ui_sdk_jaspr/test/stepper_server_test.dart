@TestOn('vm')
library;

import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testServer(
    'server renders a single current step and panel without listeners',
    (tester) async {
      final c = StepperController(
        items: const [StepperItem('a', 'Address'), StepperItem('b', 'Billing')],
      );
      tester.pumpComponent(
        SdkStepper(
          id: 'order',
          controller: c,
          label: 'Checkout',
          panelBuilder: (item) => Component.text(item.title),
        ),
      );
      final doc = (await tester.request('/')).document!;
      expect(
        doc
            .querySelectorAll('[aria-current=step]')
            .single
            .attributes['tabindex'],
        '0',
      );
      expect(
        doc.querySelectorAll('[data-slot=stepper-panel]').single.text,
        'Address',
      );
      expect(
        doc
            .querySelector('[data-slot=stepper-previous]')!
            .attributes['aria-disabled'],
        'true',
      );
      expect(c.hasListeners, false);
    },
  );
}
