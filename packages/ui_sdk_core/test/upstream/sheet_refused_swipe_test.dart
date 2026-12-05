import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream sheet-refused-swipe.test.ts cases that the
/// core drawer controller decides. A popup refusing the swipe's close cancels
/// it in onOpenChange.
void main() {
  const full = DrawerSnap.pixels(400);

  DrawerController<void, void> setup() {
    final c = DrawerController<void, void>(
      points: const [full],
      onOpenChange: (change) {
        if (!change.value) change.cancel();
      },
    )..measure(1000, 1000);
    c.open();
    return c;
  }

  group('a swipe the popup refuses snaps back', () {
    test('with the pointer driver', () {
      final c = setup();
      final drag = c.beginHandleDrag(0, 100, 0, mouse: true)!;
      for (final (i, y) in [150.0, 300.0, 500.0].indexed) {
        drag.move(0, y, (i + 1) * 16);
      }
      drag.finish(time: 64);
      expect(c.isOpen, isTrue);
      expect(c.dragging, isFalse);
      expect(c.snap, full);
      expect(c.motion?.to ?? c.extent, 400);
    });

    test('with the scroll-snap driver', () {
      final c = setup();
      // The sheet scrolled out of view.
      c.trackScrollExtent(0);
      c.settleScrollExtent(0);
      expect(c.isOpen, isTrue);
      expect(c.snap, full);
      expect(c.extent, 400);
    });
  });
}
