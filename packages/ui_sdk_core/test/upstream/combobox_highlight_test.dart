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
    final c = ComboboxController(
      rows(['Apple', 'Banana', 'Blueberry']),
      autoHighlight: false,
    );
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

  test('highlights the first match while typing, so Enter chooses it', () {
    final c = ComboboxController(rows(statuses));
    c.edit('o');
    expect(c.active, 'Backlog');
    c.handleKey('Enter');
    expect(c.selected, ['Backlog']);
  });

  test(
    'emptying the text drops the highlight typing placed, so Enter chooses nothing',
    () {
      final c = ComboboxController(rows(statuses));
      c.edit('o');
      expect(c.active, 'Backlog');
      c.setQuery('');
      expect(c.active, isNull);
      c.handleKey('Enter');
      expect(c.selected, isEmpty);
    },
  );

  test(
    'an item whose label is the text wins over an earlier partial match',
    () {
      final c = ComboboxController(rows(['JavaScript', 'Java']));
      c.edit('java');
      expect(c.active, 'Java');
      c.handleKey('Enter');
      expect(c.selected, ['Java']);
    },
  );

  test('clearing drops the highlight typing placed', () {
    final c = ComboboxController(rows(statuses));
    c.edit('o');
    expect(c.active, 'Backlog');
    c.pressClear();
    expect(c.active, isNull);
    c.handleKey('Enter');
    expect(c.selected, isEmpty);
  });

  test(
    'with allowCustomValue, typing highlights nothing unless autoHighlight is set',
    () {
      final jobs = rows(['Engineering manager', 'Designer']);
      final c = ComboboxController(jobs, allowCustomValue: true);
      c.edit('Engineer');
      expect(c.active, isNull);
      c.handleKey('Enter');
      expect(c.selected, ['Engineer']);
      final auto = ComboboxController(
        jobs,
        allowCustomValue: true,
        autoHighlight: true,
      );
      auto.edit('Engineer');
      expect(auto.active, 'Engineering manager');
    },
  );

  test('the declarative options have the same defaults', () {
    ComboboxAutoHighlight mode({
      bool custom = false,
      ComboboxAutoHighlight? set,
    }) => SdkComboboxOptions.declarative(
      id: 'c',
      items: const [],
      allowCustomValue: custom,
      autoHighlight: set,
    ).autoHighlight;
    expect(mode(), ComboboxAutoHighlight.whileTyping);
    expect(mode(custom: true), ComboboxAutoHighlight.none);
    expect(
      mode(custom: true, set: ComboboxAutoHighlight.whileTyping),
      ComboboxAutoHighlight.whileTyping,
    );
  });

  test('autoHighlight: false highlights nothing while typing', () {
    final c = ComboboxController(rows(statuses), autoHighlight: false);
    c.edit('o');
    expect(c.active, isNull);
  });

  test('text set from code highlights nothing, so Enter chooses nothing', () {
    final c = ComboboxController(rows(statuses), initialOpen: true);
    c.setQuery('o');
    expect(c.active, isNull);
    c.handleKey('Enter');
    expect(c.selected, isEmpty);
  });

  test('text set from code drops the highlight typing placed', () {
    final c = ComboboxController(rows(statuses));
    c.edit('o');
    expect(c.active, 'Backlog');
    c.setQuery('d');
    expect(c.active, isNull);
  });

  test('"always" still highlights the first match of text set from code', () {
    final c = ComboboxController(
      rows(statuses),
      autoHighlightMode: ComboboxAutoHighlight.always,
      initialOpen: true,
    );
    c.setQuery('o');
    expect(c.active, 'Backlog');
  });

  test(
    'a controlled query replaced from code after typing highlights nothing',
    () async {
      late ComboboxController c;
      c = ComboboxController(
        rows(['Apple', 'Banana', 'Blueberry']),
        controlledQuery: '',
        onQueryChange: (change) =>
            scheduleMicrotask(() => c.syncQuery(change.value)),
      );
      c.edit('b');
      await Future<void>.delayed(Duration.zero);
      expect(c.active, 'Banana');
      c.syncQuery('app');
      expect(c.active, isNull);
      c.handleKey('Enter');
      expect(c.selected, isEmpty);
    },
  );

  test('a refused edit leaves the highlight of the text before it', () {
    var veto = false;
    final c = ComboboxController(
      rows(statuses),
      onQueryChange: (change) {
        if (veto) change.cancel();
      },
    );
    c.edit('o');
    veto = true;
    expect(c.edit('od'), false);
    c.replaceOptions(rows(['Open', ...statuses]));
    expect(c.active, 'Open');
  });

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

  // Filtering a long list costs milliseconds, and it runs on each keystroke.
  test('typing a letter filters the list once', () {
    var scored = 0;
    double score(SelectOption option, String query) {
      scored++;
      return option.label.toLowerCase().contains(query) ? 1 : 0;
    }

    final options = rows(['Backlog', 'Blocked', 'Banana', 'Apple']);
    for (final c in <SuggestionsController>[
      ComboboxController(options, score: score),
      AutocompleteController(options, score: score),
    ]) {
      for (final (text, first) in [
        ('b', 'Backlog'),
        ('bl', 'Blocked'),
        ('b', 'Backlog'),
      ]) {
        scored = 0;
        c.edit(text);
        expect(scored, options.length, reason: '${c.runtimeType} "$text"');
        expect(c.active, first);
      }
    }
  });
}
