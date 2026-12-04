import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'handle follows its axis beyond the device slop and leaves cross-axis motion alone',
    () {
      const low = DrawerSnap.pixels(120), high = DrawerSnap.pixels(300);
      final c =
          DrawerController<void, void>(
              points: [low, high],
              physics: const DrawerPhysics(
                touchSlop: 10,
                mouseSlop: 4,
                velocityHorizon: 15,
              ),
            )
            ..measure(500, 500)
            ..open();
      final pending = c.beginHandleDrag(50, 100, 0)!;
      expect(c.beginHandleDrag(0, 0, 1), isNull);
      expect(pending.move(54, 94, 5), false);
      expect(c.dragging, false);
      expect(pending.move(51, 85, 10), true);
      expect(c.extent, 125);
      expect(pending.move(51, 65, 20), true);
      expect(c.extent, 145);
      pending.finish(time: 20);
      expect(c.snap, high);
      final across = c.beginHandleDrag(10, 10, 30, mouse: true)!;
      expect(across.move(25, 11, 45), false);
      expect(across.move(25, 45, 50), false);
      final mouse = c.beginHandleDrag(0, 0, 60, mouse: true)!;
      expect(mouse.move(0, 6, 65), true);
      expect(c.extent, 298);
      across.finish(time: 70);
      expect(c.dragging, true);
      mouse.finish(time: 75, cancelled: true);
      expect(c.extent, 300);
    },
  );
  test(
    'the band passes its visible velocity to the spring and raw travel to dismissal attempts',
    () {
      const low = DrawerSnap.pixels(100), high = DrawerSnap.pixels(200);
      final attempts = <PopupReason>[];
      final c =
          DrawerController<void, void>(
              points: [low, high],
              initial: high,
              dismissible: false,
              onDismissAttempt: attempts.add,
            )
            ..measure(400, 400)
            ..open();
      c.startDrag();
      c.dragBy(-60);
      final shown = c.extent - 200;
      expect(rubberBandInverse(shown, 24, coefficient: 1.9), closeTo(60, 1e-8));
      c.endDrag(velocity: -2);
      expect(
        c.motion!.velocity(0),
        closeTo(2 * rubberBandSlope(60, 24, coefficient: 1.9), 1e-8),
      );
      expect(attempts, isEmpty);
      c.startDrag();
      c.dragBy(190);
      expect(c.extent, greaterThan(75));
      c.endDrag();
      expect(attempts, [PopupReason.swipe]);
      expect(c.isOpen, true);
      expect(c.snap, low);
    },
  );
  test(
    'a moving drawer can be caught at its shown size, including inside the band',
    () {
      const low = DrawerSnap.pixels(100), high = DrawerSnap.pixels(200);
      final c = DrawerController<void, void>(points: [low, high], initial: high)
        ..measure(500, 500)
        ..open()
        ..startDrag()
        ..dragBy(-50)
        ..endDrag();
      expect(c.motion, isNotNull);
      final caught = c.beginHandleDrag(0, 100, 10, visibleExtent: 210)!;
      expect(c.extent, closeTo(210, 1e-8));
      expect(c.dragging, true);
      final travel = rubberBandInverse(10, 24, coefficient: 1.9);
      caught.move(0, 101, 20);
      expect(
        c.extent,
        closeTo(200 + rubberBand(travel - 1, 24, coefficient: 1.9), 1e-8),
      );
      caught.finish(time: 30, cancelled: true);
      final resting = c.beginHandleDrag(0, 100, 40, visibleExtent: 200)!;
      expect(c.dragging, false);
      expect(resting.move(0, 101, 45), false);
      resting.finish(time: 50);
    },
  );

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
