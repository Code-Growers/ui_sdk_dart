import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream toast-swipe.test.ts release decisions. The
/// renderers measure a swipe from press to release and ask
/// [toastSwipeDismisses]; a bottom toast swipes down to dismiss.
bool release(double dy, double ms) => toastSwipeDismisses(
  0,
  dy,
  vx: 0,
  vy: dy / ms,
  side: ToastSide.bottom,
  align: ToastAlign.end,
  rtl: false,
);

void main() {
  test(
    'a quick short swipe held still before release snaps back, and one released at once dismisses',
    () {
      expect(release(21, 1048), isFalse);
      expect(release(21, 56), isTrue);
    },
  );

  test(
    'a flick after a short rest dismisses, counting the move that starts the swipe',
    () {
      expect(release(32, 96), isTrue);
    },
  );
}
