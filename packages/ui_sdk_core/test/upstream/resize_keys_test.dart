import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream resize-keys.test.ts. Upstream presses keys through
/// `createResize`'s `keydown`; Dart calls [ResizeController.handleKey], whose
/// result says whether the renderer prevents the key's default.
void main() {
  const lane = (x: 0.0, y: 100.0, width: 300.0, height: 80.0);
  const max = (width: 600.0, height: 200.0);

  ({bool Function(String, [ResizeHandle]) press, ResizeBox Function() lane})
  track({BoxSize? maximum}) {
    final c = ResizeController(
      initial: {'lane': lane},
      limits: (_) => ResizeLimits(
        min: (width: 100, height: 40),
        max: maximum ?? (width: double.infinity, height: double.infinity),
      ),
    );
    return (
      press: (key, [handle = ResizeHandle.s]) =>
          c.handleKey('lane', handle, key),
      lane: () => c.box('lane')!,
    );
  }

  test(
    "Home and End take an edge handle's box to its smallest and largest",
    () {
      final t = track(maximum: max);
      expect(t.press('Home'), isTrue);
      expect(t.lane(), (x: 0, y: 100, width: 300, height: 40));
      t.press('End');
      expect(t.lane(), (x: 0, y: 100, width: 300, height: 200));
    },
  );

  test(
    'Home and End keep the opposite edge in place for a north or west handle',
    () {
      final t = track(maximum: max);
      t.press('End', ResizeHandle.n);
      expect(t.lane(), (x: 0, y: -20, width: 300, height: 200));
      t.press('Home', ResizeHandle.w);
      expect(t.lane(), (x: 200, y: -20, width: 100, height: 200));
    },
  );

  test('Page Up and Page Down move an edge handle by a large step', () {
    final t = track(maximum: max);
    t.press('PageUp', ResizeHandle.e);
    expect(t.lane().width, 310);
    t.press('PageDown', ResizeHandle.e);
    t.press('PageDown', ResizeHandle.e);
    expect(t.lane().width, 290);
    t.press('PageUp', ResizeHandle.n);
    expect(t.lane(), (x: 0, y: 90, width: 290, height: 90));
    t.press('PageDown', ResizeHandle.s);
    expect(t.lane(), (x: 0, y: 90, width: 290, height: 100));
  });

  test('End leaves the key alone with no largest size to reach', () {
    final t = track();
    expect(t.press('End'), isFalse);
    expect(t.lane().height, 80);
  });

  test('a corner or the whole box takes none of these keys', () {
    final t = track(maximum: max);
    expect(t.press('Home', ResizeHandle.se), isFalse);
    expect(t.press('PageUp', ResizeHandle.move), isFalse);
  });
}
