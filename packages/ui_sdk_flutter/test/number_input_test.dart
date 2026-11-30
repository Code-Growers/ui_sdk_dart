import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'external scrub handle updates editor and forms save, reset and validate',
    (tester) async {
      final c = NumberInputController(initial: 2);
      final form = GlobalKey<FormState>();
      double? saved;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff222222),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SdkNumberInput(
                      controller: c,
                      label: 'Amount',
                      required: true,
                      onSaved: (v) => saved = v,
                    ),
                    SdkNumberScrubArea(
                      controller: c,
                      pixelsPerStep: 4,
                      child: const Text('External'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.text('External'), const Offset(16, 0));
      await tester.pump();
      expect(c.value, 6);
      form.currentState!.save();
      expect(saved, 6);
      form.currentState!.reset();
      await tester.pump();
      expect(c.value, 2);
      c.setValue(null);
      await tester.pump();
      expect(form.currentState!.validate(), false);
      await tester.pump();
      expect(find.text('Enter a number.'), findsOneWidget);
    },
  );
  testWidgets('typed drafts and repeated steps commit through native editor', (
    tester,
  ) async {
    final commits = <double?>[];
    final c = NumberInputController(
      initial: 5,
      min: 0,
      max: 10,
      onCommit: (value, _) => commits.add(value),
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkNumberInput(controller: c, label: 'Quantity'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '25');
    await tester.pump();
    expect(c.text, '25');
    expect(c.value, 5);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(c.text, '10');
    expect(commits, [10]);
    c.focus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(c.value, 9);
    expect(commits, [10, 9]);
    await tester.tap(find.text('−'));
    await tester.pumpAndSettle();
    expect(c.value, 8);
    expect(commits, [10, 9, 8]);
  });
}
