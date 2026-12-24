import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream listbox-rows.test.ts cases with a Dart
/// counterpart.
void main() {
  const fruits = [
    SelectOption('apple', 'Apple'),
    SelectOption('banana', 'Banana'),
    SelectOption('cherry', 'Cherry', disabled: true),
    SelectOption('orange', 'Orange'),
  ];
  const recent = [SelectOption('orange', 'Orange', group: 'Recent')];

  group('items shown while the query is empty', () {
    test(
      'a combobox shows them while its input is empty, not while it shows the chosen label',
      () {
        final c = ComboboxController(
          fruits,
          emptyItems: recent,
          initial: ['apple'],
        )..show();
        List<String> keys() => c.visible.map((o) => o.value).toList();
        expect(keys(), ['apple', 'banana', 'cherry', 'orange']);
        c.edit('');
        expect(keys(), ['orange']);
      },
    );
  });

  group('select all', () {
    String allKey(SuggestionsController c) =>
        c.listRows.whereType<SelectAllOption>().first.value;

    test(
      'selects every item that matches and can be chosen, then clears them',
      () {
        final c = ComboboxController(
          fruits,
          multiple: true,
          selectAllLabel: 'All',
        )..show();
        c.choose(allKey(c));
        expect(c.selected, ['apple', 'banana', 'orange']);
        c.choose(allKey(c));
        expect(c.selected, isEmpty);
      },
    );

    test(
      'covers only what the text matches, and keeps what else was selected',
      () {
        final c = ComboboxController(
          fruits,
          multiple: true,
          initial: ['apple'],
          selectAllLabel: 'All',
        )..show();
        c.edit('an');
        c.choose(allKey(c));
        expect(c.selected.toSet(), {'apple', 'banana', 'orange'});
      },
    );

    test(
      'is indeterminate while some are selected, and disabled when choosing all would pass maxSelected',
      () {
        final s = SelectController(
          fruits,
          multiple: true,
          initialValues: ['banana'],
          selectAllLabel: 'All',
        )..open();
        SelectAllOption all() => s.listRows.whereType<SelectAllOption>().single;
        expect((all().checked, all().indeterminate), (false, true));
        s.choose(all().value);
        expect((all().checked, all().indeterminate), (true, false));
        final limited = ComboboxController(
          fruits,
          multiple: true,
          maxSelected: 2,
          selectAllLabel: 'All',
        )..show();
        final row = limited.listRows.whereType<SelectAllOption>().single;
        expect(row.disabled, isTrue);
        limited.choose(row.value);
        expect(limited.selected, isEmpty);
      },
    );
  });

  group('labels as a list', () {
    test(
      "joins with commas without maxLabels, and counts the rest in the page's language with it",
      () {
        expect(
          selectValueLabel(['Apple', 'Banana', 'Orange']),
          'Apple, Banana, Orange',
        );
        expect(
          selectValueLabel(['Apple', 'Banana', 'Orange', 'Pear'], maxLabels: 2),
          'Apple, Banana, and 2 more',
        );
        expect(
          selectValueLabel(['Apple', 'Banana'], maxLabels: 2),
          'Apple and Banana',
        );
        expect(
          selectValueLabel(
            ['Apple', 'Banana', 'Pear'],
            maxLabels: 1,
            getMoreLabel: (n) => '+$n',
          ),
          'Apple and +2',
        );
      },
    );
  });

  group('chips that fit', () {
    int fit(List<double?> widths) => comboboxChipsThatFit(
      available: 300,
      gap: 4,
      overflow: 40,
      reserve: 60,
      widths: widths,
    );

    test('all fit without room for the overflow part', () {
      expect(fit([70, 70, 80]), 3);
    });

    test(
      "those that fit beside the overflow part and the input, when some don't",
      () {
        expect(fit([70, 70, 80, 60]), 2);
        expect(fit([250, 20]), 0);
      },
    );

    test(
      'a chip never measured shows when everything before it fits, so it can be measured',
      () {
        expect(fit([70, null]), 2);
        expect(fit([70, 70, 80, null]), 2);
      },
    );
  });

  group('loading more', () {
    test(
      'asks once per page, never while loading, and again after a failure',
      () async {
        var asked = 0;
        final s = SelectController([
          for (var i = 0; i < 20; i++) SelectOption('$i', 'Row $i'),
        ]);
        void more() => asked++;
        s.syncStatus(AsyncOptionsStatus.idle, loadMore: more);
        await s.loadMore();
        await s.loadMore();
        expect(asked, 1);
        s.replaceOptions([
          for (var i = 0; i < 40; i++) SelectOption('$i', 'Row $i'),
        ]);
        s.syncStatus(AsyncOptionsStatus.loading, loadMore: more);
        await s.loadMore();
        expect(asked, 1);
        s.syncStatus(AsyncOptionsStatus.idle, loadMore: more);
        await s.loadMore();
        expect(asked, 2);
        s.syncStatus(AsyncOptionsStatus.error, loadMore: more);
        await s.loadMore();
        expect(asked, 3);
      },
    );

    test('the highlight reaching the last item asks for more', () async {
      var asked = 0;
      final c = ComboboxController(fruits)
        ..syncStatus(AsyncOptionsStatus.idle, loadMore: () => asked++)
        ..show();
      c.move(1, edge: true);
      await pumpEventQueue();
      expect(asked, 1);
    });

    List<SelectOption> page(String query, int length) => [
      for (var i = 0; i < length; i++) SelectOption('$query $i', '$query $i'),
    ];

    test(
      'a new search whose first page is as long as the last ask asks again in a combobox',
      () async {
        var asked = 0;
        void more() => asked++;
        final c = ComboboxController(
          page('the', 12),
          filter: SuggestionFilter.none,
        )..syncStatus(AsyncOptionsStatus.idle, loadMore: more);
        c.show();
        c.setQuery('the');
        c.move(1, edge: true);
        await pumpEventQueue();
        c.replaceOptions(page('the', 22));
        c.setQuery('for');
        c.replaceOptions(page('for', 12));
        c.move(1, edge: true);
        await pumpEventQueue();
        expect(asked, 2);
      },
    );

    test(
      'a new search whose first page is as long as the last ask asks again in a command',
      () async {
        var asked = 0;
        List<CommandItem> items(String query, int length) => [
          for (var i = 0; i < length; i++)
            CommandItem('$query $i', '$query $i'),
        ];
        final c = CommandController(
          items('the', 12),
          filter: CommandFilter.none,
        )..syncOptionStatus(AsyncOptionsStatus.idle, onLoadMore: () => asked++);
        c.search('the');
        c.loadMore();
        await pumpEventQueue();
        c.replaceItems(items('the', 22));
        c.search('for');
        c.replaceItems(items('for', 12));
        c.loadMore();
        await pumpEventQueue();
        expect(asked, 2);
      },
    );

    for (final (name, make) in [
      (
        'select',
        () => SelectController(page('walk', 10), filter: (_, _) => true),
      ),
      (
        'combobox',
        () =>
            ComboboxController(page('walk', 10), filter: SuggestionFilter.none),
      ),
      (
        'autocomplete',
        () => AutocompleteController(
          page('walk', 10),
          filter: SuggestionFilter.none,
        ),
      ),
    ]) {
      test(
        'a search that comes back to its text asks again in a $name',
        () async {
          var asked = 0;
          void more() => asked++;
          final Object c = make();
          void type(String text) {
            if (c is SelectController) {
              c
                ..setQuery(text)
                ..replaceOptions(page(text, 10));
            } else if (c is SuggestionsController) {
              c
                ..edit(text)
                ..replaceOptions(page(text, 10));
            }
          }

          Future<void> reachEnd() => c is SelectController
              ? c.loadMore()
              : (c as SuggestionsController).loadMore();
          if (c is SelectController) {
            c.syncStatus(AsyncOptionsStatus.idle, loadMore: more);
          } else if (c is SuggestionsController) {
            c.syncStatus(AsyncOptionsStatus.idle, loadMore: more);
          }
          type('walk');
          await reachEnd();
          await reachEnd();
          expect(asked, 1);
          type('rain');
          type('walk');
          await reachEnd();
          expect(asked, 2);
        },
      );
    }

    test(
      'a search that comes back to its text asks again in a command',
      () async {
        var asked = 0;
        List<CommandItem> items(String query) => [
          for (var i = 0; i < 10; i++) CommandItem('$query $i', '$query $i'),
        ];
        final c = CommandController(
          items('walk'),
          filter: CommandFilter.none,
        )..syncOptionStatus(AsyncOptionsStatus.idle, onLoadMore: () => asked++);
        Future<void> reachEnd() async {
          c.loadMore();
          await pumpEventQueue();
        }

        void type(String text) => c
          ..search(text)
          ..replaceItems(items(text));
        type('walk');
        await reachEnd();
        await reachEnd();
        expect(asked, 1);
        type('rain');
        type('walk');
        await reachEnd();
        expect(asked, 2);
      },
    );
  });
}
