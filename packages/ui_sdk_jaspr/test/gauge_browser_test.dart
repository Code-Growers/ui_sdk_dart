@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'changes in page language reformat value text and multiple labels name the meter',
    (tester) async {
      final doc = web.document.documentElement!, old = doc.getAttribute('lang');
      try {
        doc.setAttribute('lang', 'en-US');
        tester.pumpComponent(
          const SdkMeter(
            id: 'load',
            label: 'Load',
            value: 25,
            labels: [
              GaugeLabel('system', 'System'),
              GaugeLabel('load-name', 'Load'),
            ],
            showValue: true,
          ),
        );
        await pumpEventQueue();
        final meter = web.document.getElementById('load')!;
        expect(meter.getAttribute('aria-labelledby'), 'system load-name');
        expect(web.document.getElementById('load-name')!.textContent, 'Load');
        expect(meter.getAttribute('aria-valuetext'), '25%');
        doc.setAttribute('lang', 'tr');
        await pumpEventQueue();
        expect(meter.getAttribute('aria-valuetext'), '%25');
        expect(
          meter.querySelector('[data-slot="meter-value"]')!.textContent,
          '%25',
        );
      } finally {
        if (old == null) {
          doc.removeAttribute('lang');
        } else {
          doc.setAttribute('lang', old);
        }
      }
    },
  );
}
