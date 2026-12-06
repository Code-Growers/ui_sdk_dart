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
  test('window, capacity, speed cap and staleness apply independently', () {
    final capped = PointerVelocity(
      horizon: 30,
      staleAfter: 5,
      maxSpeed: 2,
      capacity: 3,
    );
    for (var i = 0; i < 10; i++) {
      capped.add(i * 10.0, i * 50.0);
    }
    expect(capped.velocity(95), 2);
    expect(capped.velocity(95.1), 0);
    capped.add(102, 480);
    capped.add(130, 488);
    expect(capped.velocity(130), closeTo(8 / 28, 1e-10));
    capped.reset();
    expect(capped.velocity(130), 0);
    for (final capacity in [0, 1]) {
      final tracker = PointerVelocity(capacity: capacity)
        ..add(0, 0)
        ..add(10, 100);
      expect(tracker.velocity(10), 0);
    }
    expect(() => PointerVelocity(horizon: -1), throwsArgumentError);
  });

  test(
    'a least squares fit returns an unclamped slope for the chosen samples',
    () {
      expect(
        leastSquaresVelocity(
          [0, 1, 2, 3, 4, 5],
          [100, 1, 4, 9, 16, 0],
          start: 1,
          end: 5,
        ),
        closeTo(8, 1e-8),
      );
      expect(leastSquaresVelocity([18, 19], [3, 15]), 12);
      expect(leastSquaresVelocity([1, 1, 1, 1], [0, 2, 3, 4]), 0);
      expect(leastSquaresVelocity([], []), 0);
      expect(() => leastSquaresVelocity([0, 1], [0]), throwsRangeError);
    },
  );
}
