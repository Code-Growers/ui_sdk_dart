import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

Widget app(Widget child) => WidgetsApp(
  color: const Color(0xff333333),
  builder: (_, _) => Center(child: child),
);

void main() {
  testWidgets('a child keeps a short tap and a held press claims its release', (
    tester,
  ) async {
    var taps = 0, allow = false;
    final ends = <HoldEndDetails<Object>>[];
    await tester.pumpWidget(
      app(
        SdkHold(
          delay: const Duration(milliseconds: 20),
          onPress: (_) => allow,
          onEnd: ends.add,
          child: GestureDetector(
            onTap: () => taps++,
            child: const Text('Hold'),
          ),
        ),
      ),
    );
    final target = find.text('Hold');
    await tester.tap(target);
    expect(ends, isEmpty);
    expect(taps, 1);
    allow = true;
    final press = await tester.startGesture(tester.getCenter(target));
    await tester.pump(const Duration(milliseconds: 20));
    await press.up();
    expect(taps, 1);
    expect(ends.single.held, true);
    final next = await tester.startGesture(tester.getCenter(target));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(milliseconds: 100));
    expect(ends.last.cancelled, true);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await next.cancel();
    expect(ends.length, 2);
  });
  testWidgets(
    'short taps activate and a held pen claims the gesture and repeats until stopped',
    (tester) async {
      final counts = <int>[], ends = <(HoldInput, bool, bool)>[];
      var taps = 0;
      await tester.pumpWidget(
        app(
          SdkHold(
            delay: const Duration(milliseconds: 100),
            repeat: const Duration(milliseconds: 25),
            onHold: (_, count) {
              counts.add(count);
              return count < 2;
            },
            onEnd: (e) => ends.add((e.input, e.held, e.cancelled)),
            onTap: () => taps++,
            builder: (_, holding, held, child) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                child,
                Text(
                  held
                      ? 'held'
                      : holding
                      ? 'pressed'
                      : 'idle',
                ),
              ],
            ),
            child: const Text('Hold'),
          ),
        ),
      );
      final target = find.text('Hold');
      await tester.tap(target);
      expect(taps, 1);
      expect(ends.single, (HoldInput.touch, false, false));
      final pen = await tester.startGesture(
        tester.getCenter(target),
        kind: PointerDeviceKind.stylus,
      );
      final other = await tester.startGesture(tester.getCenter(target));
      await other.up();
      expect(ends.length, 1);
      await tester.pump();
      expect(find.text('pressed'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('held'), findsOneWidget);
      await pen.moveBy(const Offset(100, 50));
      await tester.pump(const Duration(milliseconds: 100));
      await pen.up();
      await tester.pump();
      expect(find.text('idle'), findsOneWidget);
      expect(ends.last, (HoldInput.pen, true, false));
      expect(counts, [1, 2]);
      expect(taps, 1);
    },
  );

  testWidgets('a surrounding scroll cancels the pending hold', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final ends = <HoldEndDetails<Object>>[];
    var ticks = 0;
    await tester.pumpWidget(
      app(
        SizedBox(
          height: 180,
          child: ListView(
            controller: scroll,
            children: [
              SdkHold(
                onHold: (_, _) {
                  ticks++;
                  return true;
                },
                onEnd: ends.add,
                child: const SizedBox(height: 100, child: Text('Drag')),
              ),
              const SizedBox(height: 800),
            ],
          ),
        ),
      ),
    );
    final p = tester.getCenter(find.text('Drag'));
    final first = await tester.startGesture(p);
    await first.moveBy(const Offset(0, -50));
    await first.moveBy(const Offset(0, -50));
    await first.up();
    await tester.pumpAndSettle();
    expect(ticks, 0);
    expect(ends.single.cancelled, true);
    expect(scroll.offset, greaterThan(0));
  });

  testWidgets(
    'keyboard activation waits for release and Escape consumes the remaining press',
    (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final ends = <HoldEndDetails<Object>>[];
      var taps = 0;
      await tester.pumpWidget(
        app(
          SdkHold(
            focusNode: focus,
            autofocus: true,
            delay: const Duration(milliseconds: 50),
            onEnd: ends.add,
            onTap: () => taps++,
            child: const Text('Hold'),
          ),
        ),
      );
      await tester.pump();
      expect(focus.hasPrimaryFocus, true);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      expect(taps, 0);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      expect(taps, 1);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(ends.last.cancelled, true);
      expect(taps, 1);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(ends.last.input, HoldInput.keyboard);
      expect(ends.last.held, true);
      expect(ends.last.event, isA<KeyUpEvent>());
      expect(taps, 1);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      focus.unfocus();
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      expect(ends.last.cancelled, true);
      expect(ends.length, 4);
    },
  );

  testWidgets(
    'unmounting during a hold cancels repetition without a release callback',
    (tester) async {
      var count = 0, ends = 0;
      await tester.pumpWidget(
        app(
          SdkHold(
            delay: Duration.zero,
            repeat: const Duration(milliseconds: 25),
            onHold: (_, _) {
              count++;
              return true;
            },
            onEnd: (_) => ends++,
            child: const Text('Hold'),
          ),
        ),
      );
      final p = await tester.startGesture(tester.getCenter(find.text('Hold')));
      await tester.pump(Duration.zero);
      expect(count, 1);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 250));
      await p.up();
      expect(count, 1);
      expect(ends, 0);
    },
  );
}
