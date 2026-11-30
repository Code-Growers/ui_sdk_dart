import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'one editor handles formatted codes and rejects invalid replacements',
    (tester) async {
      final commits = <String>[];
      final c = OtpController(length: 4, onCommit: (v, _) => commits.add(v));
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkOtpInput(controller: c, label: 'Verification code'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final input = find.byType(EditableText);
      expect(input, findsOneWidget);
      await tester.enterText(input, '１２-٣٤');
      await tester.pump();
      expect(c.value, '1234');
      expect(commits, ['1234']);
      await tester.enterText(input, 'bad');
      await tester.pump();
      expect(tester.widget<EditableText>(input).controller.text, '1234');
      c.clear();
      await tester.pump();
      expect(tester.widget<EditableText>(input).controller.text, isEmpty);
    },
  );
}
