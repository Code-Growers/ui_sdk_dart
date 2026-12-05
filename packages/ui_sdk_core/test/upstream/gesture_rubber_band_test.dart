import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream gesture/rubber-band.test.ts cases.
void main() {
  group('rubber band', () {
    test("matches UIScrollView's curve with c = 0.55 and d = 800", () {
      expect(rubberBand(100, 800), closeTo(51.5, .05));
      expect(rubberBand(200, 800), closeTo(96.7, .05));
      expect(rubberBand(400, 800), closeTo(172.5, .05));
    });

    test('never reaches the dimension', () {
      expect(rubberBand(1e9, 800), lessThan(800));
    });

    test('the inverse returns the travel that shows a given overshoot', () {
      for (final travel in [1.0, 50.0, 300.0, 2000.0]) {
        expect(
          rubberBandInverse(rubberBand(travel, 800), 800),
          closeTo(travel, 1e-6),
        );
      }
    });

    test("the slope is the curve's derivative", () {
      for (final travel in [.001, 40.0, 400.0]) {
        final numeric =
            (rubberBand(travel + .01, 800) - rubberBand(travel - .001, 800)) /
            .011;
        expect(rubberBandSlope(travel, 800), closeTo(numeric, 5e-4));
      }
    });
  });
}
