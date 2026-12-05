@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/controller_view.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream meter.test.ts and gauge.test.ts label cases. Upstream
// counts the label parts bound under one id; Jaspr labels are declarative, so
// the gauge is named by whichever of its labels are rendered.
void main() {
  for (final kind in ['meter', 'progress']) {
    final name = kind == 'meter'
        ? 'the meter stays named while any of its labels is on the page'
        : 'the bar stays named while any of its labels is on the page';
    testClient(name, (tester) async {
      final shown = InputController(initial: 'both');
      tester.pumpComponent(
        ControllerView(
          controller: shown,
          builder: () {
            final labels = [
              if (shown.value == 'both') const GaugeLabel('m-first', 'Load'),
              if (shown.value != 'none') const GaugeLabel('m-second', 'Load'),
            ];
            return kind == 'meter'
                ? SdkMeter(id: 'm', label: 'Load', value: 40, labels: labels)
                : SdkProgress(
                    id: 'm',
                    label: 'Load',
                    value: 40,
                    labels: labels,
                  );
          },
        ),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('m')!;
      expect(root.getAttribute('aria-labelledby'), 'm-first m-second');
      shown.setValue('second');
      await pumpEventQueue();
      expect(web.document.getElementById('m-first'), isNull);
      expect(root.getAttribute('aria-labelledby'), 'm-second');
      shown.setValue('none');
      await pumpEventQueue();
      expect(root.hasAttribute('aria-labelledby'), false);
      // Its own label still names it.
      expect(root.getAttribute('aria-label'), 'Load');
    });
  }
}
