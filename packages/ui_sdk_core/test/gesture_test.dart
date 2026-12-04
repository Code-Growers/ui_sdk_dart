import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'stroke sectors wrap clockwise, rotate and share a radial dead zone',
    () {
      expect(sectorOf(30, -2, 4), 1);
      expect(sectorOf(3, 4, 8), -1);
      expect(sectorOf(3, 4, 8, deadZone: 5), 3);
      expect(sectorOf(-18, 0, 4), 3);
      expect(sectorOf(0, -18, 4), 0);
      expect(sectorOf(0, 18, 4), 2);
      expect(sectorOf(18, 0, 4, start: .25), 0);
      expect(sectorOf(18, 0, 4, start: -2.75), 0);
      expect(sectorOf(0, -18, 0), -1);
    },
  );

  test(
    'projection preserves direction and snap selection can limit a fling to the next stop',
    () {
      expect(projectDistance(2, .99), closeTo(198, 1e-8));
      expect(projectDistance(-1, .998), closeTo(-499, 1e-8));
      int target(double velocity, {bool skip = true}) => chooseSnapTarget(
        [0, 100, 200, 300],
        105,
        velocity,
        rate: .99,
        minFlingVelocity: .5,
        skipSnapPoints: skip,
      );
      expect(target(-.49), 1);
      expect(target(2), 3);
      expect(target(2, skip: false), 2);
      expect(target(-2, skip: false), 1);
      expect(target(-2), 0);
    },
  );
}
