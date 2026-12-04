import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored command palette filters and runs', (tester) async {
    final ran = <String>[];
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkPrimitive(
            definition: commandPrimitive,
            options: SdkCommandOptions.declarative(
              id: 'cmd',
              items: const [
                CommandItem('copy', 'Copy'),
                CommandItem('paste', 'Paste'),
              ],
              onAction: ran.add,
            ),
            builder: (_) => const SdkCommandPart(),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'pas');
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsNothing);
    await tester.tap(find.text('Paste'));
    await tester.pumpAndSettle();
    expect(ran, ['paste']);
  });
}
