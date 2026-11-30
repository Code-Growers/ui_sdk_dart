import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'concurrent questions receive their own answer and unmount drains the queue',
    () async {
      final confirm = ConfirmQueue<String>();
      final first = confirm('first'),
          second = confirm('second'),
          third = confirm('third');
      expect(confirm.controller.payload, 'first');
      expect(confirm.controller.close(reason: PopupReason.outsidePress), false);
      confirm.controller.close(
        value: 'confirm',
        reason: PopupReason.closePress,
      );
      expect(await first, true);
      expect(confirm.controller.payload, 'second');
      confirm.controller.unmount();
      expect(await second, false);
      expect(await third, false);
      expect(confirm.controller.isOpen, false);
    },
  );
}
