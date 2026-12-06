@TestOn('browser')
library;

// Port of upstream agent-marks.test.ts's development warning about a
// misspelled agent mark, once marked N/A.
import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/observation_names.dart' as names;
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testClient(
    "development warns about a misspelled mark, and not about an app's own data-agent attribute",
    (tester) async {
      final warnings = <String>[];
      names.agentMarkWarning = warnings.add;
      addTearDown(() => names.agentMarkWarning = print);
      final registry = ObservationRegistry();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            div(
              attributes: {'data-agent-confim': r'Charges $20'},
              [
                SdkCheckbox(
                  controller: CheckboxController(),
                  child: .text('Buy'),
                ),
              ],
            ),
            div(
              attributes: {'data-agent-id': '42'},
              [
                SdkCheckbox(
                  controller: CheckboxController(),
                  child: .text('Assign'),
                ),
              ],
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      registry.snapshot();
      registry.snapshot();
      expect(warnings, hasLength(1));
      expect(
        warnings.single,
        contains("data-agent-confim isn't an agent mark"),
      );
      expect(warnings.single, contains('data-agent-confirm'));
    },
  );
}
