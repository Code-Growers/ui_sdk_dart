import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('the original event, count and release survive repeats and vetoes', () {
    fakeAsync((clock) {
      final calls = <int>[];
      var disabled = true;
      final gesture = HoldGesture<String>(
        repeat: const Duration(milliseconds: 25),
        disabled: () => disabled,
        onPress: (down) => down.input != HoldInput.mouse,
        onHold: (down, count) {
          expect(down.event, 'press');
          calls.add(count);
          return count < 2;
        },
      );
      expect(gesture.start('press', HoldInput.pen), false);
      disabled = false;
      expect(gesture.start('press', HoldInput.mouse), false);
      expect(gesture.start('press', HoldInput.pen), true);
      expect(gesture.start('other', HoldInput.touch), false);
      clock.elapse(const Duration(milliseconds: 499));
      expect(gesture.held, false);
      expect(gesture.exceedsTolerance(6, 8), false);
      expect(gesture.exceedsTolerance(8, 8), true);
      clock.elapse(const Duration(seconds: 1));
      expect(calls, [1, 2]);
      expect(gesture.exceedsTolerance(50, 0), false);
      expect(gesture.end('release'), (
        event: 'release',
        input: HoldInput.pen,
        held: true,
        cancelled: false,
      ));
      expect(gesture.end('again'), isNull);
    });
  });
  test('a hold can unbind or replace itself inside a callback', () {
    fakeAsync((clock) {
      var ticks = 0;
      late final HoldGesture<int> gesture;
      gesture = HoldGesture(
        delay: Duration.zero,
        repeat: const Duration(milliseconds: 10),
        onHold: (_, count) {
          ticks++;
          if (ticks == 1) {
            gesture.end(1, cancelled: true);
            gesture.start(2, HoldInput.keyboard);
          } else {
            expect(count, 1);
            gesture.dispose();
          }
          return true;
        },
      );
      gesture.start(0, HoldInput.touch);
      clock.elapse(const Duration(seconds: 2));
      expect(ticks, 2);
      expect(clock.nonPeriodicTimerCount, 0);
      expect(gesture.start(3, HoldInput.pen), false);
    });
  });
}
