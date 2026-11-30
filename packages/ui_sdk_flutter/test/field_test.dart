import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'form validation reveals an error, editing clears it, reset restores text',
    (tester) async {
      final form = GlobalKey<FormState>(), c = InputController();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: Form(
                key: form,
                child: SdkField(
                  label: 'Title',
                  controller: c,
                  required: true,
                  errors: const [
                    FieldErrorMessage(
                      'missing',
                      'Enter a title',
                      match: FieldValidity.valueMissing,
                    ),
                    FieldErrorMessage(
                      'permanent',
                      'A public title',
                      visible: true,
                    ),
                  ],
                  builder: (field) => field.input(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Enter a title'), findsNothing);
      expect(find.text('A public title'), findsOneWidget);
      expect(form.currentState!.validate(), false);
      await tester.pump();
      expect(find.text('Enter a title'), findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'Release');
      await tester.pump();
      expect(c.value, 'Release');
      expect(find.text('Enter a title'), findsNothing);
      form.currentState!.reset();
      await tester.pump();
      expect(c.value, '');
    },
  );
}
