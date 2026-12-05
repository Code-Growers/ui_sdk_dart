import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'toggle icon semantics and mirroring follow direction and props',
    (tester) async {
      for (final direction in TextDirection.values) {
        for (final mirror in [false, true]) {
          await tester.pumpWidget(
            Directionality(
              textDirection: direction,
              child: SdkToggle(
                child: Row(
                  children: [
                    SdkToggleIcon(
                      mirror: mirror,
                      child: const Text('Decorative'),
                    ),
                    const Text('Back'),
                  ],
                ),
              ),
            ),
          );
          expect(find.bySemanticsLabel(RegExp('Decorative')), findsNothing);
          expect(find.bySemanticsLabel('Back'), findsOneWidget);
          final flip = find.descendant(
            of: find.byType(SdkToggleIcon),
            matching: find.byType(Transform),
          );
          if (mirror && direction == TextDirection.rtl) {
            expect(tester.widget<Transform>(flip).transform.storage[0], -1);
          } else {
            expect(flip, findsNothing);
          }
        }
      }
    },
  );

  testWidgets('a Flutter Toggle supplies touch input to the change callback', (
    tester,
  ) async {
    late ToggleChange heard;
    final c = ToggleController();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkToggle(
          controller: c,
          onChange: (change) => heard = change,
          child: const Text('Mute'),
        ),
      ),
    );
    await tester.tap(find.text('Mute'));
    expect(heard.event, isA<TapUpDetails>());
    expect(heard.source, ChangeSource.touch);
    expect(heard.reason, PressReason.press);
    expect(c.isPressed, true);
  });

  testWidgets(
    'private checkbox groups redact child labels, actions and history',
    (tester) async {
      final group = CheckboxGroupController(const [
        CheckboxChoice('a', 'Alpha'),
        CheckboxChoice('b', 'Beta'),
      ], secret: true);
      final registry = ObservationRegistry();
      final history = SdkHistory(registry);
      addTearDown(history.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkObservationScope(
            registry: registry,
            child: SdkCheckboxGroup(
              controller: group,
              label: 'Choices',
              parentLabel: 'All',
            ),
          ),
        ),
      );
      expect(
        (await registry.act([
          AgentStep('Choices', 'setValue', ['a']),
        ])).status,
        AgentStatus.completed,
      );
      await tester.pump();
      expect(group.value, ['a']);
      final children = registry.snapshot(component: 'checkbox');
      expect(children, hasLength(3));
      for (final entry in children) {
        expect(entry.state, {'value': '[redacted]'});
        expect(entry.actions, isEmpty);
        expect(entry.label, isNull);
      }
      expect(history.entries, isNotEmpty);
      expect(history.entries.every((entry) => entry.redacted), isTrue);
    },
  );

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
    expect(await setChecked('false'), AgentStatus.invalidArgument);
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
