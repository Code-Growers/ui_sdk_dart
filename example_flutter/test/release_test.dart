import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter_example/main.dart';

void main() {
  testWidgets('filter, choose a status, review and save', (tester) async {
    await tester.pumpWidget(const ReleaseDemo());
    await tester.tap(find.text('Draft'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'ready');
    await tester.pump();
    await tester.tap(find.text('Ready'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notify reviewers · On'));
    await tester.pump();
    await tester.tap(find.text('Review changes'));
    await tester.pumpAndSettle();
    expect(
      find.text('Status: Ready. Reviewer notifications are off.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Saved as Ready'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });
}
