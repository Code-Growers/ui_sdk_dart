import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'release speed follows an accelerating flick at different sample rates',
    () {
      for (final hz in [60, 120, 240]) {
        final tracker = PointerVelocity();
        for (var i = 0; i <= (hz * .15).round(); i++) {
          final t = i * 1000 / hz, part = t / 150;
          final jitter = ((i * 7919 % 11) / 10 - .5) * .5;
          tracker.add(t, 200 * part * part * part + jitter);
        }
        expect(tracker.velocity(150), closeTo(4, .4));
        expect(tracker.velocity(200), 0);
      }
    },
  );

  test(
    'sparse samples keep their direction and duplicate timestamps are ignored',
    () {
      final tracker = PointerVelocity()
        ..add(0, 430)
        ..add(1.3, 315)
        ..add(9, 200)
        ..add(9, 500);
      expect(tracker.velocity(9), -8);
      tracker
        ..reset()
        ..add(0, 0)
        ..add(10, 5);
      expect(tracker.velocity(10), .5);
      tracker
        ..add(120, 10)
        ..add(130, 20);
      expect(tracker.velocity(130), 1);
    },
  );
}
