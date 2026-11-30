@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'virtual trace focuses an offscreen custom cell and retains it after data reorder',
    (tester) async {
      final spans = List.generate(
        90,
        (i) => WaterfallSpan('s$i', 'Span $i', i.toDouble(), 4),
      );
      final c = WaterfallController(spans);
      tester.pumpComponent(
        SdkWaterfall(
          id: 'trace',
          label: 'Trace',
          controller: c,
          viewportExtent: 100,
          columns: [
            WaterfallColumn(
              'duration',
              'Duration',
              (s) => s.duration.toString(),
            ),
          ],
          marks: {25: 'Marker'},
        ),
      );
      await pumpEventQueue();
      expect(
        web.document.querySelectorAll('[data-slot=waterfall-row]').length,
        lessThan(20),
      );
      c.focus('s70', 3);
      await pumpEventQueue();
      expect(web.document.activeElement?.id, 'trace-s70-3');
      expect(
        web.document.activeElement?.getAttribute('data-column-id'),
        'duration',
      );
      expect(
        web.document.querySelector('[data-slot=waterfall-mark]')?.textContent,
        'Marker',
      );
      c.replaceItems(spans.reversed);
      await pumpEventQueue();
      expect(c.active, 's70');
      expect(web.document.getElementById('trace-s70-3'), isNotNull);
    },
  );
}
