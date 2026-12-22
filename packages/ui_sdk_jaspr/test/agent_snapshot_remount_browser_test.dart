@TestOn('browser')
library;

// Port of upstream agent-snapshot-remount.test.tsx: a snapshot reads the page
// afresh, so a page unmounted and mounted again in the same task shows.
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

import 'remount.dart';

void main() {
  for (final count in [1, 2]) {
    testClient(
      'snapshot reads a page remounted in the same task, $count items',
      (tester) async {
        final registry = ObservationRegistry();
        final values = ['a', 'b'].sublist(0, count);
        Component page() => SdkObservationScope(
          registry: registry,
          child: SdkAccordion(
            id: 'sections',
            observationLabel: 'Sections',
            controller: AccordionController(values),
            triggerBuilder: (value, _) => .text('Section $value'),
            panelBuilder: (value) => .text('Body $value'),
          ),
        );
        tester.pumpComponent(page());
        await pumpEventQueue();
        expect(registry.snapshot(), isNotEmpty);
        tester.remount(div([]));
        tester.remount(page());
        await pumpEventQueue();
        expect([
          for (final component in registry.snapshot()) component.label,
        ], contains('Sections'));
      },
    );
  }
}
