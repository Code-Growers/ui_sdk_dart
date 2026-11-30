import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('radio indicators can stay mounted and are decorative', (
    tester,
  ) async {
    final c = RadioController(['a', 'b'], initial: 'a');
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkRadioGroup(
          controller: c,
          label: 'Choice',
          itemBuilder: (value, _, _) => Text(value.toUpperCase()),
          indicatorBuilder: (value, checked) => Text('$value: $checked'),
          keepIndicatorMounted: true,
        ),
      ),
    );
    expect(find.text('a: true'), findsOneWidget);
    expect(find.text('b: false'), findsOneWidget);
    expect(find.bySemanticsLabel('a: true'), findsNothing);
    await tester.tap(find.text('B'));
    await tester.pump();
    expect(c.value, 'b');
    expect(find.text('a: false'), findsOneWidget);
    expect(find.text('b: true'), findsOneWidget);
    semantics.dispose();
  });
  testWidgets('required score participates in form validation and reset', (
    tester,
  ) async {
    final c = RatingController(), form = GlobalKey<FormState>();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Form(
          key: form,
          child: SdkRating(
            label: 'Review',
            controller: c,
            required: true,
            itemBuilder: (score, fill, focused) => Text('$score'),
          ),
        ),
      ),
    );
    expect(form.currentState!.validate(), false);
    c.setValue(3);
    await tester.pump();
    expect(form.currentState!.validate(), true);
    form.currentState!.reset();
    await tester.pump();
    expect(c.value, null);
    expect(form.currentState!.validate(), false);
  });
  testWidgets('five visual stars provide ten independent half-star targets', (
    tester,
  ) async {
    final c = RatingController(step: .5, deselectable: true);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SdkRating.stars(
            label: 'Review',
            controller: c,
            starBuilder: (s) => SizedBox(
              key: ValueKey(s.index),
              width: 40,
              height: 30,
              child: const Text('★'),
            ),
          ),
        ),
      ),
    );
    expect(find.text('★'), findsNWidgets(5));
    final rect = tester.getRect(find.byKey(const ValueKey(3)));
    await tester.tapAt(Offset(rect.left + 8, rect.center.dy));
    await tester.pump();
    expect(c.value, 2.5);
    await tester.tapAt(Offset(rect.right - 8, rect.center.dy));
    await tester.pump();
    expect(c.value, 3);
  });

  testWidgets('fractional rating uses radio keyboard input and selection', (
    tester,
  ) async {
    final c = RatingController(step: 0.5, initial: 2);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff222222),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkRating(
              label: 'Score',
              controller: c,
              itemBuilder: (score, fill, focus) => Text('Score $score'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(c.value, 2.5);
    await tester.tap(find.text('Score 4.5'));
    await tester.pump();
    expect(c.value, 4.5);
  });
}
