import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream sheet-refused-snap.test.ts case. A controlled
/// drawer refuses the snap until its owner follows.
void main() {
  test(
    'a sheet sent back from a refused snap targets where it goes back to while it settles',
    () {
      const half = DrawerSnap.pixels(500), full = DrawerSnap.pixels(1000);
      final snaps = <DrawerSnap>[];
      final c = DrawerController<void, void>(
        points: const [half, full],
        controlled: true,
        onSnapChange: (change) => snaps.add(change.value),
      )..measure(1000, 1000);
      c.open();
      expect(c.snap, half);
      final drag = c.beginHandleDrag(0, 500, 0, mouse: true)!;
      for (final (i, y) in [450.0, 350.0, 250.0, 150.0].indexed) {
        drag.move(0, y, (i + 1) * 16);
      }
      drag.finish(time: 80);
      expect(snaps, [full]);
      expect(c.snap, half);
      expect(c.extent, 500);
      expect(c.motion?.to, 500);
    },
  );
}
