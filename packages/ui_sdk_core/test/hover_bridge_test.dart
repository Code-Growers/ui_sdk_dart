import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'travel toward a popup grants time across its gap and expires at rest or on reversal',
    () {
      fakeAsync((clock) {
        var rests = 0;
        final bridge = PopupHoverBridge();
        void rest() {
          rests++;
        }

        const target = (x: 60.0, y: 0.0, width: 80.0, height: 40.0);
        bridge.start((x: 20, y: 20), rest);
        expect(
          bridge.move((x: 30, y: 20), target, horizontal: true, onRest: rest),
          true,
        );
        clock.elapse(const Duration(milliseconds: 220));
        expect(
          bridge.move((x: 40, y: 25), target, horizontal: true, onRest: rest),
          true,
        );
        clock.elapse(const Duration(milliseconds: 299));
        expect(rests, 0);
        clock.elapse(const Duration(milliseconds: 1));
        expect(rests, 1);
        bridge.start((x: 20, y: 20), rest);
        expect(
          bridge.move((x: 40, y: 20), target, horizontal: true, onRest: rest),
          true,
        );
        expect(
          bridge.move((x: 30, y: 20), target, horizontal: true, onRest: rest),
          false,
        );
        expect(bridge.active, false);
        clock.elapse(const Duration(seconds: 1));
        expect(rests, 1);
      });
    },
  );
}
