import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('radio discovery uses mounted choices and custom layout order', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final radio = RadioController<int>(
      [1, 2, 3, 4],
      initial: 1,
      disabledItems: {3},
    );
    Future<void> mount(bool hideLast) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkObservationScope(
          registry: registry,
          child: SdkRadioGroup<int>(
            controller: radio,
            label: 'Shipping',
            keepIndicatorMounted: true,
            indicatorBuilder: (_, _) => const Text('*'),
            itemBuilder: (value, _, _) => Text(
              const {
                1: 'Post',
                2: 'Courier',
                3: 'Pickup',
                4: 'Courier',
              }[value]!,
            ),
            layoutBuilder: (choice) => [
              Offstage(offstage: hideLast, child: choice(4)),
              choice(3),
              choice(2),
              choice(1),
            ],
          ),
        ),
      ),
    );
    Future<AgentStatus> select(Object? input) async => (await registry.act([
      AgentStep('Shipping', 'setValue', [input]),
    ])).status;
    await mount(false);
    final items = registry.query(within: 'Shipping').single.items;
    expect(items.map((item) => item.value), ['4', '3', '2', '1']);
    expect(items.map((item) => item.label), [
      'Courier',
      'Pickup',
      'Courier',
      'Post',
    ]);
    expect(items[1].disabled, isTrue);
    expect(await select('Courier'), AgentStatus.refused);
    expect(await select(3), AgentStatus.refused);
    expect(await select('4'), AgentStatus.completed);
    expect(radio.value, 4);
    await mount(true);
    expect(await select('Courier'), AgentStatus.completed);
    expect(radio.value, 2);
    expect(await select(4), AgentStatus.refused);
    expect(await select(1), AgentStatus.completed);
    expect(radio.value, 1);
  });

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
