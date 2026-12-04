import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'form reset leaves an owned slider alone without an explicit default',
    (tester) async {
      final form = GlobalKey<FormState>();
      final reasons = <SliderReason>[], saved = <List<double>>[];
      final owned = SliderController(
        controlled: true,
        initial: [4],
        onChange: (e) => reasons.add(e.reason),
      );
      late SliderController range;
      range = SliderController(
        controlled: true,
        initial: [1, 9],
        defaultValues: [2, 8],
        onChange: (e) {
          reasons.add(e.reason);
          range.syncValues(e.value);
        },
      );
      Widget slider(SliderController c) => SizedBox(
        width: 150,
        height: 25,
        child: SdkSlider(
          controller: c,
          thumbLabel: (i) => 'Handle $i',
          thumbBuilder: (i, v, _) => Text('$v'),
          track: const SizedBox.expand(),
          onSaved: (v) => saved.add(v!),
        ),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => Form(
            key: form,
            child: Column(children: [slider(owned), slider(range)]),
          ),
        ),
      );
      range.syncValues([4, 7]);
      owned.syncValues([5]);
      form.currentState!.reset();
      await tester.pump();
      form.currentState!.save();
      expect(reasons, [SliderReason.reset]);
      expect(saved, [
        [5.0],
        [2.0, 8.0],
      ]);
      range.setDefault([22, 8]);
      expect(range.values, [2, 8]);
      form.currentState!.reset();
      await tester.pump();
      form.currentState!.save();
      expect(saved.last, [8, 22]);
    },
  );

  testWidgets(
    'percent slider semantics format the value and both adjustments',
    (tester) async {
      final c = SliderController(initial: [.1234], max: 1, step: .0001);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => Center(
            child: SizedBox(
              width: 200,
              height: 40,
              child: SdkSlider(
                controller: c,
                thumbLabel: (_) => 'Completion',
                thumbBuilder: (_, _, _) => const SizedBox.square(dimension: 20),
                track: const SizedBox.expand(),
                locale: 'en',
                formatOptions: const NumberInputFormat(
                  style: NumberInputStyle.percent,
                ),
              ),
            ),
          ),
        ),
      );
      final node = tester.getSemantics(find.bySemanticsLabel('Completion'));
      expect(node.value, '12.34%');
      expect(node.increasedValue, '12.35%');
      expect(node.decreasedValue, '12.33%');
      expect(c.formValue, '0.1234');
    },
  );

  testWidgets('restart restores a disabled range as one owner request', (
    tester,
  ) async {
    final reasons = <SliderReason>[];
    SliderController controller({bool owned = false}) => SliderController(
      initial: [1, 9],
      step: .5,
      controlled: owned,
      onChange: (e) => reasons.add(e.reason),
    );
    var c = controller();
    await tester.pumpWidget(
      WidgetsApp(
        restorationScopeId: 'app',
        color: const Color(0xff333333),
        builder: (_, _) => Center(
          child: SizedBox(
            width: 160,
            height: 30,
            child: SdkSlider(
              controller: c,
              disabled: true,
              restorationId: 'range',
              thumbLabel: (i) => 'Handle $i',
              thumbBuilder: (i, v, _) => Text('$v'),
              track: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    expect(reasons, isEmpty);
    c.setValues([3.5, 6]);
    await tester.pump();
    c = controller();
    reasons.clear();
    await tester.restartAndRestore();
    expect(reasons, [SliderReason.restore]);
    expect(c.values, [3.5, 6]);
    c = controller(owned: true);
    reasons.clear();
    await tester.restartAndRestore();
    expect(reasons, [SliderReason.restore]);
    expect(c.values, [1, 9]);
  });

  testWidgets(
    'stacking follows the active and last changed thumb while Tab follows index',
    (tester) async {
      final c = SliderController(initial: [50, 50]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Center(
            child: SizedBox(
              width: 200,
              height: 40,
              child: SdkSlider(
                controller: c,
                track: const SizedBox.expand(),
                thumbLabel: (i) => 'Handle $i',
                thumbBuilder: (i, _, _) => SizedBox(
                  width: 20,
                  height: 20,
                  child: ColoredBox(
                    key: ValueKey('handle-$i'),
                    color: const Color(0xff000000),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      Finder handle(int i) => find.byKey(ValueKey('handle-$i'));
      final center = tester.getCenter(handle(1));
      expect(handle(1).hitTestable(), findsOneWidget);
      final drag = await tester.startGesture(center);
      await tester.pump();
      expect(handle(0).hitTestable(), findsOneWidget);
      expect(handle(1).hitTestable(), findsNothing);
      await drag.moveTo(center - const Offset(20, 0));
      await drag.moveTo(center);
      await drag.up();
      await tester.pump();
      expect(c.values, [50, 50]);
      expect(handle(0).hitTestable(), findsOneWidget);
      expect(Focus.of(tester.element(handle(0))).hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(Focus.of(tester.element(handle(1))).hasFocus, isTrue);
    },
  );

  for (final lock in ['read-only', 'disabled', 'fieldset']) {
    testWidgets('becoming $lock settles a drag before release', (tester) async {
      final commits = <SliderChange>[];
      late StateSetter update;
      var locked = false;
      final c = SliderController(
        initial: [20],
        onCommit: (event) {
          update(() => commits.add(event));
        },
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return Center(
                child: SdkFieldSet(
                  legend: 'Settings',
                  disabled: locked && lock == 'fieldset',
                  children: [
                    SizedBox(
                      width: 200,
                      height: 40,
                      child: SdkSlider(
                        controller: c,
                        thumbLabel: (_) => 'Level',
                        readOnly: locked && lock == 'read-only',
                        disabled: locked && lock == 'disabled',
                        thumbBuilder: (_, _, _) =>
                            const SizedBox(width: 10, height: 10),
                        track: const SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      final center = tester.getCenter(find.byType(SdkSlider));
      final drag = await tester.startGesture(center);
      await drag.moveTo(center + const Offset(20, 0));
      update(() => locked = true);
      await tester.pump();
      expect(commits.single.value, [60]);
      expect(commits.single.reason, SliderReason.drag);
      update(() => locked = false);
      await tester.pump();
      await drag.moveTo(center + const Offset(50, 0));
      await drag.up();
      expect(c.values, [60]);
      expect(commits, hasLength(1));
      await tester.tapAt(center);
      expect(commits.last.value, [50]);
      expect(commits, hasLength(2));
    });
  }

  for (final alignment in SliderThumbAlignment.values) {
    for (final direction in ['ltr', 'rtl', 'vertical']) {
      testWidgets('$direction slider with ${alignment.name} thumb alignment', (
        tester,
      ) async {
        final c = SliderController(initial: [0]);
        final vertical = direction == 'vertical';
        final reverse = vertical || direction == 'rtl';
        final edge = alignment == SliderThumbAlignment.edge;
        const handle = ValueKey('handle');
        await tester.pumpWidget(
          Directionality(
            textDirection: direction == 'rtl'
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: vertical ? 40 : 200,
                height: vertical ? 200 : 40,
                child: SdkSlider(
                  controller: c,
                  thumbLabel: (_) => 'Level',
                  thumbBuilder: (_, _, _) =>
                      const SizedBox(key: handle, width: 40, height: 40),
                  track: const SizedBox.expand(),
                  thumbAlignment: alignment,
                  vertical: vertical,
                ),
              ),
            ),
          ),
        );
        final center = tester.getCenter(find.byType(SdkSlider));
        Offset point(double fromStart) {
          final delta = (fromStart - 100) * (reverse ? -1 : 1);
          return center + (vertical ? Offset(0, delta) : Offset(delta, 0));
        }

        expect(tester.getCenter(find.byKey(handle)), point(edge ? 20 : 0));
        await tester.tapAt(point(edge ? 60 : 50));
        await tester.pump();
        expect(c.valueAt(0), 25);
        expect(tester.getCenter(find.byKey(handle)), point(edge ? 60 : 50));
        final drag = await tester.startGesture(point(edge ? 65 : 55));
        await drag.moveTo(point(105));
        await drag.up();
        expect(c.valueAt(0), 50);
        c.syncValues([100]);
        await tester.pump();
        expect(tester.getCenter(find.byKey(handle)), point(edge ? 180 : 200));
      });
    }
  }

  testWidgets('a thumb wider than the pointer target retains its grab offset', (
    tester,
  ) async {
    final writes = <SliderChange>[], commits = <SliderChange>[];
    final c = SliderController(
      initial: [50],
      onChange: writes.add,
      onCommit: commits.add,
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Center(
          child: SizedBox(
            width: 200,
            height: 40,
            child: SdkSlider(
              controller: c,
              thumbLabel: (_) => 'Volume',
              thumbBuilder: (_, _, _) => const SizedBox(width: 40, height: 30),
              track: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    final center = tester.getCenter(find.byType(SdkSlider));
    final drag = await tester.startGesture(center + const Offset(15, 0));
    await tester.pump();
    expect(writes, isEmpty);
    await drag.moveBy(const Offset(20, 0));
    await tester.pump();
    expect(c.values, [60]);
    await drag.up();
    expect(commits.single.reason, SliderReason.drag);
  });

  testWidgets('Escape consumes a slider press before its parent can activate', (
    tester,
  ) async {
    final commits = <SliderChange>[];
    var taps = 0;
    final c = SliderController(initial: [50], onCommit: commits.add);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Center(
          child: GestureDetector(
            onTap: () => taps++,
            child: SizedBox(
              width: 200,
              height: 40,
              child: SdkSlider(
                controller: c,
                thumbLabel: (_) => 'Volume',
                thumbBuilder: (_, _, _) => const Text('Volume'),
                track: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final center = tester.getCenter(find.byType(SdkSlider));
    final gesture = await tester.startGesture(center + const Offset(50, 0));
    await tester.pump();
    expect(c.values, [75]);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(c.values, [50]);
    expect(commits, isEmpty);
    expect(taps, 0);
    await tester.tapAt(center + const Offset(50, 0));
    expect(commits.single.value, [75]);
    expect(taps, 1);
  });

  testWidgets('track press, focused keys and commit boundaries', (
    tester,
  ) async {
    final commits = <SliderChange>[];
    final c = SliderController(initial: [20, 80], onCommit: commits.add);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff222222),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SizedBox(
              width: 200,
              height: 40,
              child: SdkSlider(
                controller: c,
                thumbLabel: (i) => 'Handle $i',
                thumbBuilder: (i, v, f) => const SizedBox(width: 8, height: 8),
                track: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final center = tester.getCenter(find.byType(SdkSlider));
    await tester.tapAt(center + const Offset(40, 0));
    await tester.pump();
    expect(c.values, [20, 70]);
    expect(commits.single.reason, SliderReason.trackPress);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(c.values, [20, 69]);
    expect(commits.last.reason, SliderReason.stepKey);
  });
}
