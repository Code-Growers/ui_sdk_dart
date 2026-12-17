import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'arrows move focus through unreachable steps and activation follows linear rules',
    (tester) async {
      final c = StepperController(
        items: const [
          StepperItem('a', 'Address'),
          StepperItem('b', 'Billing'),
          StepperItem('c', 'Confirm'),
        ],
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkStepper(
            controller: c,
            label: 'Checkout',
            panelBuilder: (item) => Text('Panel ${item.value}'),
          ),
        ),
      );
      await tester.tap(find.text('Address'));
      await tester.pumpAndSettle();
      for (final value in ['b', 'c']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(c.tabStop, value);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(c.current, 'a');
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Panel b'), findsOneWidget);
      expect(find.text('Panel a'), findsNothing);
    },
  );
}
