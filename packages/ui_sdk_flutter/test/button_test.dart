import 'dart:async';
import 'dart:ui' show PointerDeviceKind, SemanticsAction;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('editors and custom primitives follow their record label', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final pat = InputController(initial: 'draft');
    final kim = InputController(initial: 'unchanged');
    Future<void> mount(String first) => tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => SdkObservationScope(
          registry: registry,
          child: Column(
            children: [
              SdkObservationRow(
                label: first,
                child: SdkInput(label: 'Title', controller: pat),
              ),
              SdkObservationRow(
                label: 'Kim',
                child: Column(
                  children: [
                    SdkInput(label: 'Title', controller: kim),
                    SdkPrimitive(
                      definition: togglePrimitive,
                      options: const ToggleOptions(),
                      observationLabel: 'Pin',
                      builder: (_) => const SizedBox(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await mount('Pat');
    final ref = registry.query(within: 'Title Pat').single.ref;
    expect(registry.query(within: 'Pin Kim').single.row, 'Kim');
    final result = await registry.act([
      AgentStep('Title Pat', 'setValue', ['edited']),
    ]);
    expect(result.status, AgentStatus.completed);
    expect(pat.value, 'edited');
    expect(kim.value, 'unchanged');
    await mount('Jay');
    expect(registry.query(within: 'Title Pat'), isEmpty);
    expect(registry.query(within: 'Title Jay').single.ref, ref);
  });

  testWidgets(
    'row-qualified buttons follow changes to the surrounding record',
    (tester) async {
      final registry = ObservationRegistry();
      final pressed = <int>[];
      Future<void> mount(String first) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkObservationScope(
            registry: registry,
            child: Column(
              children: [
                for (final (index, label) in [first, 'Straßenbahn'].indexed)
                  SdkObservationRow(
                    label: label,
                    child: SdkButton(
                      observationLabel: 'Édit',
                      builder: (_) => const Text('Édit'),
                      action: () => pressed.add(index),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      Future<AgentStatus> press(String target) async =>
          (await registry.act([AgentStep(target, 'press')])).status;
      await mount('Straße');
      final ref = registry.query(within: 'Edit Strasse').single.ref;
      expect(await press('Edit'), AgentStatus.ambiguous);
      expect(await press('Edit Strass'), AgentStatus.unavailable);
      expect(await press('Edit Strasse'), AgentStatus.completed);
      expect(await press('Edit Straßenbahn'), AgentStatus.completed);
      await mount('Gasse');
      expect(await press('Edit Strasse'), AgentStatus.unavailable);
      expect(registry.query(within: 'Edit Gasse').single.ref, ref);
      expect(pressed, [0, 1]);
    },
  );

  testWidgets(
    'a scoped agent awaits button actions and cannot press a pending button',
    (tester) async {
      final registry = ObservationRegistry();
      final gate = Completer<void>();
      final sources = <ChangeSource>[];
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, __) => SdkObservationScope(
            registry: registry,
            child: SdkButton(
              observationLabel: 'Publish release',
              confirm: 'Publish?',
              builder: (_) => const Text('Publish'),
              action: () {
                sources.add(currentChangeSource);
                return gate.future;
              },
            ),
          ),
        ),
      );
      final step = AgentStep('Publish release', 'press');
      expect(
        (await registry.act([step])).status,
        AgentStatus.confirmationRequired,
      );
      final pending = registry.act([step], allow: (_, __) => true);
      await tester.pump();
      expect(sources, [ChangeSource.agent]);
      // Calls run one at a time, so a second press waits for the first.
      final next = registry.act([step]);
      gate.complete();
      expect((await pending).status, AgentStatus.completed);
      await tester.pump();
      expect((await next).status, AgentStatus.confirmationRequired);
      expect(sources, [ChangeSource.agent]);
    },
  );

  testWidgets(
    'submit validates and saves, and reset restores the enclosing form',
    (tester) async {
      int saved = 0;
      final field = GlobalKey<FormFieldState<String>>();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, __) => Form(
            child: Column(
              children: [
                FormField<String>(
                  key: field,
                  initialValue: '',
                  validator: (value) => value!.isEmpty ? 'Required' : null,
                  onSaved: (_) => saved++,
                  builder: (_) => const SizedBox(),
                ),
                SdkButton(
                  type: SdkButtonType.submit,
                  builder: (_) => const Text('Submit'),
                ),
                SdkButton(
                  type: SdkButtonType.reset,
                  builder: (_) => const Text('Reset'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('Submit'));
      expect(saved, 0);
      expect(field.currentState!.hasError, true);
      field.currentState!.didChange('edited');
      await tester.tap(find.text('Submit'));
      expect(saved, 1);
      await tester.tap(find.text('Reset'));
      expect(field.currentState!.value, '');
    },
  );

  testWidgets(
    'button distinguishes pointer, keyboard and assistive activation',
    (tester) async {
      final presses = <ChangeSource>[];
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkButton(
                action: () => presses.add(currentChangeSource),
                builder: (_) => const Text('Run'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final target = find.text('Run');
      await tester.tap(target);
      await tester.tap(target, kind: PointerDeviceKind.mouse);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      final node = tester.getSemantics(target);
      node.owner!.performAction(node.id, SemanticsAction.tap);
      expect(presses, [
        ChangeSource.touch,
        ChangeSource.mouse,
        ChangeSource.keyboard,
        ChangeSource.virtual,
      ]);
    },
  );
}
