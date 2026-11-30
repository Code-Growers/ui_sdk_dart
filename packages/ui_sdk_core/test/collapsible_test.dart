import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'controlled request waits for owner, veto and controller replacement are respected',
    () {
      final first = CollapsibleController(), second = CollapsibleController();
      final requests = <bool>[];
      final instance = collapsiblePrimitive.create(
        CollapsibleOptions(
          controller: first,
          open: false,
          onChange: (event) => requests.add(event.value),
        ),
      );
      expect(first.open(), true);
      expect(first.isOpen, false);
      expect(requests, [true]);
      instance.updateOptions(
        CollapsibleOptions(
          controller: second,
          open: true,
          onChange: (event) => event.cancel(),
        ),
      );
      expect(first.close(), false);
      expect(second.isOpen, true);
      expect(second.close(), false);
      instance.dispose();
      expect(second.open(), false);
    },
  );
}
