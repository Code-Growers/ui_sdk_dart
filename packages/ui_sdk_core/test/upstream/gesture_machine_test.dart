import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream gesture/machine.test.ts cases that
/// [DrawerController] expresses: a bottom sheet with medium (400) and large
/// (800) snap points in an 874-pixel viewport. A positive drag moves the
/// finger down; a negative release velocity is a flick up.
const medium = DrawerSnap.pixels(400), large = DrawerSnap.pixels(800);

DrawerController<void, void> sheet({
  bool dismissible = true,
  DrawerSnap initial = medium,
  void Function(ValueChange<DrawerSnap, DrawerSnapReason>)? onSnapChange,
  void Function(PopupReason)? onDismissAttempt,
}) =>
    DrawerController<void, void>(
        points: const [medium, large],
        initial: initial,
        dismissible: dismissible,
        // UIScrollView's band: c = 0.55 over the whole viewport.
        physics: const DrawerPhysics(
          rubberBandCoefficient: .55,
          rubberBandDimension: null,
        ),
        onSnapChange: onSnapChange,
        onDismissAttempt: onDismissAttempt,
      )
      ..measure(874, 874)
      ..open();

void main() {
  group('sheet machine', () {
    test("a tap doesn't move the sheet", () {
      final c = sheet();
      final drag = c.beginHandleDrag(100, 200, 0);
      expect(drag, isNotNull);
      expect(drag!.move(100, 201, 8), isFalse);
      drag.finish(time: 16);
      expect((c.extent, c.snap, c.dragging), (400, medium, false));
    });

    test('a slow release settles on the nearest snap point', () {
      final c = sheet()..startDrag();
      c.dragBy(-150);
      c.endDrag(velocity: -.05);
      expect(c.snap, medium);
      c.startDrag();
      c.dragBy(-250);
      c.endDrag(velocity: -.05);
      expect(c.snap, large);
    });

    test('a flick up from medium snaps to large with some bounce', () {
      final c = sheet()..startDrag();
      c.dragBy(-40);
      c.endDrag(velocity: -2);
      expect(c.snap, large);
      expect(c.motion, isNotNull);
      double peak = 0;
      for (var t = 0; t < 2000; t += 4) {
        final at = c.motion!.position(t.toDouble());
        if (at > peak) peak = at;
      }
      expect(peak, greaterThan(800));
    });

    test('a flick down from the smallest snap point dismisses', () {
      final c = sheet()..startDrag();
      c.dragBy(30);
      c.endDrag(velocity: 1.5);
      expect(c.isOpen, isFalse);
    });

    test('past the largest snap point the sheet rubber-bands', () {
      final c = sheet(initial: large)..startDrag();
      c.dragBy(-200);
      expect(c.extent, greaterThan(800));
      expect(c.extent, lessThan(1000));
      expect(c.extent, closeTo(800 + rubberBand(200, 874), 1e-9));
    });

    test(
      "a sheet that can't be dismissed resists, settles back and reports the attempt",
      () {
        final attempts = <PopupReason>[];
        final c = sheet(dismissible: false, onDismissAttempt: attempts.add)
          ..startDrag();
        c.dragBy(300);
        expect(c.extent, greaterThan(100));
        c.endDrag(velocity: 1);
        expect(c.isOpen, isTrue);
        expect(c.snap, medium);
        expect(attempts, [PopupReason.swipe]);
      },
    );

    test('a touch during a settle catches the sheet where the spring is', () {
      final c = sheet()..startDrag();
      c.dragBy(-150);
      c.endDrag(velocity: -1);
      final shown = c.motion!.position(60);
      c.startDrag(visibleExtent: shown);
      expect(c.extent, closeTo(shown, 1e-9));
      expect(c.motion, isNull);
    });

    // Dart opens a drawer and moves it between snap points with the
    // renderer's own transition, so a settle the finger can catch is the
    // spring after a release: here a flick up from medium to large.
    DrawerController<void, void> settling({
      void Function()? onDismiss,
      List<DrawerSnapReason>? reasons,
    }) {
      final c = sheet(onSnapChange: (e) => reasons?.add(e.reason))..startDrag();
      c.dragBy(-150);
      c.endDrag(velocity: -1);
      expect(c.snap, large);
      expect(c.motion, isNotNull);
      reasons?.clear();
      return c;
    }

    test('a tap on an opening sheet lets it open, wherever the spring is', () {
      final reasons = <DrawerSnapReason>[];
      final c = settling(reasons: reasons);
      final shown = c.motion!.position(4);
      final drag = c.beginHandleDrag(100, 500, 4, visibleExtent: shown)!;
      expect(c.extent, closeTo(shown, 1e-9));
      drag.move(100, 503, 8);
      drag.finish(time: 16);
      expect((c.isOpen, c.snap, c.dragging), (true, large, false));
      expect(c.motion, isNotNull);
      expect(c.motion!.position(10000), closeTo(800, .5));
      expect(reasons, isEmpty);
      // A drawer that opens with the renderer's transition has no spring to
      // catch, so a tap leaves it opening.
      c
        ..close()
        ..open();
      c.beginHandleDrag(100, 500, 0, visibleExtent: 50)!
        ..move(100, 503, 4)
        ..finish(time: 8);
      expect((c.isOpen, c.snap, c.dragging), (true, medium, false));
    });

    test(
      'a drag that catches an opening sheet past the slop can still dismiss it',
      () {
        final c = settling();
        final shown = c.motion!.position(4);
        final drag = c.beginHandleDrag(100, 500, 4, visibleExtent: shown)!;
        drag.move(100, 900, 12);
        drag.finish(time: 20);
        expect(c.isOpen, isFalse);
      },
    );

    test('a programmatic snap settles with the imperative reason', () {
      final reasons = <DrawerSnapReason>[];
      final c = sheet(onSnapChange: (e) => reasons.add(e.reason));
      expect(c.setSnap(large), isTrue);
      expect(c.snap, large);
      expect(reasons, [DrawerSnapReason.imperative]);
    });

    test('a snap carries the reason that asked for it', () {
      final reasons = <DrawerSnapReason>[];
      final c = sheet(onSnapChange: (e) => reasons.add(e.reason));
      c.setSnap(large, reason: DrawerSnapReason.resize);
      expect(reasons, [DrawerSnapReason.resize]);
    });

    test('a closed sheet ignores a nudge', () {
      final c = sheet()..close();
      c.startDrag();
      c.dragBy(-50);
      c.endDrag(velocity: -1);
      expect((c.isOpen, c.dragging, c.motion), (false, false, null));
    });

    test(
      'with the iOS preset, the band past the largest snap point stops near 23px',
      () {
        // Dart's default physics is the fitted iOS preset.
        final c =
            DrawerController<void, void>(
                points: const [medium, large],
                initial: large,
              )
              ..measure(874, 874)
              ..open()
              ..startDrag();
        c.dragBy(-2190);
        final shown = c.extent - 800;
        expect(shown, greaterThan(20));
        expect(shown, lessThan(24));
      },
    );
  });
}
