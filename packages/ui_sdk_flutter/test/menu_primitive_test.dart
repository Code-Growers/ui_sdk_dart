import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored menu opens from its trigger and runs items', (
    tester,
  ) async {
    final actions = <String>[];
    late MenuApi api;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Align(
            alignment: Alignment.topLeft,
            child: SdkPrimitive(
              definition: menuPrimitive,
              options: SdkMenuOptions.declarative(
                id: 'edit',
                label: 'Edit',
                items: const [
                  MenuEntry('copy', 'Copy'),
                  MenuEntry('paste', 'Paste'),
                ],
                onAction: actions.add,
              ),
              builder: (instance) {
                api = instance.api;
                final parts = instance.parts;
                return SdkMenuPart(
                  trigger: const Text('Edit menu'),
                  itemBuilder: (item, active, _) {
                    final view = parts.item.resolve(item.id);
                    return Text('${view.label}${view.active ? ' <' : ''}');
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Edit menu'));
    await tester.pumpAndSettle();
    expect(api.controller.open, isTrue);
    expect(find.textContaining('Copy'), findsOneWidget);
    await tester.tap(find.textContaining('Paste'));
    await tester.pumpAndSettle();
    expect(actions, ['paste']);
    expect(api.controller.open, isFalse);
  });
}
