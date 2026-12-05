import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream sheet-rest-short-of-closed.test.ts cases.
/// The upstream scroll-snap driver maps onto DrawerController's
/// trackScrollExtent/settleScrollExtent, which mirror native scrolling.
void main() {
  const full = DrawerSnap.pixels(400);

  DrawerController<void, void> setup(List<PopupReason> closes) {
    final c = DrawerController<void, void>(
      points: const [full],
      onOpenChange: (change) {
        if (!change.value) closes.add(change.reason);
      },
    )..measure(1000, 1000);
    c.open();
    return c;
  }

  test('a swipe that comes to rest just short of closed closes the sheet', () {
    final closes = <PopupReason>[];
    final c = setup(closes);
    c.trackScrollExtent(2);
    c.settleScrollExtent(2);
    expect(c.isOpen, isFalse);
    expect(closes, [PopupReason.swipe]);
  });

  test('a swipe that comes to rest further up snaps back open', () {
    final closes = <PopupReason>[];
    final c = setup(closes);
    c.trackScrollExtent(300);
    c.settleScrollExtent(300);
    expect(c.isOpen, isTrue);
    expect(closes, isEmpty);
    expect(c.snap, full);
    expect(c.extent, 400);
  });
}
