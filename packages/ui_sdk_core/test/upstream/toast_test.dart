import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream toast.test.ts cases. The upstream toaster's
/// timers live in the Dart region controller, and the upstream region's
/// button press is `Toaster.activate`.
void main() {
  group('the queue', () {
    test('a message or options make a toast, newest first, with an id', () {
      final toast = Toaster();
      final first = toast.show('Saved');
      final second = toast.show('Deleted', description: 'report.pdf');
      expect(toast.entries.map((e) => e.id), [second, first]);
      final saved = toast.entries[1];
      expect(saved.title, 'Saved');
      expect(saved.type, ToastType.normal);
      expect(saved.duration, const Duration(seconds: 5));
      expect(toast.entries[0].title, 'Deleted');
      expect(toast.entries[0].description, 'report.pdf');
    });

    test('a message with options merges them', () {
      final toast = Toaster();
      toast.show(
        'Saved',
        description: 'Just now',
        duration: const Duration(seconds: 1),
      );
      final entry = toast.entries[0];
      expect(entry.title, 'Saved');
      expect(entry.description, 'Just now');
      expect(entry.duration, const Duration(seconds: 1));
    });

    test('shorthands set the type, errors are assertive and loading stays', () {
      final toast = Toaster();
      toast.show('Failed', type: ToastType.error);
      toast.show('Saving', type: ToastType.loading);
      toast.show('Saved', type: ToastType.success);
      final [success, loading, error] = toast.entries;
      expect(success.type, ToastType.success);
      expect(success.assertive, isFalse);
      expect(success.duration, const Duration(seconds: 5));
      expect(loading.type, ToastType.loading);
      expect(loading.duration, isNull);
      expect(error.type, ToastType.error);
      expect(error.assertive, isTrue);
    });

    test("the toaster's duration is the default, and Infinity stays", () {
      final toast = Toaster(defaultDuration: const Duration(seconds: 8));
      toast.show('A');
      toast.show('B', persistent: true);
      expect(toast.entries.map((e) => e.duration), [
        null,
        const Duration(seconds: 8),
      ]);
    });

    test("a toast with an id that's showing is updated, not added again", () {
      final toast = Toaster();
      toast.show('Uploading', id: 'upload');
      toast.show('Uploaded', id: 'upload');
      expect(toast.entries, hasLength(1));
      expect(toast.entries[0].id, 'upload');
      expect(toast.entries[0].title, 'Uploaded');
      expect(toast.entries[0].version, 2);
    });

    test(
      'update changes a showing toast and never brings back a closed one',
      () {
        final toast = Toaster();
        final id = toast.show('Saving');
        expect(
          toast.update(id, title: 'Saved', type: ToastType.success),
          isTrue,
        );
        expect(toast.entries[0].title, 'Saved');
        expect(toast.entries[0].type, ToastType.success);
        toast.dismiss(id);
        expect(toast.update(id, title: 'Again'), isFalse);
        expect(toast.entries, isEmpty);
      },
    );

    test('dismiss closes one toast by id, or all of them, and reports why', () {
      final toast = Toaster();
      final reasons = <String>[];
      final a = toast.show(
        'A',
        onDismiss: (e) => reasons.add('a:${e.reason.name}'),
      );
      toast.show('B', onDismiss: (e) => reasons.add('b:${e.reason.name}'));
      toast.show('C');
      toast.dismiss(a);
      expect(toast.entries.map((e) => e.title), ['C', 'B']);
      toast.dismissAll();
      expect(toast.entries, isEmpty);
      expect(reasons, ['a:imperative', 'b:imperative']);
    });

    test('onDismiss can keep a toast', () {
      final toast = Toaster();
      final id = toast.show(
        'Unsaved',
        onDismiss: (e) {
          if (e.reason == ToastDismissReason.swipe) e.cancel();
        },
      );
      expect(toast.dismiss(id, reason: ToastDismissReason.swipe), isFalse);
      expect(toast.entries, hasLength(1));
      expect(toast.dismiss(id, reason: ToastDismissReason.closePress), isTrue);
    });

    test(
      'a promise toast loads, then shows the result with a fresh duration',
      () async {
        final toast = Toaster();
        final done = Completer<String>();
        final id = toast.promise(
          () => done.future,
          loading: 'Saving',
          success: (name) => 'Saved $name',
          failure: (_) => 'Failed',
        );
        expect(toast.entries[0].id, id);
        expect(toast.entries[0].type, ToastType.loading);
        expect(toast.entries[0].duration, isNull);
        done.complete('report.pdf');
        await pumpEventQueue();
        expect(toast.entries[0].id, id);
        expect(toast.entries[0].type, ToastType.success);
        expect(toast.entries[0].title, 'Saved report.pdf');
        expect(toast.entries[0].duration, const Duration(seconds: 5));
      },
    );

    test('a rejected promise turns into an error', () async {
      final toast = Toaster();
      toast.promise<void>(
        () => Future.error(StateError('offline')),
        loading: 'Saving',
        failure: (_) => 'Failed',
        failureDescription: (error) => (error as StateError).message,
      );
      await pumpEventQueue();
      expect(toast.entries[0].type, ToastType.error);
      expect(toast.entries[0].title, 'Failed');
      expect(toast.entries[0].description, 'offline');
    });

    test(
      'a function that throws before it returns a promise turns into an error',
      () async {
        final toast = Toaster();
        expect(
          () => toast.promise<void>(
            () => throw StateError('Name is required'),
            loading: 'Saving',
            failure: (error) => (error as StateError).message,
          ),
          returnsNormally,
        );
        await pumpEventQueue();
        expect(toast.entries[0].type, ToastType.error);
        expect(toast.entries[0].title, 'Name is required');
      },
    );

    test('a promise toast dismissed while loading stays closed', () async {
      final toast = Toaster();
      final done = Completer<void>();
      final id = toast.promise<void>(
        () => done.future,
        loading: 'Saving',
        success: (_) => 'Saved',
      );
      toast.dismiss(id);
      done.complete();
      await pumpEventQueue();
      expect(toast.entries, isEmpty);
    });

    // Only the first half: Dart has no way to tell the host that the app
    // placed its own region (see the GAP list).
    test('the first toast asks the overlay host for a region, unless the app '
        'placed one', () {
      final overlays = createOverlays();
      overlays.toaster.show('A');
      overlays.toaster.show('B');
      expect(overlays.entries.map((e) => e.type), ['toaster']);

      final other = createOverlays();
      final placed = ToastRegionController(other.toaster)..attach();
      addTearDown(placed.dispose);
      other.toaster.show('A');
      expect(other.entries, isEmpty);
    });
  });

  group('timers', () {
    const ms = Duration(milliseconds: 1);
    ({Toaster toaster, ToastRegionController region}) setUp(
      FakeAsync time, {
      int maxVisible = 3,
    }) {
      final toaster = Toaster(defaultDuration: const Duration(seconds: 4));
      final region = ToastRegionController(
        toaster,
        maxVisible: maxVisible,
        now: () => time.elapsed,
      )..attach();
      return (toaster: toaster, region: region);
    }

    test('a shown toast expires after its duration', () {
      fakeAsync((time) {
        final (:toaster, :region) = setUp(time);
        toaster.show('a', id: 'a');
        time.elapse(ms * 3999);
        expect(toaster.entry('a'), isNotNull);
        time.elapse(ms);
        expect(toaster.entry('a'), isNull);
        region.dispose();
      });
    });

    test('Infinity never expires', () {
      fakeAsync((time) {
        final (:toaster, :region) = setUp(time);
        toaster.show('a', id: 'a', persistent: true);
        time.elapse(ms * 1e9.toInt());
        expect(toaster.entry('a'), isNotNull);
        region.dispose();
      });
    });

    test('pausing keeps the time left, and resuming continues from it', () {
      fakeAsync((time) {
        final (:toaster, :region) = setUp(time);
        toaster.show('a', id: 'a');
        time.elapse(ms * 1000);
        region.pause('hover');
        time.elapse(ms * 10000);
        region.resume('hover');
        time.elapse(ms * 2999);
        expect(toaster.entry('a'), isNotNull);
        time.elapse(ms);
        expect(toaster.entry('a'), isNull);
        region.dispose();
      });
    });

    test(
      'pause reasons hold separately: one clearing never resumes while another holds',
      () {
        fakeAsync((time) {
          final (:toaster, :region) = setUp(time);
          toaster.show('a', id: 'a', duration: ms * 1000);
          region.pause('hover');
          region.pause('window');
          region.resume('hover');
          time.elapse(ms * 5000);
          expect(toaster.entry('a'), isNotNull);
          region.resume('window');
          time.elapse(ms * 1000);
          expect(toaster.entry('a'), isNull);
          region.dispose();
        });
      },
    );

    // Dart resumes the uncovered toast as soon as the newer one leaves,
    // where upstream waits for the next update with the same shown set.
    test(
      'a toast pushed out of view waits with its time, and one never shown never starts',
      () {
        fakeAsync((time) {
          final (:toaster, :region) = setUp(time, maxVisible: 1);
          toaster.show('a', id: 'a', duration: ms * 2000);
          time.elapse(ms * 500);
          toaster.show('b', id: 'b', duration: ms * 2000);
          time.elapse(ms * 2000);
          expect(toaster.entry('b'), isNull);
          expect(toaster.entry('a'), isNotNull);
          time.elapse(ms * 1499);
          expect(toaster.entry('a'), isNotNull);
          time.elapse(ms);
          expect(toaster.entry('a'), isNull);
          region.dispose();
        });
      },
    );

    // Upstream "held" is a toast with a pending action.
    test('an update restarts the countdown, and a held toast waits', () {
      fakeAsync((time) {
        final (:toaster, :region) = setUp(time);
        final gate = Completer<void>();
        toaster.show(
          'a',
          id: 'a',
          duration: ms * 1000,
          action: ToastAction('Undo', run: () => gate.future, dismiss: false),
        );
        time.elapse(ms * 900);
        toaster.update('a', title: 'a2');
        time.elapse(ms * 900);
        expect(toaster.entry('a'), isNotNull);
        toaster.activate('a');
        time.elapse(ms * 5000);
        expect(toaster.entry('a'), isNotNull);
        gate.complete();
        time.flushMicrotasks();
        time.elapse(ms * 99);
        expect(toaster.entry('a'), isNotNull);
        time.elapse(ms);
        expect(toaster.entry('a'), isNull);
        region.dispose();
      });
    });

    test(
      'a canceled timeout counts the full duration again, and a pause only pauses it',
      () {
        fakeAsync((time) {
          final (:toaster, :region) = setUp(time);
          var expired = 0, cancel = true;
          toaster.show(
            'a',
            id: 'a',
            duration: ms * 1000,
            onDismiss: (e) {
              expired++;
              if (cancel) e.cancel();
            },
          );
          time.elapse(ms * 1000);
          expect(expired, 1);
          cancel = false;
          time.elapse(ms * 400);
          region.pause('hover');
          region.resume('hover');
          expect(expired, 1);
          time.elapse(ms * 599);
          expect(expired, 1);
          time.elapse(ms);
          expect(expired, 2);
          expect(toaster.entry('a'), isNull);
          region.dispose();
        });
      },
    );

    test('a duration changed from Infinity to a number starts counting', () {
      fakeAsync((time) {
        final (:toaster, :region) = setUp(time);
        toaster.show('a', id: 'a', persistent: true);
        time.elapse(ms * 10000);
        toaster.update('a', duration: ms * 1000);
        time.elapse(ms * 999);
        expect(toaster.entry('a'), isNotNull);
        time.elapse(ms);
        expect(toaster.entry('a'), isNull);
        region.dispose();
      });
    });
  });

  group('swipe', () {
    bool dismisses(
      double dx,
      double dy, {
      double vx = 0,
      double vy = 0,
      ToastSide side = ToastSide.bottom,
      ToastAlign align = ToastAlign.end,
      bool rtl = false,
    }) => toastSwipeDismisses(
      dx,
      dy,
      vx: vx,
      vy: vy,
      side: side,
      align: align,
      rtl: rtl,
    );

    test(
      'directions follow the side, and the alignment in the writing direction',
      () {
        // bottom end ltr: down and right.
        expect(dismisses(0, 60), isTrue);
        expect(dismisses(60, 0), isTrue);
        expect(dismisses(-60, 0), isFalse);
        expect(dismisses(0, -60), isFalse);
        // bottom end rtl: down and left.
        expect(dismisses(-60, 0, rtl: true), isTrue);
        expect(dismisses(60, 0, rtl: true), isFalse);
        // top start ltr: up and left.
        const top = ToastSide.top, start = ToastAlign.start;
        expect(dismisses(0, -60, side: top, align: start), isTrue);
        expect(dismisses(-60, 0, side: top, align: start), isTrue);
        expect(dismisses(60, 0, side: top, align: start), isFalse);
        // top center: up only.
        const center = ToastAlign.center;
        expect(dismisses(0, -60, side: top, align: center), isTrue);
        expect(dismisses(60, 0, side: top, align: center), isFalse);
        expect(dismisses(-60, 0, side: top, align: center), isFalse);
      },
    );

    test(
      'far enough or fast enough dismisses, toward allowed directions only',
      () {
        expect(dismisses(0, 45), isTrue);
        expect(dismisses(0, 20), isFalse);
        expect(dismisses(0, 20, vy: 0.5), isTrue);
        expect(dismisses(-80, 0, vx: -2), isFalse);
      },
    );
  });

  group('confirm', () {
    test(
      'without an alert dialog of yours, the overlay host renders one and it answers',
      () async {
        final overlays = createOverlays();
        const options = ConfirmOptions('Delete it?');
        final answer = overlays.confirm(options);
        final [entry] = overlays.entries;
        expect(entry.type, 'confirm');
        final queue = entry.data! as ConfirmQueue<ConfirmOptions>;
        expect(queue.controller.payload, same(options));
        queue.controller.close(
          value: 'confirm',
          reason: PopupReason.closePress,
        );
        expect(await answer, isTrue);
        overlays.unmount(entry.id);
        expect(overlays.entries, isEmpty);
      },
    );
  });

  group('buttons', () {
    test(
      'a press that succeeds leaves no entry, and a failed one goes with its toast',
      () async {
        final toaster = Toaster();
        var fail = false;
        final id = toaster.show(
          'Saved',
          persistent: true,
          action: ToastAction(
            'Retry',
            dismiss: false,
            run: () => fail ? Future<void>.error('offline') : Future.value(),
          ),
        );
        final first = toaster.activate(id);
        expect(toaster.pending(id), isTrue);
        expect(await first, isTrue);
        expect(toaster.pending(id), isFalse);
        expect(toaster.error(id), isNull);
        fail = true;
        expect(await toaster.activate(id), isFalse);
        expect(toaster.pending(id), isFalse);
        expect(toaster.error(id), 'offline');
        toaster.dismiss(id);
        expect(toaster.error(id), isNull);
      },
    );
  });
  test('focus goes to the next toast, else the one before, else back', () {
    expect(focusAfterClose(['a', 'b', 'c'], 'b', 'page'), 'c');
    expect(focusAfterClose(['a', 'b', 'c'], 'c', 'page'), 'b');
    expect(focusAfterClose(['a'], 'a', 'page'), 'page');
  });
  test(
    'a press becomes a swipe past a few pixels, on an axis with a direction',
    () {
      const down = [SwipeDirection.down];
      expect(swipeAxis(3, 2, down), isNull);
      expect(swipeAxis(0, 20, down), SwipeAxis.y);
      expect(swipeAxis(20, 2, down), SwipeAxis.none);
      expect(
        swipeAxis(
          20,
          2,
          toastSwipeDirections(ToastSide.bottom, ToastAlign.end),
        ),
        SwipeAxis.x,
      );
    },
  );

  test('movement toward a direction is free, and against it resists', () {
    const down = [SwipeDirection.down];
    expect(swipeOffset(0, 50, SwipeAxis.y, down), (x: 0.0, y: 50.0));
    final against = swipeOffset(0, -50, SwipeAxis.y, down).y;
    expect(against, lessThan(0));
    expect(against, greaterThan(-15));
    expect(toastSwipeDirections(ToastSide.top, ToastAlign.center), [
      SwipeDirection.up,
    ]);
    expect(toastSwipeDirections(ToastSide.bottom, ToastAlign.end, rtl: true), [
      SwipeDirection.down,
      SwipeDirection.left,
    ]);
  });
}
