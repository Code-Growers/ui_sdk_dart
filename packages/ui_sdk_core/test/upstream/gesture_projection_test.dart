import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream gesture/projection.test.ts cases.
int choose(
  double extent,
  double velocity, {
  double rate = .998,
  bool skipSnapPoints = true,
}) => chooseSnapTarget(
  const [0, 300, 600, 800],
  extent,
  velocity,
  rate: rate,
  minFlingVelocity: .3,
  skipSnapPoints: skipSnapPoints,
);

void main() {
  group('projection', () {
    test('1000pt/s projects 499pt at 0.998 and 99pt at 0.99', () {
      expect(projectDistance(1, .998), closeTo(499, 1e-5));
      expect(projectDistance(1, .99), closeTo(99, 1e-5));
    });

    test('a slow release goes to the nearest candidate', () {
      expect(choose(420, .1), 1);
      expect(choose(480, -.1), 2);
    });

    test(
      'a fling lands on the candidate nearest its projection, passing others',
      () {
        expect(choose(310, 1), 3);
      },
    );

    test('a fling moves at least one candidate in its direction', () {
      expect(choose(320, .31, rate: .9), 2);
    });

    test('without skipping, a fling moves at most one candidate', () {
      expect(choose(310, 2, skipSnapPoints: false), 2);
    });

    test('a fling down from the smallest candidate projects to dismissal', () {
      expect(choose(290, -.8), 0);
    });
  });
}
