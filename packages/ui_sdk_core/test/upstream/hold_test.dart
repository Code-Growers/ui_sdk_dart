import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream hold.test.ts cases that the platform-free
/// [HoldGesture] owns. Click suppression, keys, focus and CSS markers belong
/// to the renderers' adapters.
void main() {
  const delay = Duration(milliseconds: 500);

  test('holds once a press lasts past its delay', () {
    fakeAsync((time) {
      final holds = <int>[];
      final hold = HoldGesture<String>(
        onHold: (_, count) {
          holds.add(count);
          return null;
        },
      );
      expect(hold.start('down', HoldInput.mouse), isTrue);
      time.elapse(delay - const Duration(milliseconds: 1));
      expect(hold.held, isFalse);
      expect(holds, isEmpty);
      time.elapse(const Duration(milliseconds: 1));
      expect(hold.held, isTrue);
      expect(holds, [1]);
      expect(hold.end('up'), (
        event: 'up',
        input: HoldInput.mouse,
        held: true,
        cancelled: false,
      ));
    });
  });

  test("a short press isn't held, and its click goes through", () {
    fakeAsync((time) {
      final hold = HoldGesture<String>(onHold: (_, _) => null);
      hold.start('down', HoldInput.touch);
      time.elapse(const Duration(milliseconds: 100));
      expect(hold.end('up')!.held, isFalse);
    });
  });

  test('repeats while held, and stops repeating when onHold returns false', () {
    fakeAsync((time) {
      final holds = <int>[];
      final hold = HoldGesture<String>(
        repeat: const Duration(milliseconds: 50),
        onHold: (_, count) {
          holds.add(count);
          return count < 3;
        },
      );
      hold.start('down', HoldInput.mouse);
      time.elapse(const Duration(seconds: 2));
      expect(holds, [1, 2, 3]);
      expect(hold.active, isTrue);
    });
  });

  test(
    "a pointer that moves past the tolerance before it's held cancels the press",
    () {
      fakeAsync((time) {
        var holds = 0;
        final hold = HoldGesture<String>(
          onHold: (_, _) {
            holds++;
            return null;
          },
        );
        hold.start('down', HoldInput.pen);
        expect(hold.exceedsTolerance(6, 6), isFalse);
        expect(hold.exceedsTolerance(8, 8), isTrue);
        expect(hold.end('move', cancelled: true)!.cancelled, isTrue);
        time.elapse(delay * 2);
        expect(holds, 0);
      });
    },
  );

  test("a held press keeps going as its pointer moves", () {
    fakeAsync((time) {
      final hold = HoldGesture<String>(onHold: (_, _) => null);
      hold.start('down', HoldInput.mouse);
      time.elapse(delay);
      expect(hold.exceedsTolerance(100, 100), isFalse);
      expect(hold.active, isTrue);
    });
  });

  test('ignores a press onPress turns down', () {
    fakeAsync((time) {
      var holds = 0;
      final hold = HoldGesture<String>(
        onPress: (_) => false,
        onHold: (_, _) {
          holds++;
          return null;
        },
      );
      expect(hold.start('down', HoldInput.mouse), isFalse);
      expect(hold.active, isFalse);
      time.elapse(delay * 2);
      expect(holds, 0);
    });
  });

  test('ignores another mouse button and a second finger', () {
    final hold = HoldGesture<String>();
    expect(hold.start('first', HoldInput.touch), isTrue);
    expect(hold.start('second', HoldInput.touch), isFalse);
    expect(hold.end('up')!.event, 'up');
  });

  test(
    "a disabled element can't be pressed, and stops repeating once disabled",
    () {
      fakeAsync((time) {
        var disabled = true, holds = 0;
        final hold = HoldGesture<String>(
          disabled: () => disabled,
          repeat: const Duration(milliseconds: 50),
          onHold: (_, _) {
            holds++;
            return null;
          },
        );
        expect(hold.start('down', HoldInput.mouse), isFalse);
        disabled = false;
        expect(hold.start('down', HoldInput.mouse), isTrue);
        time.elapse(delay + const Duration(milliseconds: 100));
        final before = holds;
        expect(before, greaterThan(0));
        disabled = true;
        time.elapse(const Duration(seconds: 1));
        expect(holds, before);
      });
    },
  );

  test('cleanup stops a press under way without calling onEnd', () {
    fakeAsync((time) {
      var holds = 0;
      final hold = HoldGesture<String>(
        onHold: (_, _) {
          holds++;
          return null;
        },
      );
      hold.start('down', HoldInput.mouse);
      hold.dispose();
      time.elapse(delay * 2);
      expect((holds, hold.active, hold.end('up')), (0, false, null));
    });
  });
}
