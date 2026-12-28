import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream combobox-composition.test.ts cases. The
/// renderers translate DOM composition events into `edit(composing:)` and
/// `endComposition`.
void main() {
  List<SelectOption> rows(List<String> labels) => [
    for (final label in labels) SelectOption(label, label),
  ];

  ({ComboboxController c, List<String> heard}) setup() {
    final heard = <String>[];
    final c = ComboboxController(
      rows(['Zürich', '東京', '大阪']),
      onQueryChange: (change) =>
          heard.add(change.composing ? '(${change.value})' : change.value),
    );
    return (c: c, heard: heard);
  }

  test(
    'a composition that opens the list highlights nothing until it ends',
    () {
      final (:c, heard: _) = setup();
      c.edit('z¨', composing: true);
      expect(c.isOpen, true);
      expect(c.active, isNull);
      c.edit('東京', composing: true);
      c.endComposition('東京');
      expect(c.active, '東京');
    },
  );

  test('an input after the composition ends reports the text once', () {
    final (:c, :heard) = setup();
    c.edit('z¨', composing: true);
    c.endComposition('z¨');
    c.edit('zü');
    c.edit('zü');
    expect(heard, ['(z¨)', 'z¨', 'zü']);
  });

  test("text typed after a filter keeps filtering from it while composing", () {
    final (:c, heard: _) = setup();
    c.edit('z');
    c.edit('z¨', composing: true);
    expect(c.visible.map((o) => o.label), ['Zürich']);
  });

  test(
    "composing over a selected value's label keeps the items, not the empty list's",
    () {
      final c = ComboboxController(
        rows(['東京', '大阪']),
        emptyItems: rows(['Recent']),
        initial: ['東京'],
      )..show();
      expect(c.visible.map((o) => o.label), ['東京', '大阪']);
      c.edit('東京お', composing: true);
      expect(c.visible.map((o) => o.label), ['東京', '大阪']);
    },
  );
}
