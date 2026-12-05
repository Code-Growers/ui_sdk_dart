import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream listbox-range.test.ts cases. Dart has no
/// separate range helpers, so each case checks the same result through
/// ListboxController (Shift ranges, toggling, order) or SelectController
/// (select all). A key that can't be chosen is a disabled option.
void main() {
  const order = ['a', 'b', 'c', 'd', 'e', 'f'];
  ListboxController list({
    bool automatic = false,
    Set<String> disabled = const {},
  }) => ListboxController(
    [
      for (final key in order)
        SelectOption(key, key.toUpperCase(), disabled: disabled.contains(key)),
    ],
    multiple: true,
    automatic: automatic,
    preserveSelectionOrder: true,
  );

  group('listbox ranges', () {
    test('keys between two keys include both, in either direction', () {
      for (final (from, to) in [('b', 'd'), ('d', 'b')]) {
        final c = list(automatic: true)..press(from);
        c.press(to, shift: true);
        expect(c.value.toSet(), {'b', 'c', 'd'});
      }
      final same = list(automatic: true)..press('c');
      same.press('c', shift: true);
      expect(same.value, ['c']);
    });

    test("keys that aren't in the list make no range", () {
      final c = list(automatic: true)..press('b');
      c.press('x', shift: true);
      expect(c.value, ['b']);
    });

    test('a range that replaces the selection is only the range', () {
      final c = list(automatic: true)..setValue(['a', 'f']);
      c.setAnchor('b');
      c.press('d', shift: true);
      expect(c.value, ['b', 'c', 'd']);
    });

    test('a range that adds keeps the base first, in its order', () {
      final c = list()..setValue(['f', 'a']);
      c.setAnchor('c');
      c.press('e', shift: true);
      expect(c.value, ['f', 'a', 'c', 'd', 'e']);
    });

    test(
      'extending again replaces the range, not the base, so a range can shrink',
      () {
        final c = list()..setValue(['f']);
        c.setAnchor('b');
        c.press('e', shift: true);
        expect(c.value, ['f', 'b', 'c', 'd', 'e']);
        c.press('c', shift: true);
        expect(c.value, ['f', 'b', 'c']);
      },
    );

    test("a range skips keys that can't be chosen", () {
      final c = list(automatic: true, disabled: {'c'})..press('a');
      c.press('d', shift: true);
      expect(c.value, ['a', 'b', 'd']);
    });

    test("a range from an anchor that can't be chosen starts after it", () {
      final c = list(automatic: true, disabled: {'a'})..setAnchor('a');
      expect(c.anchor, 'a');
      c.press('c', shift: true);
      expect(c.value, ['b', 'c']);
    });

    test('toggling adds a key at the end, or removes it', () {
      final c = list()..setValue(['a', 'c']);
      c.press('b');
      expect(c.value, ['a', 'c', 'b']);
      c.press('a');
      expect(c.value, ['c', 'b']);
    });

    SelectController selectAll(Set<String> disabled) => SelectController(
      [
        for (final key in ['a', 'b', 'c', 'd'])
          SelectOption(key, key, disabled: disabled.contains(key)),
      ],
      multiple: true,
      selectAllLabel: 'All',
    );
    void toggleAll(SelectController s) {
      s.open();
      s.choose(s.listRows.whereType<SelectAllOption>().single.value);
    }

    test('toggling all selects every selectable key, then none of them', () {
      final s = selectAll({'c'})..setValues(['d']);
      toggleAll(s);
      expect(s.selectedValues, ['d', 'a', 'b']);
      toggleAll(s);
      expect(s.selectedValues, isEmpty);
    });

    test("toggling all leaves keys that can't be chosen as they were", () {
      final s = selectAll({'c'})..syncValues(['c', 'a', 'b', 'd']);
      toggleAll(s);
      expect(s.selectedValues, ['c']);
      final one = selectAll({'b', 'c', 'd'})..syncValues(['c']);
      toggleAll(one);
      expect(one.selectedValues, ['c', 'a']);
    });

    test('toggling all with nothing selectable changes nothing', () {
      final s = selectAll({'a', 'b', 'c', 'd'})..syncValues(['c']);
      s.open();
      final all = s.listRows.whereType<SelectAllOption>().firstOrNull;
      if (all != null) s.choose(all.value);
      expect(s.selectedValues, ['c']);
    });

    test('key lists are the same only in the same order', () {
      final c = list()..setValue(['a', 'b']);
      expect(c.matchesValue(['a', 'b']), isTrue);
      expect(c.matchesValue(['b', 'a']), isFalse);
      expect(c.matchesValue(['a']), isFalse);
    });
  });
}
