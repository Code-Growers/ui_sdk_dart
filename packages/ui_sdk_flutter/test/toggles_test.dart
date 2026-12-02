import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('checkbox agent writes use the web checked states', (
    tester,
  ) async {
    final controller = CheckboxController();
    final registry = ObservationRegistry();
    final history = SdkHistory(registry);
    addTearDown(history.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkObservationScope(
          registry: registry,
          child: SdkCheckbox(
            controller: controller,
            child: const Text('Accept'),
          ),
        ),
      ),
    );
    Future<AgentStatus> setChecked(Object? value) async => (await registry.act([
      AgentStep('Accept', 'setChecked', [value]),
    ])).status;
    expect(await setChecked('indeterminate'), AgentStatus.completed);
    expect(controller.value, CheckState.mixed);
    expect(registry.snapshot().single.state, {'checked': 'indeterminate'});
    expect(await setChecked('false'), AgentStatus.refused);
    expect(controller.value, CheckState.mixed);
    expect(await setChecked(true), AgentStatus.completed);
    expect(registry.snapshot().single.state, {'checked': true});
    expect(history.seek(0), isTrue);
    expect(controller.value, CheckState.unchecked);
    expect(await setChecked(CheckState.mixed), AgentStatus.completed);
    expect(await setChecked(false), AgentStatus.completed);
    expect(controller.value, CheckState.unchecked);
  });

  testWidgets('mixed checkbox resolves to checked on tap', (tester) async {
    CheckState? result;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkCheckbox(
          value: CheckState.mixed,
          onChanged: (value) => result = value,
          child: const Text('Accept'),
        ),
      ),
    );
    await tester.tap(find.text('Accept'));
    expect(result, CheckState.checked);
  });
}
