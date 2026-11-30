import 'dart:async';
import 'dart:ui' show PointerDeviceKind, SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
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
      expect((await registry.act([step])).status, AgentStatus.unavailable);
      gate.complete();
      expect((await pending).status, AgentStatus.completed);
      await tester.pump();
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
