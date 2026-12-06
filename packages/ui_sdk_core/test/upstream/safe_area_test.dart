import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream safe-area.test.ts cases. Upstream
/// `createSafeArea().start/contains` maps onto PopupHoverBridge.start/move.
// A submenu to the right of a trigger that ends at x = 200.
const AnchorBox submenu = (x: 200, y: 100, width: 160, height: 200);

bool contains(
  PopupHoverBridge area,
  PointerPosition point,
  AnchorBox target, {
  bool horizontal = true,
  void Function()? onRest,
}) => area.move(point, target, horizontal: horizontal, onRest: onRest ?? () {});

void main() {
  group('safe area', () {
    test('moves toward the submenu inside the triangle are protected', () {
      final area = PopupHoverBridge()..start((x: 190, y: 120));
      expect(contains(area, (x: 195, y: 140), submenu), isTrue);
      area.stop();
    });

    test('moves away from the submenu are not', () {
      final area = PopupHoverBridge()..start((x: 190, y: 120));
      expect(contains(area, (x: 150, y: 140), submenu), isFalse);
    });

    test('moves outside the triangle are not', () {
      final area = PopupHoverBridge()..start((x: 190, y: 120));
      expect(contains(area, (x: 195, y: 400), submenu), isFalse);
    });

    test('moves straight down from a trigger next to the submenu are not', () {
      final area = PopupHoverBridge()..start((x: 195, y: 120));
      expect(contains(area, (x: 195, y: 130), submenu), isFalse);
    });

    test('resting inside the triangle expires the protection', () {
      fakeAsync((clock) {
        final area = PopupHoverBridge(
          restTimeout: const Duration(milliseconds: 300),
        )..start((x: 190, y: 120));
        var rested = false;
        expect(
          contains(
            area,
            (x: 195, y: 140),
            submenu,
            onRest: () => rested = true,
          ),
          isTrue,
        );
        clock.elapse(const Duration(milliseconds: 300));
        expect(rested, isTrue);
        expect(contains(area, (x: 196, y: 141), submenu), isFalse);
      });
    });

    test('works when the submenu flipped to the left', () {
      const left = (x: 0.0, y: 100.0, width: 100.0, height: 200.0);
      final area = PopupHoverBridge()..start((x: 110, y: 120));
      expect(contains(area, (x: 105, y: 140), left), isTrue);
      area.stop();
    });

    test(
      "along y, moves toward a panel below cross other triggers, and moves sideways don't",
      () {
        const panel = (x: 80.0, y: 60.0, width: 320.0, height: 100.0);
        final crossing = PopupHoverBridge()..start((x: 170, y: 40));
        expect(
          contains(crossing, (x: 180, y: 50), panel, horizontal: false),
          isTrue,
        );
        crossing.stop();
        final sideways = PopupHoverBridge()..start((x: 170, y: 40));
        expect(
          contains(sideways, (x: 200, y: 41), panel, horizontal: false),
          isFalse,
        );
      },
    );
  });
}
