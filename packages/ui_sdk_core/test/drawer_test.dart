import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('owner acknowledgements wait for the request to be accepted', () {
    const lower = DrawerSnap.fraction(.25), upper = DrawerSnap.fraction(.75);
    var veto = true;
    late final DrawerController<void, void> c;
    c = DrawerController(
      points: [lower, upper],
      controlled: true,
      onSnapChange: (event) {
        c.syncSnap(event.value);
        expect(c.snap, lower);
        if (veto) event.cancel();
      },
    );
    var notifications = 0;
    c.addListener(() => notifications++);
    expect(c.setSnap(upper), isFalse);
    expect(c.snap, lower);
    expect(notifications, 0);
    veto = false;
    expect(c.setSnap(upper), isTrue);
    expect(c.snap, upper);
    expect(notifications, 1);
  });
  test(
    'a drag beyond the last snap resists and releases along the settling spring',
    () {
      const max = DrawerSnap.pixels(200);
      final c = DrawerController<void, void>(points: [max], dismissible: false)
        ..measure(600, 600)
        ..open();
      c.startDrag();
      c.dragBy(-100);
      final shown = c.extent;
      expect(shown, inExclusiveRange(200, 224));
      c.dragBy(100);
      expect(c.extent, 200);
      c.dragBy(100);
      expect(c.extent, closeTo(400 - shown, 1e-8));
      final start = c.extent;
      c.endDrag();
      expect(c.extent, 200);
      final motion = c.motion!;
      expect(motion.position(0), closeTo(start, 1e-8));
      expect(
        motion.position(motion.duration.inMilliseconds.toDouble()),
        closeTo(200, .5),
      );
      expect(motion.cssEasing, startsWith('linear('));
    },
  );

  test(
    'release velocity projects snap selection while modality follows the resting point',
    () {
      const lower = DrawerSnap.pixels(100), upper = DrawerSnap.pixels(300);
      final c = DrawerController<void, void>(
        points: [lower, upper],
        modalAbove: lower,
      );
      c.measure(600, 600);
      c.open();
      expect(c.isModal, false);
      c.startDrag();
      c.dragBy(-40);
      expect(c.isModal, false);
      c.endDrag(velocity: -1.5);
      expect(c.snap, upper);
      expect(c.isModal, true);
      c.setSnap(lower);
      expect(c.expandFromScroll(10), true);
      expect(c.snap, upper);
      c.measureContent(187);
      expect(c.resolve(const DrawerSnap.content()), 187);
    },
  );

  test(
    'a closed drawer retains the requested snap through a veto and one accepted opening',
    () {
      const first = DrawerSnap.fraction(.2), second = DrawerSnap.fraction(.8);
      var allow = false;
      final c = DrawerController<void, void>(
        points: [first, second],
        onOpenChange: (e) {
          if (!allow) e.cancel();
        },
      );
      expect(c.setSnap(second), isTrue);
      expect(c.open(), isNull);
      allow = true;
      c.open();
      expect(c.snap, second);
      c.close();
      c.open();
      expect(c.snap, first);
      c.unmount();
    },
  );
  const small = DrawerSnap.fraction(.25), large = DrawerSnap.rem(30);
  test(
    'snaps sort by measured extent and side controls keyboard direction',
    () {
      final c = DrawerController<void, void>(
        points: [large, small],
        initial: small,
        side: DrawerSide.end,
      );
      c.measure(800, 600);
      c.open();
      expect(c.extent, 200);
      c.key('ArrowRight', rtl: true);
      expect(c.extent, 480);
      c.startDrag();
      c.dragBy(-280, rtl: true);
      c.endDrag();
      expect(c.snap, small);
    },
  );
  test(
    'a vetoed swipe returns to the resting extent, next session reopens at initial',
    () async {
      final c = DrawerController<String, String>(
        points: [small, large],
        dismissible: false,
      );
      c.measure(800, 600);
      final closed = c.open(payload: 'log');
      c.startDrag();
      c.dragBy(180);
      c.endDrag();
      expect(c.isOpen, true);
      expect(c.extent, 200);
      c.setSnap(large);
      c.close(value: 'done');
      expect((await closed)!.value, 'done');
      c.open();
      expect(c.snap, small);
      c.unmount();
    },
  );
}
