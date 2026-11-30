import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('Enter submits the current multiline value', (tester) async {
    final submitted = <String>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkInput(
          label: 'Message',
          controller: InputController(initial: 'draft'),
          multiline: true,
          submitShortcut: TextareaSubmitShortcut.enter,
          onSubmitted: submitted.add,
        ),
      ),
    );
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(submitted, ['draft']);
  });
}
