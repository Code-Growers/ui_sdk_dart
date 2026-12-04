import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'a repeat button pauses outside, resumes inside and defers pen taps',
    (tester) async {
      final steps = <RepeatDetails<Object>>[], ends = <RepeatDetails<Object>>[];
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => Center(
            child: SdkRepeat(
              delay: const Duration(milliseconds: 50),
              repeat: const Duration(milliseconds: 10),
              onStep: (e) {
                steps.add(e);
                return e.count < 3;
              },
              onEnd: ends.add,
              child: const Text('Step'),
            ),
          ),
        ),
      );
      final p = tester.getCenter(find.text('Step'));
      final mouse = await tester.startGesture(p, kind: PointerDeviceKind.mouse);
      expect(steps.single.count, 1);
      await mouse.moveBy(const Offset(100, 0));
      await tester.pump(const Duration(milliseconds: 70));
      expect(steps.length, 1);
      await mouse.moveTo(p);
      await tester.pump(const Duration(milliseconds: 40));
      await mouse.up();
      expect(steps.map((e) => e.count), [1, 2, 3]);
      expect(ends.single.input, RepeatInput.mouse);
      expect(ends.single.count, 3);
      final pen = await tester.startGesture(p, kind: PointerDeviceKind.stylus);
      expect(steps.length, 3);
      await pen.up();
      expect(steps.last.input, RepeatInput.pen);
      expect(steps.last.event, isA<PointerUpEvent>());
      final touch = await tester.startGesture(p);
      await touch.cancel();
      expect(ends.last.count, 0);
      expect(steps.length, 4);
    },
  );

  testWidgets(
    'keyboard repeat consumes native repeats and excluded keys activate once',
    (tester) async {
      final steps = <RepeatDetails<Object>>[], ends = <RepeatDetails<Object>>[];
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => Center(
            child: SdkRepeat(
              autofocus: true,
              keys: const [LogicalKeyboardKey.enter],
              onStep: (e) {
                steps.add(e);
                return true;
              },
              onEnd: ends.add,
              child: const Text('Step'),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      expect(steps.single.count, 1);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      expect(steps.length, 1);
      expect(ends.single.input, RepeatInput.keyboard);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(steps.last.input, RepeatInput.click);
      expect(steps.length, 2);
      expect(ends.length, 2);
    },
  );
}
