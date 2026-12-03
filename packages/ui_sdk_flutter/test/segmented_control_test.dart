import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'controlled form reset reports the committed segment before and after owner approval',
    (tester) async {
      final form = GlobalKey<FormState>();
      final reasons = <RadioReason>[];
      var accept = false;
      late RadioController<String> segments;
      segments = RadioController(
        ['day', 'week'],
        controlled: true,
        initial: 'week',
        defaultValue: 'day',
        onChange: (event) {
          reasons.add(event.reason);
          if (accept) segments.syncValue(event.value);
        },
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Form(
            key: form,
            child: SdkSegmentedControl(
              label: 'Period',
              controller: segments,
              itemBuilder: (value, _, __) => Text(value),
            ),
          ),
        ),
      );
      final field = tester.state<FormFieldState<String>>(
        find.byWidgetPredicate((w) => w is FormField<String>),
      );
      expect(field.value, 'week');
      form.currentState!.reset();
      await tester.pump();
      expect(field.value, 'week');
      expect(field.hasInteractedByUser, isFalse);
      accept = true;
      form.currentState!.reset();
      await tester.pump();
      expect(field.value, 'day');
      expect(segments.value, 'day');
      expect(field.hasInteractedByUser, isFalse);
      expect(reasons, [RadioReason.reset, RadioReason.reset]);
    },
  );
  testWidgets(
    'vertical segments skip disabled items on both axes and support imperative focus',
    (tester) async {
      final controller = SegmentedControlController(
        ['Day', 'Week', 'Month'],
        initial: 'Day',
        disabledItems: {'Week'},
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkSegmentedControl(
                label: 'Period',
                controller: controller,
                vertical: true,
                itemBuilder: (value, _, __) => Text(value),
                indicatorBuilder: (value) =>
                    SizedBox(key: ValueKey('highlight-$value')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      controller.focus();
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      expect(controller.value, 'Day');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(controller.value, 'Month');
      expect(find.byKey(const ValueKey('highlight-Month')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(controller.value, 'Day');
      expect(
        tester.getTopLeft(find.text('Month')).dy,
        greaterThan(tester.getTopLeft(find.text('Day')).dy),
      );
    },
  );
}
