import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

const items = [
  SelectOption('a', 'Alpha'),
  SelectOption('b', 'Albatross', disabled: true),
  SelectOption('c', 'Charlie'),
];
void main() {
  test('controlled autocomplete submits the choice before owner sync', () {
    final submits = <String>[];
    final c = AutocompleteController(
      items,
      controlledValue: 'Al',
      submitOnSelect: true,
      autoHighlight: true,
      onSubmit: submits.add,
    );
    c.edit('Al');
    c.choose('a');
    expect(c.query, 'Al');
    c.syncValue('Ch');
    c.edit('Ch');
    c.handleKey('Enter');
    expect(submits, ['Alpha', 'Charlie']);
  });

  for (final controlled in [false, true]) {
    test(
      'reopening a single combobox restores all async options (controlled=$controlled)',
      () async {
        const cities = [
          SelectOption('rome', 'Rome'),
          SelectOption('milan', 'Milan'),
        ];
        final source = AsyncOptions<SelectOption>(
          (query, _) =>
              OptionsPage(cities.where((o) => o.label.startsWith(query))),
          debounce: Duration.zero,
        );
        final c = ComboboxController(
          const [],
          controlledQuery: controlled ? 'Ro' : null,
        )..bindSource(source);
        addTearDown(c.dispose);
        c.edit('Ro');
        await Future<void>.delayed(Duration.zero);
        expect(c.visible, [cities.first]);
        expect(c.choose('rome'), isTrue);
        if (controlled) c.syncQuery('Rome');
        expect(source.query, isEmpty);
        await Future<void>.delayed(Duration.zero);
        c.show();
        expect(c.query, 'Rome');
        expect(c.visible, cities);
      },
    );
  }

  test(
    'dismiss attempts, accepted closes and reverted text carry the cause',
    () {
      final attempts = <SuggestionReason>[];
      final fixed = ComboboxController(
        items,
        dismissible: false,
        onDismissAttempt: attempts.add,
      )..show();
      fixed.dismiss(escape: true);
      fixed.dismiss(reason: SuggestionReason.outsidePress);
      fixed.handleKey('Tab');
      fixed.dismiss(reason: SuggestionReason.swipe);
      expect(fixed.isOpen, true);
      // Tab leaving is refused silently, as upstream's dismissal rule does.
      expect(attempts, [
        SuggestionReason.escapeKey,
        SuggestionReason.outsidePress,
        SuggestionReason.swipe,
      ]);
      final changes = <SuggestionReason>[];
      final c = ComboboxController(
        items,
        initial: ['a'],
        onQueryChange: (event) => changes.add(event.reason),
        onOpenChange: (event) {
          if (!event.value) changes.add(event.reason);
        },
      )..edit('Other');
      changes.clear();
      c.dismiss(reason: SuggestionReason.focusOut);
      expect(changes, [SuggestionReason.focusOut, SuggestionReason.focusOut]);
      expect(c.query, 'Alpha');
    },
  );

  test(
    'create rows use trimmed text, preserve exact matches and wait for IME commit',
    () {
      final called = <String>[];
      final c = ComboboxController(
        const [SelectOption('__create__', 'Café')],
        multiple: true,
        createMinLength: 2,
        onCreate: called.add,
        autoHighlight: true,
      );
      c.edit(' a ');
      expect(c.createOption, isNull);
      c.edit(' CAFE ');
      expect(c.createOption, isNull);
      c.handleKey('Enter');
      expect(c.selected, ['__create__']);
      c.edit(' XY ', composing: true);
      expect(c.createOption, isNull);
      c.endComposition(' XY ');
      final row = c.createOption!;
      expect(row.value, isNot('__create__'));
      expect(row.label, 'Create “XY”');
      expect(c.active, row.value);
      expect(c.visible, isEmpty);
      c.handleKey('Enter');
      expect(called, ['XY']);
      expect(c.query, '');
      expect(c.selected, ['__create__']);
      expect(c.isOpen, true);
    },
  );

  test(
    'pending creation preserves newer edits and allows retry after failure',
    () async {
      var save = Completer<void>();
      final called = <String>[];
      final c = ComboboxController(
        const [],
        multiple: true,
        onCreate: (text) {
          called.add(text);
          return save.future;
        },
      )..edit('One');
      expect(c.create(), true);
      expect(c.createOption!.pending, true);
      expect(c.create(), false);
      c.edit('Two');
      save.complete();
      await Future<void>.delayed(Duration.zero);
      expect(c.query, 'Two');
      expect(c.createPending, false);
      save = Completer<void>();
      c.handleKey('Enter');
      final error = StateError('unavailable');
      save.completeError(error);
      await Future<void>.delayed(Duration.zero);
      expect(c.createOption!.error, same(error));
      expect(c.query, 'Two');
      save = Completer<void>();
      c.handleKey('Enter');
      expect(c.createError, isNull);
      save.complete();
      await Future<void>.delayed(Duration.zero);
      expect(called, ['One', 'Two', 'Two']);
      expect(c.query, '');
      c.dispose();
    },
  );

  for (final controlled in [true, false]) {
    test(
      'single create completion respects the popup session (controlled=$controlled)',
      () async {
        var save = Completer<void>();
        late ComboboxController c;
        c = ComboboxController(
          const [],
          controlledOpen: controlled ? false : null,
          onOpenChange: (event) {
            if (controlled) c.syncOpen(event.value);
          },
          onCreate: (_) => save.future,
        );
        c.edit('One');
        c.handleKey('Enter');
        c.dismiss();
        c.show();
        save.complete();
        await Future<void>.delayed(Duration.zero);
        expect(c.isOpen, true);
        save = Completer<void>();
        c.edit('Two');
        c.handleKey('Enter');
        save.complete();
        await Future<void>.delayed(Duration.zero);
        expect(c.isOpen, false);
        expect(c.query, '');
        c.dispose();
      },
    );
  }

  test('automatic highlights prefer results while arrows reach select-all', () {
    final c = ComboboxController(
      items,
      multiple: true,
      selectAllLabel: 'All',
      autoHighlightMode: ComboboxAutoHighlight.always,
    )..show();
    expect(c.active, 'a');
    c.edit('Al');
    expect(c.active, 'a');
    c.move(-1);
    expect(c.active, (c.listRows.first as SelectAllOption).value);
  });
  test('bulk choices respect limits, owner veto and the current search', () {
    var veto = true;
    final c = ComboboxController(
      const [
        SelectOption('a', 'Apple'),
        SelectOption('b', 'Banana', group: 'Fruit'),
        SelectOption('c', 'Orange', group: 'Fruit'),
        SelectOption('d', 'Mango', group: 'Fruit', disabled: true),
      ],
      initial: ['a'],
      multiple: true,
      maxSelected: 3,
      autoHighlight: false,
      selectAllLabel: 'All',
      groupSelectAllLabel: (name) => 'All in $name',
      onChange: (event) {
        expect(event.reason, ListboxReason.itemPress);
        if (veto) event.cancel();
      },
    )..edit('an');
    SelectAllOption all() => c.listRows.first as SelectAllOption;
    c.move(1);
    expect(c.active, all().value);
    c.handleKey('Enter');
    expect(c.selected, ['a']);
    veto = false;
    c.handleKey('Enter');
    expect(c.selected, ['a', 'b', 'c']);
    expect(c.query, 'an');
    expect(c.isOpen, true);
    expect(all().checked, true);
    c.handleKey('Enter');
    expect(c.selected, ['a']);
    c.replaceOptions([...c.options, const SelectOption('x', 'Tangerine')]);
    expect(all().disabled, true);
    expect(c.choose(all().value), false);
    c.setQuery('apple');
    expect(all().checked, true);
    c.choose(all().value);
    expect(c.selected, isEmpty);
  });

  test(
    'chip overflow reserves the editor and only reserves the label if needed',
    () {
      int count(double width, List<double?> chips) => comboboxChipsThatFit(
        available: width,
        widths: chips,
        gap: 5,
        reserve: 30,
        overflow: 20,
      );
      expect(count(120, [25, 25, 25]), 3);
      expect(count(119, [25, 25, 25]), 2);
      expect(count(114, [25, 25, 25]), 1);
      expect(count(84, [25, 25]), 0);
      expect(count(90, [25, 25]), 2);
      expect(count(0, []), 0);
      expect(count(100, [25, null, 25]), 2);
      expect(count(50, [25, null]), 0);
    },
  );
  test(
    'arrow navigation skips collapsed chips while editor Backspace removes the last selection',
    () {
      final c = ComboboxController(
        [
          for (final key in ['a', 'b', 'c']) SelectOption(key, key),
        ],
        multiple: true,
        initial: ['a', 'b', 'c'],
      );
      expect(
        c.chipFromEditor(
          'ArrowLeft',
          rtl: false,
          atStart: true,
          visibleCount: 2,
        ),
        'b',
      );
      expect(
        c.chipFromEditor(
          'ArrowLeft',
          rtl: false,
          atStart: true,
          visibleCount: 0,
        ),
        isNull,
      );
      final targets = <String?>[];
      c.handleChipKey(
        'b',
        'ArrowRight',
        rtl: false,
        visibleCount: 2,
        focus: targets.add,
      );
      expect(targets, [null]);
      expect(
        c.handleChipKey(
          'c',
          'Delete',
          rtl: false,
          visibleCount: 2,
          focus: targets.add,
        ),
        false,
      );
      c.handleKey('Backspace');
      expect(c.selected, ['a', 'b']);
    },
  );

  test('combobox value describes all selected labels in commitment order', () {
    final c = ComboboxController(items, multiple: true, initial: ['c', 'a']);
    final value = c.describeValue(
      maxLabels: 1,
      getMoreLabel: (n) => '+$n',
      formatList: (labels) => labels.join(' / '),
    );
    expect(value.value, ['c', 'a']);
    expect(value.labels, ['Charlie', 'Alpha']);
    expect(value.label, 'Charlie / +1');
    expect(() => value.labels.add('extra'), throwsUnsupportedError);
    c.replaceOptions([const SelectOption('c', 'Charleston')]);
    expect(c.describeValue().label, 'Charleston, Alpha');
    c.edit('pending');
    expect(c.describeValue().value, ['c', 'a']);
    final single = ComboboxController(items, initial: ['a']);
    expect(single.describeValue().value, 'a');
    single.clear();
    expect(single.describeValue().value, isNull);
    expect(single.describeValue().label, '');
  });

  test(
    'an arrow opening autocomplete places a highlight without filling the editor',
    () {
      const rows = [
        SelectOption('off', 'Bran', disabled: true),
        SelectOption('br', 'Bravo'),
        SelectOption('bi', 'Brisk'),
      ];
      for (final held in [false, true]) {
        for (final key in ['ArrowDown', 'ArrowUp']) {
          final changes = <String>[];
          final c = AutocompleteController(
            rows,
            initial: 'Br',
            inlineComplete: true,
            controlledOpen: held ? false : null,
            onQueryChange: (event) => changes.add(event.value),
          );
          c.handleKey(key);
          if (held) {
            expect(c.active, isNull);
            c.syncOpen(true);
          }
          expect(c.active, key == 'ArrowDown' ? 'br' : 'bi');
          expect(c.query, 'Br');
          expect(changes, isEmpty);
          c.handleKey(key);
          expect(c.query, key == 'ArrowDown' ? 'Brisk' : 'Bravo');
          expect(c.completionStart, 2);
          expect(changes, [c.query]);
        }
      }
      final automatic = AutocompleteController(rows, initial: 'Br');
      automatic.handleKey('ArrowDown');
      expect(automatic.active, 'br');
      final manual = AutocompleteController(
        rows,
        initial: 'Br',
        autoHighlight: false,
      );
      manual.handleKey('ArrowDown');
      expect(manual.active, isNull);
      manual.handleKey('ArrowDown');
      expect(manual.active, 'br');
    },
  );

  test(
    'autocomplete reopens on the typed query, including a provisional inline suffix',
    () {
      const rows = [
        SelectOption('br', 'Bravo'),
        SelectOption('ba', 'Banana'),
        SelectOption('bi', 'Brisk'),
      ];
      final c = AutocompleteController(
        rows,
        initial: 'Br',
        emptyItems: [rows[1]],
        inlineComplete: true,
      );
      c.show();
      expect(c.visible, [rows[0], rows[2]]);
      c.edit('b', insertionAtEnd: true);
      expect(c.query, 'bravo');
      expect(c.filterQuery, 'b');
      c.dismiss();
      expect(c.filterQuery, 'b');
      c.show();
      expect(c.visible, rows);
      expect(c.completionStart, 1);
      c.handleKey('Escape');
      expect(c.query, 'b');
      c.show();
      c.choose('bi');
      expect(c.query, 'Brisk');
      c.show();
      expect(c.visible, [rows[2]]);
      c.clear();
      expect(c.visible, [rows[1]]);
    },
  );

  test(
    'opening a controlled autocomplete fetches its displayed search only once',
    () async {
      final requests = <String>[];
      final source = AsyncOptions<SelectOption>((query, _) {
        requests.add(query);
        return OptionsPage(items);
      }, debounce: Duration.zero);
      final c = AutocompleteController(
        items,
        controlledValue: 'Al',
        controlledOpen: false,
      )..bindSource(source);
      c.syncOpen(true);
      await Future<void>.delayed(Duration.zero);
      expect(requests, ['Al']);
      c.syncOpen(false);
      c.syncOpen(true);
      expect(c.filterQuery, 'Al');
      c.syncValue('Ch');
      await Future<void>.delayed(Duration.zero);
      c.syncOpen(false);
      c.syncOpen(true);
      await Future<void>.delayed(Duration.zero);
      expect(requests, ['Al', 'Ch']);
      expect(c.visible, [items.last]);
      c.dispose();
    },
  );

  test(
    'recent suggestions change independently of the search data and committed values',
    () {
      const recent = SelectOption('recent', 'Last choice', group: 'Recent');
      const other = SelectOption('other', 'Newest choice', group: 'Recent');
      for (final c in <SuggestionsController>[
        ComboboxController(
          items,
          emptyItems: [recent],
          autoHighlightMode: ComboboxAutoHighlight.selected,
        ),
        AutocompleteController(items, emptyItems: [recent]),
      ]) {
        c.show();
        c.highlight('recent');
        c.replaceEmptyOptions([other, recent]);
        expect(c.visible, [other, recent]);
        expect(c.active, 'recent');
        expect(
          () => c.replaceEmptyOptions([other, other]),
          throwsArgumentError,
        );
        expect(c.visible, [other, recent]);
        c.edit('Ch');
        c.replaceEmptyOptions([other]);
        expect(c.visible, [items.last]);
        if (c is AutocompleteController) c.edit('');
        c.dismiss();
        c.show();
        expect(c.visible, [other]);
        expect(c.active, isNull);
        c.replaceOptions([items.first]);
        expect(c.visible, [other]);
        c.replaceEmptyOptions([]);
        expect(c.visible, isEmpty);
        c.replaceEmptyOptions(null);
        expect(c.visible, [items.first]);
      }
      // A chosen recent value keeps its label in the input, which shows the
      // search data rather than the empty list.
      final chosen = ComboboxController(
        items,
        emptyItems: [recent],
        initial: ['recent'],
      )..show();
      expect(chosen.query, 'Last choice');
      expect(chosen.visible, items);
      expect(chosen.selectedOptions, [recent]);
      chosen.dismiss();
      expect(chosen.query, 'Last choice');
    },
  );

  test(
    'imperative highlights respect visible enabled rows and preserve editor text',
    () {
      for (final c in <SuggestionsController>[
        ComboboxController(items),
        AutocompleteController(items, inlineComplete: true),
      ]) {
        expect(c.highlight('a'), false);
        c.edit('Al');
        c.highlight(null);
        expect(c.highlight('b'), false);
        expect(c.highlight('c'), false);
        expect(c.highlight('unknown'), false);
        expect(c.highlight('a'), true);
        expect(c.query, 'Al');
        expect(c.highlight('a'), false);
        expect(c.highlight(null), true);
        expect(c.highlight(null), false);
        expect(c.active, isNull);
      }
    },
  );
  test('chip removal reports retained labels only for accepted removals', () {
    var veto = true;
    final labels = <String>[];
    final c = ComboboxController(
      items,
      multiple: true,
      initial: ['a', 'c'],
      onChange: (event) {
        if (veto) event.cancel();
      },
    );
    c.addChipRemovalListener(labels.add);
    c.replaceOptions([]);
    c.handleKey('Backspace');
    expect(labels, isEmpty);
    veto = false;
    c.handleKey('Backspace');
    expect(labels, ['Charlie']);
    c.remove('missing');
    c.pressClear();
    expect(labels, ['Charlie']);
    c.reset();
    c.removeChipRemovalListener(labels.add);
    c.remove('a');
    expect(labels, ['Charlie']);
  });
  test(
    'combobox opens at the configured highlight and subsequent arrows move from there',
    () {
      const rows = [SelectOption('off', 'Disabled', disabled: true), ...items];
      for (final mode in ComboboxAutoHighlight.values) {
        for (final hasSelection in [false, true]) {
          final selected = hasSelection ? ['c'] : <String>[];
          final initial = switch (mode) {
            ComboboxAutoHighlight.always => hasSelection ? 'c' : 'a',
            ComboboxAutoHighlight.selected when hasSelection => 'c',
            _ => null,
          };
          final c = ComboboxController(
            rows,
            initial: selected,
            autoHighlightMode: mode,
          );
          c.show();
          expect(c.active, initial);
          c.dismiss();
          c.handleKey('ArrowDown');
          expect(c.active, initial ?? 'a');
          c.handleKey('ArrowDown');
          expect(c.active, (initial ?? 'a') == 'c' ? 'a' : 'c');
          c.dismiss();
          c.pressTrigger(highlightLast: true);
          expect(c.active, initial ?? 'c');
          expect(c.selected, selected);
          expect(
            ComboboxController(
              rows,
              initial: selected,
              initialOpen: true,
              autoHighlightMode: mode,
            ).active,
            initial,
          );
        }
      }
    },
  );

  test(
    'automatic highlight follows reordered results until the user moves it',
    () {
      const a = SelectOption('a', 'Alpha'),
          b = SelectOption('b', 'Albatross'),
          c = SelectOption('c', 'Alpine');
      final model = ComboboxController([a, b, c], autoHighlight: true)
        ..edit('Al');
      expect(model.active, 'a');
      model.replaceOptions([b, a, c]);
      expect(model.active, 'b');
      model.handleKey('ArrowDown');
      expect(model.active, 'a');
      model.replaceOptions([c, b, a]);
      expect(model.active, 'a');
      model.replaceOptions([c, b]);
      expect(model.active, 'c');
      model.hover('b');
      model.replaceOptions([a, c, b]);
      expect(model.active, 'b');
    },
  );

  test(
    'mode changes, async results and controlled opens respect the current session',
    () async {
      const rows = [SelectOption('off', 'Disabled', disabled: true), ...items];
      var result = rows;
      final source = AsyncOptions<SelectOption>((_, _) => OptionsPage(result));
      final c = ComboboxController(rows, controlledOpen: false, initial: ['c'])
        ..bindSource(source);
      c.autoHighlightMode = ComboboxAutoHighlight.selected;
      c.pressTrigger(highlightLast: false);
      expect(c.active, isNull);
      c.syncOpen(true);
      expect(c.active, isNull);
      await source.reload();
      expect(c.active, 'c');
      c.hover('a');
      c.autoHighlightMode = ComboboxAutoHighlight.always;
      result = rows.reversed.toList();
      await source.reload();
      expect(c.active, 'a');
      result = [items.last];
      await source.reload();
      expect(c.active, 'c');
      c.syncOpen(false);
      await source.reload();
      expect(c.active, isNull);
      c.dispose();
    },
  );

  test(
    'retained multi-select queries reuse their loaded page after reopening',
    () async {
      for (final keep in [true, false]) {
        final requests = <String>[];
        final source = AsyncOptions<SelectOption>((text, _) {
          requests.add(text);
          return OptionsPage(items);
        }, debounce: Duration.zero);
        final c = ComboboxController(items, multiple: true, keepQuery: keep)
          ..bindSource(source);
        c.edit('Ch');
        await Future<void>.delayed(Duration.zero);
        c.choose('c');
        c.dismiss();
        c.show();
        await Future<void>.delayed(Duration.zero);
        expect(requests, keep ? ['Ch'] : ['Ch', '']);
        expect(source.query, c.filterQuery);
        c.dispose();
      }
    },
  );
  test(
    'multiple combobox retains its query and matching rows across a close',
    () {
      for (final keep in [false, true]) {
        final c = ComboboxController(items, multiple: true, keepQuery: keep);
        c.edit('Al');
        c.choose('a');
        expect(c.query, keep ? 'Al' : '');
        c.edit('Ch');
        c.dismiss();
        expect(c.query, keep ? 'Ch' : '');
        c.pressTrigger(highlightLast: false);
        expect(
          c.visible.map((row) => row.value),
          keep ? ['c'] : ['a', 'b', 'c'],
        );
        expect(c.active, keep ? 'c' : 'a');
        c.handleKey('Escape');
        c.show();
        expect(c.filterQuery, keep ? 'Ch' : '');
        c.reset();
        expect(c.query, isEmpty);
        expect(c.filterQuery, isEmpty);
      }
    },
  );

  test(
    'a controlled multiple query remains the filter until its owner clears it',
    () {
      final changes = <String>[];
      final c = ComboboxController(
        items,
        multiple: true,
        controlledQuery: 'Ch',
        onQueryChange: (event) => changes.add(event.value),
      );
      c.show();
      expect(c.visible.single.value, 'c');
      c.dismiss();
      expect(changes, ['']);
      c.show();
      expect(c.visible.single.value, 'c');
      c.syncQuery('');
      expect(c.visible, items);
    },
  );
  test(
    'deleting a single label clears its value and only Escape restores it',
    () {
      final changes = <ListboxReason>[];
      final c = ComboboxController(
        items,
        initial: ['a'],
        onChange: (event) => changes.add(event.reason),
      );
      c.edit('');
      expect(c.selected, isEmpty);
      expect(c.isOpen, true);
      c.replaceOptions([items.last]);
      c.handleKey('Escape');
      expect(c.selected, ['a']);
      expect(c.query, 'Alpha');
      expect(changes, [ListboxReason.inputChange, ListboxReason.escapeKey]);
      c.edit('');
      c.dismiss();
      expect(c.selected, isEmpty);
      expect(c.query, '');
      c.show();
      c.handleKey('Escape');
      expect(c.selected, isEmpty);
    },
  );

  test('controlled close restores a deleted value only on accepted Escape', () {
    var veto = true;
    late ComboboxController c;
    c = ComboboxController(
      items,
      initial: ['a'],
      controlled: true,
      controlledOpen: true,
      onChange: (event) => c.syncValue(event.value),
      onOpenChange: (event) {
        expect(event.reason, SuggestionReason.escapeKey);
        if (veto) event.cancel();
      },
    );
    c.edit('');
    c.handleKey('Escape');
    expect(c.isOpen, true);
    expect(c.selected, isEmpty);
    veto = false;
    c.handleKey('Escape');
    expect(c.selected, isEmpty);
    c.syncOpen(false);
    expect(c.query, 'Alpha');
    expect(c.selected, ['a']);
  });

  test(
    'an explicit clear, a replacement value, and multiple selections survive Escape',
    () {
      final c = ComboboxController(items, initial: ['a']);
      c.edit('');
      c.pressClear();
      c.handleKey('Escape');
      expect(c.selected, isEmpty);
      c.setValue(['a']);
      c.edit('');
      c.setValue(['c']);
      c.handleKey('Escape');
      expect(c.selected, ['c']);
      final multiple = ComboboxController(
        items,
        initial: ['a', 'c'],
        multiple: true,
      );
      multiple.edit('a');
      multiple.edit('');
      multiple.handleKey('Escape');
      expect(multiple.selected, ['a', 'c']);
    },
  );
  test('clear press respects independent selection and query vetoes', () {
    var refuseSelection = true, refuseQuery = true;
    final values = <ListboxReason>[];
    final queries = <SuggestionReason>[];
    final c = ComboboxController(
      items,
      initial: ['a'],
      onChange: (event) {
        values.add(event.reason);
        if (refuseSelection) event.cancel();
      },
      onQueryChange: (event) {
        queries.add(event.reason);
        if (refuseQuery) event.cancel();
      },
    );
    expect(c.pressClear(), false);
    expect(c.selected, ['a']);
    expect(c.query, 'Alpha');
    expect(queries, isEmpty);
    refuseSelection = false;
    expect(c.pressClear(), true);
    expect(c.selected, isEmpty);
    expect(c.query, 'Alpha');
    refuseQuery = false;
    expect(c.pressClear(), true);
    expect(c.query, isEmpty);
    expect(values, List.filled(2, ListboxReason.clearPress));
    expect(queries, List.filled(2, SuggestionReason.clearPress));
  });
  test(
    'trigger opening waits for its owner and skips disabled edge options',
    () {
      final reasons = <SuggestionReason>[];
      var veto = true;
      final c = ComboboxController(
        const [SelectOption('off', 'Disabled', disabled: true), ...items],
        controlledOpen: false,
        dismissible: false,
        onOpenChange: (event) {
          reasons.add(event.reason);
          if (veto) event.cancel();
        },
      );
      c.pressTrigger(highlightLast: true);
      expect(c.isOpen, false);
      c.syncOpen(true);
      expect(c.active, isNull);
      c.syncOpen(false);
      veto = false;
      c.pressTrigger(highlightLast: false);
      expect(c.active, isNull);
      c.syncOpen(true);
      expect(c.active, 'a');
      c.pressTrigger();
      expect(c.isOpen, true);
      c.syncOpen(false);
      expect(c.active, isNull);
      expect(reasons, List.filled(3, SuggestionReason.triggerPress));
    },
  );
  test(
    'query callbacks report composition while options and highlight retain the committed filter',
    () {
      const rows = [SelectOption('ja', '東京'), SelectOption('en', 'London')];
      for (final controlled in [false, true]) {
        final changes = <(String, bool)>[];
        late SelectController select;
        select = SelectController(
          rows,
          controlledQuery: controlled ? '' : null,
          onQueryChange: (event) {
            changes.add((event.value, event.composing));
            if (controlled) select.syncQuery(event.value);
          },
        )..open();
        void verify(
          String Function() query,
          List<SelectOption> Function() visible,
          String? Function() active,
          void Function(String, bool) edit,
        ) {
          changes.clear();
          edit('Lon', false);
          expect(active(), 'en');
          edit('と', true);
          edit('東京', true);
          expect(query(), '東京');
          expect(visible().single.value, 'en');
          expect(active(), 'en');
          edit('東京', false);
          expect(visible().single.value, 'ja');
          expect(active(), 'ja');
          edit('東京', false);
          expect(changes, [
            ('Lon', false),
            ('と', true),
            ('東京', true),
            ('東京', false),
          ]);
        }

        verify(
          () => select.query,
          () => select.visible,
          () => select.active,
          (s, held) => select.setQuery(s, composing: held),
        );
        for (final autocomplete in [true, false]) {
          late SuggestionsController model;
          void change(QueryChange<SuggestionReason> event) {
            changes.add((event.value, event.composing));
            if (controlled) model.syncQuery(event.value);
          }

          model = autocomplete
              ? AutocompleteController(
                  rows,
                  controlledValue: controlled ? '' : null,
                  autoHighlight: true,
                  onQueryChange: change,
                )
              : ComboboxController(
                  rows,
                  controlledQuery: controlled ? '' : null,
                  autoHighlight: true,
                  onQueryChange: change,
                );
          verify(
            () => model.query,
            () => model.visible,
            () => model.active,
            (s, held) => model.edit(s, composing: held),
          );
        }
      }
      expect(deferListComposition('とう', android: false), true);
      for (final text in ['ㄱ', 'ᄀ', '가']) {
        expect(deferListComposition(text, android: false), false);
      }
      expect(deferListComposition('word', android: true), false);
    },
  );

  test(
    'inline edits retain the typed prefix for search and select the suffix',
    () {
      final c = AutocompleteController(const [
        SelectOption('x', 'X café'),
        SelectOption('off', 'Cannot', disabled: true),
        SelectOption('c', 'Café'),
        SelectOption('ca', 'Camera'),
      ], inlineComplete: true);
      c.edit('ca', insertionAtEnd: true);
      expect(c.query, 'café');
      expect(c.formValue, 'café');
      expect(c.completionStart, 2);
      expect(c.active, 'c');
      expect(c.visible.map((o) => o.value), ['x', 'off', 'c', 'ca']);
      c.handleKey('ArrowDown');
      expect(c.query, 'Camera');
      expect(c.completionStart, 2);
      c.handleKey('End', shift: true);
      c.handleKey('Escape');
      expect(c.query, 'ca');
      expect(c.completionStart, null);
      c.edit('ca', insertionAtEnd: true);
      expect(c.handleKey('ArrowRight'), false);
      c.handleKey('Escape');
      expect(c.query, 'café');
      c.edit('ca', composing: true, insertionAtEnd: true);
      expect(c.query, 'ca');
      c.edit('c', insertionAtEnd: false);
      expect(c.query, 'c');
      c.edit('ca', insertionAtEnd: true);
      c.dismiss();
      expect(c.query, 'café');
    },
  );

  test('an inline completion follows controlled acceptance and veto', () {
    late AutocompleteController c;
    var veto = true;
    c = AutocompleteController(
      const [SelectOption('id', 'Bravo')],
      controlledValue: '',
      inlineComplete: true,
      onQueryChange: (event) {
        c.syncValue(event.value);
        if (veto) event.cancel();
      },
    );
    expect(c.edit('br', insertionAtEnd: true), false);
    expect(c.query, '');
    expect(c.isOpen, false);
    veto = false;
    c.edit('br', insertionAtEnd: true);
    expect(c.query, 'bravo');
    expect(c.completionStart, 2);
    c.syncValue('owner');
    expect(c.completionStart, null);
    expect(c.visible, isEmpty);
  });

  test(
    'chip order survives source replacement and determines Backspace and form values',
    () {
      const rows = [
        SelectOption('a', 'Alpha'),
        SelectOption('b', 'Beta'),
        SelectOption('c', 'Gamma'),
      ];
      final combo = ComboboxController(rows, multiple: true);
      for (final key in ['c', 'a', 'b']) {
        combo.choose(key);
      }
      expect(combo.formValue, ['c', 'a', 'b']);
      combo.replaceOptions([rows[1], rows[2]]);
      expect(combo.selectedOptions.map((item) => item.label), [
        'Gamma',
        'Alpha',
        'Beta',
      ]);
      combo.handleKey('Backspace');
      expect(combo.selected, ['c', 'a']);
      expect(combo.applyValue(['a', 'c']), true);
      expect(combo.selectedOptions.map((item) => item.value), ['a', 'c']);
      final owned = ComboboxController(
        rows,
        multiple: true,
        controlled: true,
        initial: ['b', 'a'],
      );
      owned.syncValue(['a', 'b']);
      expect(owned.selected, ['a', 'b']);
      expect(owned.applyValue(['b', 'a']), false);
    },
  );

  test(
    'Enter prefers an exact label and commits custom chips with the popup held closed',
    () {
      const rows = [
        SelectOption('coffee', 'Café'),
        SelectOption('locked', 'Unavailable', disabled: true),
      ];
      for (final allowCustom in [true, false]) {
        final combo = ComboboxController(rows, allowCustomValue: allowCustom)
          ..edit(' cafe ');
        expect(combo.active, allowCustom ? isNull : 'coffee');
        expect(combo.handleKey('Enter'), true);
        expect(combo.selected, ['coffee']);
        expect(combo.query, 'Café');
        combo.edit('Unavailable');
        expect(combo.handleKey('Enter'), true);
        expect(combo.selected, ['coffee']);
        expect(combo.isOpen, true);
      }
      final chips = ComboboxController(
        rows,
        multiple: true,
        controlledOpen: false,
        allowCustomValue: true,
        autoHighlight: true,
      );
      chips.edit('caf');
      expect(chips.isOpen, false);
      expect(chips.handleKey('Enter'), true);
      expect(chips.selected, ['caf']);
      chips.edit('cafe');
      expect(chips.handleKey('Enter'), true);
      expect(chips.selected, ['caf', 'coffee']);
      expect(chips.query, '');
      expect(chips.isOpen, false);
    },
  );

  test('suggestion editor page and boundary keys act on an open list', () {
    final rows = [
      for (var i = 0; i < 15; i++)
        SelectOption('$i', 'Choice $i', disabled: i == 2),
    ];
    for (final model in [
      ComboboxController(rows),
      AutocompleteController(rows),
    ]) {
      expect(model.handleKey('PageDown'), false);
      expect(model.handleKey('ArrowDown', meta: true), false);
      expect(model.isOpen, false);
      model.handleKey('n', control: true, apple: true);
      expect(model.active, '0');
      model.handleKey('PageDown');
      expect(model.active, '11');
      model.handleKey('PageDown');
      expect(model.active, '14');
      model.handleKey('PageUp');
      expect(model.active, '4');
      model.handleKey('ArrowUp', meta: true);
      expect(model.active, '0');
      model.handleKey('p', apple: true, control: true);
      expect(model.active, '14');
      model.handleKey('ArrowUp', alt: true);
      expect(model.isOpen, false);
    }
  });

  test('scored popups navigate grouped results in the order shown', () {
    const options = [
      SelectOption('a', 'A', group: 'First'),
      SelectOption('b', 'B'),
      SelectOption('c', 'C', group: 'Other'),
      SelectOption('d', 'D', group: 'Other'),
      SelectOption('e', 'E'),
      SelectOption('f', 'F', group: 'Gone'),
    ];
    double score(SelectOption item, String query) {
      expect(query, ' Score ');
      return switch (item.value) {
        'd' => 4,
        'b' || 'c' => 1,
        'a' || 'e' => 3,
        _ => 0,
      };
    }

    const expected = ['d', 'c', 'a', 'e', 'b'];
    final select = SelectController(options, score: score)..open();
    select.setQuery(' Score ');
    expect(select.visible.map((row) => row.value), expected);
    expect(select.active, 'd');
    select.step(1);
    expect(select.active, 'c');
    for (final model in [
      ComboboxController(
        options,
        score: score,
        initialOpen: true,
        autoHighlight: true,
      ),
      AutocompleteController(
        options,
        score: score,
        initialOpen: true,
        autoHighlight: true,
      ),
    ]) {
      model.edit(' Score ');
      expect(model.visible.map((row) => row.value), expected);
      expect(model.active, 'd');
      model.handleKey('ArrowDown');
      expect(model.active, 'c');
    }
  });

  test(
    'select and suggestions search option keywords without replacing their labels',
    () {
      final catalog = SelectCollection<String>(
        ['Shop', 'Café', 'Stop'],
        itemToValue: (text) => text.toLowerCase(),
        itemToLabel: (text) => text,
        itemToKeywords: (text) => text == 'Shop' ? ['Café'] : [],
      );
      final select = SelectController(
        catalog.options,
        emptyItems: [catalog.options.last],
      )..open();
      select.setQuery(' afe ');
      expect(select.visible.map((row) => row.label), ['Shop', 'Café']);
      select.setQuery('  ');
      expect(select.visible.single.label, 'Stop');
      for (final make in [
        (SuggestionFilter filter) =>
            ComboboxController(catalog.options, filter: filter),
        (SuggestionFilter filter) =>
            AutocompleteController(catalog.options, filter: filter),
      ]) {
        for (final filter in [
          SuggestionFilter.contains,
          SuggestionFilter.startsWith,
          SuggestionFilter.fuzzy,
        ]) {
          final model = make(filter);
          model.setQuery('  cafe  ');
          expect(
            model.visible.map((row) => row.label),
            filter == SuggestionFilter.fuzzy
                ? ['Café', 'Shop']
                : ['Shop', 'Café'],
          );
          model.setQuery('afe');
          expect(
            model.visible.length,
            filter == SuggestionFilter.startsWith ? 0 : 2,
          );
          model.dispose();
        }
      }
    },
  );

  test(
    'large suggestion lists report a count while queries page through every known option',
    () {
      final options = [
        for (var i = 0; i < 10; i++) SelectOption('id$i', 'Item $i'),
      ];
      const recent = [SelectOption('recent', 'Recent item')];
      for (final model in [
        ComboboxController(options, emptyItems: recent),
        AutocompleteController(options, emptyItems: recent),
      ]) {
        final registry = ObservationRegistry();
        final binding = ValueObservationBinding<Object?>();
        model.bindObservation(binding, registry, label: 'Choices');
        final page = registry.snapshot().single;
        expect(page.items, isEmpty);
        expect(page.moreItems, 11);
        expect(
          registry
              .query(within: 'Choices', from: 9)
              .single
              .items
              .map((row) => row.value),
          ['id8', 'id9'],
        );
        model.replaceOptions(options.take(9));
        expect(registry.snapshot().single.items, hasLength(10));
        expect(model.isOpen, false);
        binding.dispose();
        model.dispose();
      }
    },
  );

  test(
    'agent labels resolve before custom values and preserve retained option keys',
    () async {
      const choices = [
        SelectOption('a', 'Café'),
        SelectOption('b', 'Same'),
        SelectOption('c', 'Same'),
        SelectOption('d', 'Locked', disabled: true),
      ];
      for (final custom in [false, true]) {
        final model = ComboboxController(
          choices,
          multiple: true,
          maxSelected: 2,
          allowCustomValue: custom,
        );
        final registry = ObservationRegistry();
        final binding = ValueObservationBinding<Object?>();
        model.bindObservation(binding, registry, label: 'Choices');
        Future<AgentStatus> set(Object? input) async => (await registry.act([
          AgentStep('Choices', 'setValue', [input]),
        ])).status;
        expect(await set('cafe'), AgentStatus.completed);
        expect(model.selected, ['a']);
        for (final bad in [
          ['b', 'same'],
          ['b', 'Locked'],
          ['a', 'Café'],
          ['a', 'b', 'c'],
        ]) {
          expect(await set(bad), AgentStatus.refused);
          expect(model.selected, ['a']);
        }
        model.replaceOptions(const [SelectOption('e', 'New')]);
        expect(await set(['Café', 'New']), AgentStatus.completed);
        expect(model.selected, unorderedEquals(['a', 'e']));
        expect(
          await set('Custom'),
          custom ? AgentStatus.completed : AgentStatus.refused,
        );
        if (custom) expect(model.selected, ['Custom']);
        binding.dispose();
        model.dispose();
      }
    },
  );

  test(
    'controlled text, value and disclosure defer reentrant updates until vetoes settle',
    () {
      var veto = true;
      late ComboboxController c;
      c = ComboboxController(
        const [SelectOption('b', 'Beta')],
        initialQuery: 'initial',
        controlledQuery: 'owner',
        controlledOpen: false,
        controlled: true,
        onQueryChange: (e) {
          c.syncQuery(e.value);
          if (veto) e.cancel();
        },
        onOpenChange: (e) {
          c.syncOpen(e.value);
          if (veto) e.cancel();
        },
        onChange: (e) {
          c.syncValue(e.value);
          if (veto) e.cancel();
        },
      );
      c.edit('Be');
      expect(c.query, 'owner');
      expect(c.isOpen, isFalse);
      c.show();
      expect(c.isOpen, isFalse);
      c.setValue(['b']);
      expect(c.selected, isEmpty);
      veto = false;
      c.edit('Be');
      expect(c.query, 'Be');
      expect(c.isOpen, isTrue);
      expect(c.choose('b'), isTrue);
      expect(c.query, 'Beta');
      expect(c.isOpen, isFalse);
      expect(c.selected, ['b']);
    },
  );

  test(
    'custom selection accepts trimmed values, preserves caps and restores controlled selection',
    () {
      final c = ComboboxController(
        [],
        multiple: true,
        maxSelected: 1,
        allowCustomValue: true,
      );
      c.edit('  first  ');
      expect(c.handleKey('Enter'), true);
      expect(c.selected, ['first']);
      expect(c.query, '');
      c.edit('second');
      expect(c.handleKey('Enter'), true);
      expect(c.selected, ['first']);
      final one = ComboboxController(
        [],
        allowCustomValue: true,
        controlled: true,
      );
      one.edit('New');
      one.dismiss();
      expect(one.selected, isEmpty);
      expect(one.query, '');
      one.syncValue(['New']);
      expect(one.query, 'New');
      one.edit('Other');
      one.dismiss();
      expect(one.query, 'New');
    },
  );
  test(
    'recent options, ranked filtering, bounded navigation and submit on choice',
    () {
      final submits = <String>[];
      final c = AutocompleteController(
        [SelectOption('alpha', 'Alpha'), SelectOption('cat', 'Cat')],
        emptyItems: [SelectOption('recent', 'Yesterday')],
        filter: SuggestionFilter.fuzzy,
        loop: false,
        autoHighlight: true,
        submitOnSelect: true,
        onSubmit: submits.add,
      );
      c.show();
      expect(c.visible.single.value, 'recent');
      c.move(1);
      c.move(1);
      expect(c.active, 'recent');
      c.choose('recent');
      expect(submits, ['Yesterday']);
      c.edit('ct');
      expect(c.active, 'cat');
      expect(c.visible.single.label, 'Cat');
    },
  );
  test(
    'combobox restores selected label on escape and filters by typed text',
    () {
      final c = ComboboxController(items, initial: ['c'], autoHighlight: true)
        ..edit('al');
      expect(c.visible.length, 2);
      expect(c.active, 'a');
      c.handleKey('Escape');
      expect(c.query, 'Charlie');
      expect(c.selected, ['c']);
      c.edit('al');
      c.handleKey('Enter');
      expect(c.query, 'Alpha');
      expect(c.selected, ['a']);
      expect(c.isOpen, false);
    },
  );
  test('multiple selection caps choices and removes a chip on Backspace', () {
    final c = ComboboxController(items, multiple: true, maxSelected: 1)
      ..edit('a')
      ..choose('a');
    expect(c.isOpen, true);
    expect(c.query, '');
    expect(c.choose('c'), false);
    c.handleKey('Backspace');
    expect(c.selected, isEmpty);
  });
  test(
    'free text persists on dismissal and inline preview can be reverted',
    () {
      final submissions = <String>[];
      final c = AutocompleteController(
        items,
        inlineComplete: true,
        onSubmit: submissions.add,
      )..edit('al');
      c.move(1);
      expect(c.query, 'Alpha');
      c.handleKey('Escape');
      expect(c.query, 'al');
      c.edit('unlisted');
      c.handleKey('Enter');
      expect(submissions, ['unlisted']);
      expect(c.query, 'unlisted');
    },
  );
}
