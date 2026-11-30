import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('editing a segmented year updates the neighboring day', (
    tester,
  ) async {
    final c = DateInputController(initial: '2024-02-29');
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff222222),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkDateInput(controller: c, label: 'Start'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(2), '2025');
    await tester.pump();
    expect(tester.widget<EditableText>(fields.at(1)).controller.text, '28');
    expect(c.value, '2025-02-28');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(c.value, '2026-02-28');
  });
}
