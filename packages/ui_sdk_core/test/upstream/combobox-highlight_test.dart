import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream combobox-highlight.test.ts cases.
void main() {
  List<SelectOption> rows(List<String> labels) => [
    for (final label in labels) SelectOption(label, label),
  ];

  test(
    'results that arrive while open take the highlight autoHighlight placed',
    () {
      final c = ComboboxController(rows(['Apple']), autoHighlight: true);
      c.edit('b');
      expect(c.active, isNull);
      c.replaceOptions(rows(['Banana', 'Blueberry']));
      expect(c.active, 'Banana');
    },
  );

  test(
    'a highlight the user moved back to the first match stays as results arrive',
    () {
      final c = ComboboxController(
        rows(['Banana', 'Blueberry']),
        autoHighlight: true,
      );
      c.edit('b');
      c.handleKey('ArrowDown');
      c.handleKey('ArrowUp');
      expect(c.active, 'Banana');
      c.replaceOptions(rows(['Bacon', 'Banana', 'Blueberry']));
      expect(c.active, 'Banana');
    },
  );

  test('turning autoHighlight on after typing highlights the best match', () {
    final c = ComboboxController(rows(['Apple', 'Banana', 'Blueberry']));
    c.edit('b');
    expect(c.active, isNull);
    c.autoHighlightMode = ComboboxAutoHighlight.whileTyping;
    expect(c.active, 'Banana');
  });

  test(
    'arrows still reach unchosen items once a multiple combobox is at maxSelected',
    () {
      final c = ComboboxController(
        rows(['Backlog', 'Todo', 'Done']),
        multiple: true,
        maxSelected: 2,
        initial: ['Backlog', 'Todo'],
      );
      c.handleKey('ArrowDown');
      expect(c.active, 'Backlog');
      c.handleKey('ArrowDown');
      c.handleKey('ArrowDown');
      expect(c.active, 'Done');
    },
  );

  test(
    'autoHighlight highlights the match for a controlled query once it arrives',
    () async {
      late ComboboxController c;
      c = ComboboxController(
        rows(['Apple', 'Banana', 'Blueberry']),
        autoHighlight: true,
        controlledQuery: '',
        onQueryChange: (change) =>
            scheduleMicrotask(() => c.syncQuery(change.value)),
      );
      c.edit('b');
      await Future<void>.delayed(Duration.zero);
      expect(c.active, 'Banana');
      c.edit('bl');
      await Future<void>.delayed(Duration.zero);
      expect(c.active, 'Blueberry');
    },
  );

  const statuses = ['Backlog', 'Todo', 'Done'];

  test(
    '"always" highlights the selected item when the list opens, and arrows move from it',
    () {
      final c = ComboboxController(
        rows(statuses),
        initial: ['Todo'],
        autoHighlightMode: ComboboxAutoHighlight.always,
      );
      c.handleKey('ArrowDown');
      expect(c.active, 'Todo');
      c.handleKey('ArrowDown');
      expect(c.active, 'Done');
    },
  );

  test('"always" highlights the first item when nothing is selected', () {
    final c = ComboboxController(
      rows(statuses),
      autoHighlightMode: ComboboxAutoHighlight.always,
    );
    c.handleKey('ArrowDown');
    expect(c.active, 'Backlog');
  });

  test(
    '"selected" highlights the selected item when the list opens, and arrows move from it',
    () {
      final c = ComboboxController(
        rows(statuses),
        initial: ['Todo'],
        autoHighlightMode: ComboboxAutoHighlight.selected,
      );
      c.show();
      expect(c.active, 'Todo');
      c.handleKey('ArrowDown');
      expect(c.active, 'Done');
    },
  );

  test('"selected" highlights nothing of its own when nothing is selected', () {
    final c = ComboboxController(
      rows(statuses),
      autoHighlightMode: ComboboxAutoHighlight.selected,
    );
    c.show();
    expect(c.active, isNull);
    c.dismiss(imperative: true);
    c.handleKey('ArrowDown');
    expect(c.active, 'Backlog');
  });

  test('items appended while open leave a highlight the user moved', () {
    final c = ComboboxController(
      rows(['Banana', 'Blueberry']),
      autoHighlight: true,
    );
    c.edit('b');
    c.handleKey('ArrowDown');
    expect(c.active, 'Blueberry');
    c.replaceOptions(rows(['Banana', 'Blueberry', 'Boysenberry']));
    expect(c.active, 'Blueberry');
  });

  test(
    "results that keep the first match's item still move the highlight to the new first match",
    () {
      final c = ComboboxController(
        rows(['Apple', 'Apricot']),
        autoHighlight: true,
      );
      c.edit('ap');
      expect(c.active, 'Apple');
      c.replaceOptions(rows(['Apex', 'Apple']));
      expect(c.active, 'Apex');
    },
  );
}
