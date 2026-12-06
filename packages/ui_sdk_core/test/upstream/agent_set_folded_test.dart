import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

// Ported from upstream packages/core/test/agent.test.ts.
void main() {
  test(
    'a set to the value a field already holds, or one it formats, takes',
    () async {
      final registry = ObservationRegistry();
      final instance = inputPrimitive.create(
        SdkInputOptions.declarative(
          defaultValue: 'ATLAS',
          onValueChange: (change) => change.cancel(),
        ),
        observer: registry,
        label: 'Code',
      );
      addTearDown(instance.dispose);
      final outcome = await registry.act([
        AgentStep('Code', 'setValue', ['atlas ']),
      ]);
      expect(
        outcome.ok,
        isTrue,
        reason: "${outcome.status} ${outcome.message}",
      );
      expect(instance.api.value, 'ATLAS');
    },
  );
}
