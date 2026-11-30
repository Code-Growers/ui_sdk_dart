import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'sheet uses the bottom edge and a downward swipe settles the popup result',
    (tester) async {
      final c = PopoverController<void, String>();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff111111),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkPopover(
                controller: c,
                trigger: 'Details',
                label: 'Details',
                presentation: PopupPresentation.sheet,
                content: (_) =>
                    const SizedBox(height: 100, child: Text('Body')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final barriers = find.byType(ModalBarrier).evaluate().length;
      final result = c.open();
      await tester.pumpAndSettle();
      expect(find.byType(ModalBarrier), findsNWidgets(barriers + 1));
      expect(tester.getBottomLeft(find.text('Body')).dy, closeTo(600, 1));
      await tester.drag(find.text('Close'), const Offset(0, 85));
      await tester.pumpAndSettle();
      expect((await result)?.reason, PopupReason.swipe);
    },
  );
}
