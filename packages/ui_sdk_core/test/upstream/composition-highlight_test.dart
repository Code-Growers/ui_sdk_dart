import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of the pinned upstream composition-highlight.test.ts case not already
/// covered by test/combobox_test.dart and test/command_test.dart.
void main() {
  test(
    'a select with emptyItems keeps them while composing from an empty search',
    () {
      final s = SelectController(
        [
          for (final l in ['Alpha', 'Beta', 'Gamma']) SelectOption(l, l),
        ],
        emptyItems: const [SelectOption('Recent', 'Recent')],
      )..open();
      List<String> listed() => s.visible.map((o) => o.label).toList();
      expect(listed(), ['Recent']);
      s.setQuery('が', composing: true);
      expect(listed(), ['Recent']);
    },
  );
}
