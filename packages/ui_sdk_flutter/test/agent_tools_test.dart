import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'registerFlutterAgentTools and AgentToolDispatcher operate mounted widgets',
    (tester) async {
      final registry = ObservationRegistry();
      final unregister = registerFlutterAgentTools(registry);
      addTearDown(unregister);

      var clicks = 0;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkObservationScope(
            registry: registry,
            child: SdkButton(
              observationLabel: 'Save profile',
              action: () => clicks++,
              builder: (action) => const Text('Save profile'),
            ),
          ),
        ),
      );

      final dispatcher = AgentToolDispatcher(registry);
      final snap = await dispatcher.call('snapshot') as List<Object?>;
      expect(snap, hasLength(1));
      expect((snap.single! as Map)['label'], 'Save profile');

      final res = await dispatcher.call('act', {
        'steps': [
          {'ref': 'Save profile', 'action': 'press'},
        ],
      }) as Map<String, Object?>;
      expect(res['ok'], isTrue);
      expect(clicks, 1);
    },
  );
}
