import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream gesture/spring.test.ts cases. Upstream's
/// `solveSpring(response, damping, displacement, velocity)` is a
/// [SpringMotion] from the displacement to 0.
SpringMotion solve(
  double response,
  double dampingRatio,
  double displacement,
  double velocity,
) => SpringMotion(
  from: displacement,
  to: 0,
  response: response,
  dampingRatio: dampingRatio,
  initialVelocity: velocity,
);

void main() {
  group('spring', () {
    for (final damping in [.6, 1.0, 1.4]) {
      test(
        'with damping $damping it starts at its displacement and velocity',
        () {
          final s = solve(.4, damping, 200, -3);
          expect(s.position(0), closeTo(200, 1e-9));
          expect(s.velocity(0), closeTo(-3, 1e-9));
        },
      );

      test(
        'with damping $damping its velocity is the derivative of its position',
        () {
          final s = solve(.4, damping, 200, -3);
          for (final t in [10.0, 120.0, 333.0]) {
            final numeric =
                (s.position(t + .001) - s.position(t - .001)) / .002;
            expect(s.velocity(t), closeTo(numeric, 1e-5));
          }
        },
      );
    }

    test(
      'a 500px critically damped move with response 0.5 settles in about 0.735s',
      () {
        final ms = solve(.5, 1, 500, 0).duration.inMilliseconds;
        expect(ms, greaterThan(700));
        expect(ms, lessThan(760));
      },
    );

    test(
      "an underdamped spring overshoots and a critically damped one doesn't",
      () {
        double minimum(SpringMotion s) => [
          for (var t = 0; t < 1000; t++) s.position(t.toDouble()),
        ].reduce(math.min);
        expect(minimum(solve(.5, .7, 500, 0)), lessThan(-1));
        expect(minimum(solve(.5, 1, 500, 0)), greaterThanOrEqualTo(0));
      },
    );

    test('the linear() easing runs from 0 to 1', () {
      final easing = SpringMotion(
        from: 0,
        to: 300,
        response: .5,
        dampingRatio: 1,
      ).cssEasing;
      expect(easing, startsWith('linear(0, '));
      expect(easing, endsWith(', 1)'));
    });

    test(
      'a spring that starts at its target has no progress to ease, so the easing is plain linear',
      () {
        expect(
          SpringMotion(
            from: 200,
            to: 200,
            response: .34,
            dampingRatio: .88,
            initialVelocity: -1,
          ).cssEasing,
          'linear',
        );
      },
    );
  });
}
