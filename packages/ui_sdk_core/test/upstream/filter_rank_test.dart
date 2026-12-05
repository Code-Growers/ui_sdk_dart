import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream filter-rank.test.ts cases.
void main() {
  final items = [
    for (final label in ['JavaScript', 'Lava', 'Java'])
      SelectOption(label, label),
  ];
  double ranked(SelectOption item, String query) {
    final score = fuzzyScore(item.label, query);
    return score >= .6 ? score : 0;
  }

  test("Combobox sorts items by a filter function's score, best first", () {
    final c = ComboboxController(items, score: ranked)..edit('java');
    expect(c.isOpen, isTrue);
    expect(c.visible.map((o) => o.value), ['Java', 'JavaScript']);
  });

  test('Combobox keeps the source order for the built-in filters', () {
    final c = ComboboxController(items)..edit('java');
    expect(c.visible.map((o) => o.value), ['JavaScript', 'Java']);
  });

  test("Select sorts searched items by a filter function's score", () {
    final s = SelectController(items, score: ranked)
      ..open()
      ..setQuery('java');
    expect(s.visible.map((o) => o.value), ['Java', 'JavaScript']);
  });
}
