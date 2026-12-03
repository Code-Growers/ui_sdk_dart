import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'touch taps defer, holds pause outside, and canceled presses never tap',
    () {
      fakeAsync((clock) {
        var steps = 0;
        RepeatPress press() => RepeatPress(
          deferTap: true,
          step: () {
            steps++;
            return true;
          },
        )..start();
        press().end(cancelled: true);
        expect(steps, 0);
        press().end(tap: () => steps += 10);
        expect(steps, 10);
        final held = press()..inside = false;
        clock.elapse(const Duration(milliseconds: 400));
        expect(steps, 10);
        held.inside = true;
        clock.elapse(const Duration(milliseconds: 120));
        expect(steps, 12);
        held.end();
        expect(steps, 12);
        expect(clock.nonPeriodicTimerCount, 0);
      });
    },
  );

  test('a held step stops at a bound and can release itself during a tick', () {
    fakeAsync((clock) {
      var count = 0;
      final release = repeatWhileHeld(() => ++count < 3);
      expect(count, 1);
      clock.elapse(const Duration(milliseconds: 399));
      expect(count, 1);
      clock.elapse(const Duration(milliseconds: 1));
      expect(count, 2);
      clock.elapse(const Duration(milliseconds: 60));
      expect(count, 3);
      expect(clock.nonPeriodicTimerCount, 0);
      release();
      late void Function() stop;
      stop = repeatWhileHeld(() {
        if (++count == 5) stop();
        return true;
      });
      clock.elapse(const Duration(seconds: 2));
      expect(count, 5);
      expect(clock.nonPeriodicTimerCount, 0);
    });
  });
}
