import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of the pinned upstream selection-anchor.test.ts case.
void main() {
  test(
    'setAnchor starts the next range where focus is, keeping the selection',
    () {
      final selection = ListboxController([
        for (var i = 1; i <= 6; i++) SelectOption('r$i', 'Row $i'),
      ], multiple: true);
      selection.press('r1');
      selection.setAnchor('r4');
      expect(selection.anchor, 'r4');
      expect(selection.value, ['r1']);
      selection.press('r5', shift: true);
      expect(selection.value, ['r1', 'r4', 'r5']);
      selection.setAnchor(null);
      expect(selection.anchor, isNull);
    },
  );
}
