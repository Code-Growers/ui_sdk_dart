import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored trigger menu suggests and chooses', (tester) async {
    final editor = TokenInputController();
    final chosen = <String>[];
    late TriggerMenuApi api;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Align(
            alignment: Alignment.topLeft,
            child: SdkPrimitive(
              definition: triggerMenuPrimitive,
              options: SdkTriggerMenuOptions.declarative(
                id: 'mention',
                editor: editor,
                triggers: const [
                  TriggerDefinition(
                    '@',
                    items: [
                      SelectOption('ada', 'Ada'),
                      SelectOption('alan', 'Alan'),
                    ],
                  ),
                ],
                onSelect: (selection) => chosen.add(selection.item.value),
              ),
              builder: (instance) {
                api = instance.api;
                return SdkTriggerMenuPart(
                  editorBuilder: (_) => const SizedBox(width: 100, height: 20),
                );
              },
            ),
          ),
        ),
      ),
    );
    editor.insert([const TokenText('@a')]);
    await tester.pumpAndSettle();
    expect(api.controller.open, isTrue);
    expect(find.text('Alan'), findsOneWidget);
    await tester.tap(find.text('Alan'));
    await tester.pumpAndSettle();
    expect(chosen, ['alan']);
    expect(api.controller.open, isFalse);
  });
}
