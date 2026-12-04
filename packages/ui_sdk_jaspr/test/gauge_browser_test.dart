@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'unit meters display the raw reading and inherit their section language',
    (tester) async {
      tester.pumpComponent(
        div(
          id: 'section',
          attributes: {'lang': 'de_DE.UTF-8'},
          [
            const SdkMeter(
              id: 'speed',
              label: 'Speed',
              value: 120.5,
              max: 100,
              formatOptions: NumberInputFormat(
                style: NumberInputStyle.unit,
                unit: 'kilometer-per-hour',
              ),
              showValue: true,
            ),
            const SdkProgress(
              id: 'files',
              label: 'Files',
              value: 30,
              min: 20,
              max: 60,
              locale: 'en',
              showValue: true,
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final meter = web.document.getElementById('speed')!;
      expect(meter.getAttribute('aria-valuenow'), '100');
      expect(meter.getAttribute('aria-valuetext'), '120,5 km/h');
      expect(
        meter.querySelector('[data-slot=meter-value]')!.textContent,
        '120,5 km/h',
      );
      web.document.getElementById('section')!.setAttribute('lang', 'en-US');
      await pumpEventQueue();
      expect(meter.getAttribute('aria-valuetext'), '120.5 km/h');
      expect(
        web.document.getElementById('files')!.getAttribute('aria-valuetext'),
        '25%',
      );
    },
  );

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
