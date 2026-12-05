import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream gesture/velocity.test.ts cases. Upstream's
/// `createVelocityTracker()` is a [PointerVelocity] with its defaults.

// A deterministic jitter of ±0.25px, the size of touch quantization noise.
double jitter(int index) => (((index * 7919) % 11) / 10 - .5) * .5;

double sampledVelocity(double Function(double) position, int rate, double end) {
  final tracker = PointerVelocity();
  final interval = 1000 / rate, count = (end / interval).round();
  for (var i = 0; i <= count; i++) {
    tracker.add(i * interval, position(i * interval) + jitter(i));
  }
  return tracker.velocity(end);
}

void main() {
  group('velocity', () {
    // x = D·(t/T)³, so v(T) = 3D/T, here 4px/ms at release.
    double flick(double t) => 200 * math.pow(t / 150, 3).toDouble();

    for (final rate in [60, 120, 240]) {
      test(
        'a flick sampled at ${rate}Hz reads within 10% of its true release velocity',
        () {
          expect(sampledVelocity(flick, rate, 150), inInclusiveRange(3.6, 4.4));
        },
      );
    }

    test('the three rates agree with each other within 10%', () {
      final readings = [
        for (final rate in [60, 120, 240]) sampledVelocity(flick, rate, 150),
      ];
      expect(
        readings.reduce(math.max) / readings.reduce(math.min),
        lessThan(1.1),
      );
    });

    test('a slow drag that ends in a 2px/ms flick reads at least 1.8px/ms', () {
      double position(double t) => t <= 600
          ? .1 * t
          : 60 + .1 * (t - 600) + (1.9 / 100) * math.pow(t - 600, 2).toDouble();
      expect(sampledVelocity(position, 120, 650), greaterThanOrEqualTo(1.8));
    });

    test('a 50ms rest before lifting reads 0', () {
      final tracker = PointerVelocity();
      for (var t = 0; t <= 100; t += 8) {
        tracker.add(t.toDouble(), t * 2);
      }
      expect(tracker.velocity(150), 0);
    });

    test('samples with a repeated timestamp are dropped', () {
      final tracker = PointerVelocity()
        ..add(0, 0)
        ..add(8, 8)
        ..add(8, 500)
        ..add(16, 16);
      expect(tracker.velocity(16), closeTo(1, 1e-5));
    });

    test('the estimate is clamped to 8px/ms', () {
      final tracker = PointerVelocity();
      for (var t = 0; t <= 40; t += 8) {
        tracker.add(t.toDouble(), t * 20);
      }
      expect(tracker.velocity(40), 8);
    });

    test('two samples fall back to their slope', () {
      expect(leastSquaresVelocity([0, 10], [0, 5]), .5);
    });

    test('three samples that decelerate hard keep the direction of travel', () {
      expect(leastSquaresVelocity([0, 1.3, 9], [430, 315, 200]), lessThan(0));
    });

    test('a steady 1px/ms drag with ±0.5px of noise reads within 10%', () {
      double noisy(double t) => t + jitter((t * 3).round()) * 2;
      for (final rate in [60, 120, 240]) {
        expect((sampledVelocity(noisy, rate, 400) - 1).abs(), lessThan(.1));
      }
    });

    test('samples older than the horizon are ignored', () {
      final tracker = PointerVelocity();
      for (var t = 0; t <= 400; t += 8) {
        tracker.add(t.toDouble(), t < 200 ? t * 3 : 600 + (t - 200));
      }
      expect(tracker.velocity(400), closeTo(1, 1e-5));
    });
  });
}
