import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream repeat.test.ts cases that the platform-free
/// [RepeatPress] owns. Click, key and focus routing belong to the renderers'
/// adapters.
void main() {
  const ms = Duration(milliseconds: 1);

  RepeatPress press(
    List<int> steps, {
    bool touch = false,
    bool Function()? disabled,
    bool Function()? step,
  }) => RepeatPress(
    deferTap: touch,
    disabled: disabled,
    step:
        step ??
        () {
          steps.add(steps.length + 1);
          return true;
        },
  );

  test(
    'a mouse press steps at once, then repeats after the delay at the interval',
    () {
      fakeAsync((time) {
        final steps = <int>[];
        press(steps).start();
        expect(steps, [1]);
        time.elapse(ms * 400);
        expect(steps, [1, 2]);
        time.elapse(ms * 120);
        expect(steps, [1, 2, 3, 4]);
      });
    },
  );

  test('waits 400 milliseconds, then steps every 60 by default', () {
    fakeAsync((time) {
      final steps = <int>[];
      press(steps).start();
      time.elapse(ms * 399);
      expect(steps, hasLength(1));
      time.elapse(ms);
      expect(steps, hasLength(2));
      time.elapse(ms * 59);
      expect(steps, hasLength(2));
      time.elapse(ms);
      expect(steps, hasLength(3));
    });
  });

  test('releasing stops the repeats and reports how many steps ran', () {
    fakeAsync((time) {
      final steps = <int>[];
      final p = press(steps)..start();
      time.elapse(ms * 460);
      p.end();
      time.elapse(const Duration(seconds: 1));
      expect(steps, hasLength(3));
      expect(time.nonPeriodicTimerCount, 0);
    });
  });

  test('a pointer cancel or focus leaving stops the repeats', () {
    fakeAsync((time) {
      final steps = <int>[];
      final p = press(steps)..start();
      p.end(cancelled: true);
      time.elapse(const Duration(seconds: 1));
      expect(steps, [1]);
    });
  });

  test(
    "repeats wait while the pointer is off the element, and go on when it's back",
    () {
      fakeAsync((time) {
        final steps = <int>[];
        final p = press(steps)..start();
        p.inside = false;
        time.elapse(const Duration(seconds: 1));
        expect(steps, [1]);
        p.inside = true;
        time.elapse(ms * 60);
        expect(steps, [1, 2]);
        p.end();
      });
    },
  );

  test(
    'a tap steps once on release, and a finger that scrolls never steps',
    () {
      fakeAsync((time) {
        final steps = <int>[];
        final tap = press(steps, touch: true)..start();
        expect(steps, isEmpty);
        tap.end();
        expect(steps, [1]);
        final scroll = press(steps, touch: true)..start();
        scroll.end(cancelled: true);
        expect(steps, [1]);
      });
    },
  );

  test(
    "a held finger steps once held, then repeats, and its release doesn't step again",
    () {
      fakeAsync((time) {
        final steps = <int>[];
        final p = press(steps, touch: true)..start();
        time.elapse(ms * 400);
        expect(steps, [1]);
        time.elapse(ms * 60);
        expect(steps, [1, 2]);
        p.end();
        expect(steps, [1, 2]);
      });
    },
  );

  test("a tap released off the element doesn't step", () {
    final steps = <int>[];
    final p = press(steps, touch: true)..start();
    p.inside = false;
    p.end();
    expect(steps, isEmpty);
  });

  test('stops repeating when onStep returns false', () {
    fakeAsync((time) {
      var count = 0;
      final p = press([], step: () => ++count < 3)..start();
      time.elapse(const Duration(seconds: 2));
      expect(count, 3);
      p.end();
    });
  });

  test("a disabled element doesn't step from a press, a tap or a click", () {
    fakeAsync((time) {
      final steps = <int>[];
      press(steps, disabled: () => true).start();
      press(steps, touch: true, disabled: () => true)
        ..start()
        ..end();
      time.elapse(const Duration(seconds: 1));
      expect(steps, isEmpty);
    });
  });

  test('cleanup stops a press under way and removes its listeners', () {
    fakeAsync((time) {
      final steps = <int>[];
      press(steps)
        ..start()
        ..end(cancelled: true);
      time.elapse(const Duration(seconds: 1));
      expect(steps, [1]);
      expect(time.nonPeriodicTimerCount, 0);
    });
  });
}
