import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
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
