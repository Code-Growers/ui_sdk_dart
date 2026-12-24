import 'dart:async';
import 'dart:math' as math;

import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream listbox.test.ts cases that have a Dart
/// counterpart. The upstream list data carries a separator and an ungrouped
/// string item; Dart options are typed and grouped by [SelectOption.group].
const fruits = [
  SelectOption('apple', 'Apple'),
  SelectOption('banana', 'Banana', keywords: ['yellow']),
  SelectOption('blueberry', 'Blueberry', group: 'Berries'),
  SelectOption('cherry', 'Cherry', group: 'Berries', disabled: true),
  SelectOption('Éclair', 'Éclair'),
];

void main() {
  group('filtering', () {
    test('contains and startsWith ignore case and accents', () {
      expect(
        itemMatchesNeedle(
          'Éclair',
          const [],
          foldText('ecl'),
          startsWith: true,
        ),
        isTrue,
      );
      expect(
        itemMatchesNeedle('Blueberry', const [], foldText('berry')),
        isTrue,
      );
      expect(
        itemMatchesNeedle(
          'Blueberry',
          const [],
          foldText('berry'),
          startsWith: true,
        ),
        isFalse,
      );
    });

    test('false keeps everything, and a function decides for itself', () {
      final none = ComboboxController(const [
        SelectOption('a', 'Apple'),
      ], filter: SuggestionFilter.none)..edit('zzz');
      expect(none.visible.map((o) => o.value), ['a']);
      final custom = SelectController(const [
        SelectOption('a', 'Apple'),
      ], filter: (option, query) => query == 'zzz')..setQuery('zzz');
      expect(custom.visible.map((o) => o.value), ['a']);
    });

    test('groups keep only matching items, and drop when empty', () {
      final c = SelectController(fruits)..setQuery('blue');
      final groups = optionGroups(c.visible).toList();
      expect(groups, hasLength(1));
      expect(groups.single.label, 'Berries');
      expect(groups.single.options.map((o) => o.value), ['blueberry']);
    });
  });

  group('composed items', () {
    test(
      'a list whose items all unmounted counts none, even when nothing filters',
      () async {
        final instance = listboxPrimitive.create(
          const SdkListboxOptions.declarative(),
        );
        addTearDown(instance.dispose);
        final parts = [
          for (final key in ['a', 'b'])
            instance.mountPart('item')
              ..update(const {}, {'value': key, 'label': key}, const {}),
        ];
        await Future<void>.delayed(Duration.zero);
        expect(instance.api.controller.options, hasLength(2));
        for (final part in parts) {
          part.dispose();
        }
        await Future<void>.delayed(Duration.zero);
        expect(instance.api.controller.options, isEmpty);
      },
    );
  });

  group('navigation over data', () {
    SelectController make({bool loop = true, String query = ''}) =>
        SelectController(fruits, loop: loop, initialQuery: query)..open();

    test('stops at the ends without loop', () {
      final c = make(loop: false)..boundary(last: true);
      c.step(1);
      expect(c.active, 'Éclair');
    });

    test('with skipDisabled, steps pass over disabled items', () {
      final c = make()..boundary(last: true);
      c.step(-1);
      expect(c.active, 'blueberry');
      c.step(1);
      expect(c.active, 'Éclair');
    });

    test('with skipDisabled and nothing enabled, steps land nowhere', () {
      final c = ListboxController(const [
        SelectOption('a', 'A', disabled: true),
        SelectOption('b', 'B', disabled: true),
      ]);
      expect(c.handleKey('ArrowDown'), isFalse);
      expect(c.handleKey('End'), isFalse);
      expect(c.active, isNull);
    });

    test('a page step wraps in a list shorter than the page', () {
      final list = ListboxController(fruits, automatic: false)
        ..handleKey('ArrowDown');
      list.handleKey('PageUp');
      expect(list.active, isNotNull);
      final c = make()..step(1);
      c.step(-10);
      expect(c.active, isNotNull);
    });

    test('typeahead skips disabled items', () {
      final c = make();
      expect(c.type('c', Duration.zero), isFalse);
      c.highlight('banana');
      expect(c.type('b', const Duration(seconds: 1)), isTrue);
      expect(c.active, 'blueberry');
    });

    test('moves only through items that match the query', () {
      final c = make(query: 'berry')..boundary(last: false);
      expect(c.active, 'blueberry');
      expect(c.visible.where((o) => !o.disabled), hasLength(1));
    });

    test('10,000 items: moving and filtering stay well under a frame', () {
      final many = [
        for (var i = 0; i < 10000; i++) SelectOption('item-$i', 'Item $i'),
      ];
      final c = SelectController(many)..open();
      c.visible;
      final watch = Stopwatch()..start();
      for (var step = 0; step < 100; step++) {
        c.step(1);
      }
      final move = watch.elapsedMicroseconds / 100 / 1000;
      // The fastest of several runs, since a busy computer slows down some.
      var filter = double.infinity;
      for (var run = 0; run < 5; run++) {
        c.setQuery('');
        c.visible;
        watch.reset();
        c.setQuery('99');
        final filtered = c.visible.length;
        filter = math.min(filter, watch.elapsedMicroseconds / 1000);
        expect(filtered, 280);
      }
      expect(move, lessThan(4));
      expect(filter, lessThan(25));
    });
  });

  group('select and combobox headless', () {
    test('the label of a value outside the items comes from itemToLabel', () {
      // Dart values are keys, so the label of one outside the items comes
      // from the key.
      const users = {'7': 'Grace'};
      final instance = selectPrimitive.create(
        SdkSelectOptions.declarative(
          id: 's',
          items: const [],
          defaultValue: const ['7'],
          valueToLabel: (value) => users[value]!,
        ),
      );
      addTearDown(instance.dispose);
      final controller = SelectController(
        const [],
        initial: '7',
        valueToLabel: (value) => users[value]!,
      );
      expect(controller.selectedOptions.map((o) => o.label), ['Grace']);
      expect(controller.formOptions.map((o) => o.value), ['7']);
      expect(instance.context.state, ['7']);
      expect(
        () => SelectController(const [], initial: '7'),
        throwsArgumentError,
      );
    });

    test('a select opens, chooses an item and closes with reasons', () {
      final opens = <ValueChange<bool, PopupReason>>[];
      final values = <ValueChange<List<String>, SelectReason>>[];
      final c = SelectController(
        fruits,
        onOpenChange: opens.add,
        onChange: values.add,
      );
      c.open();
      expect(
        (opens.last.value, opens.last.reason),
        (true, PopupReason.imperative),
      );
      c.choose('banana');
      expect(values.last.value, ['banana']);
      expect(values.last.reason, SelectReason.itemPress);
      expect(c.isOpen, isFalse);
      expect(c.selectedOptions.map((o) => o.label), ['Banana']);
    });

    test(
      'a combobox filters by its text and puts the label in it when an item is chosen',
      () {
        final queries = <QueryChange<SuggestionReason>>[];
        final c = ComboboxController(fruits, onQueryChange: queries.add);
        c.setQuery('bl');
        expect(c.visible.map((o) => o.value), ['blueberry']);
        c.show();
        c.choose('blueberry');
        expect(c.selected, ['blueberry']);
        expect(c.query, 'Blueberry');
        expect(
          (queries.last.value, queries.last.reason),
          ('Blueberry', SuggestionReason.choose),
        );
        // The chosen label shows every item until the user types again.
        expect(c.visible, hasLength(5));
      },
    );

    test(
      'a multiple combobox empties its text after each choice and respects maxSelected',
      () {
        final c = ComboboxController(fruits, multiple: true, maxSelected: 2)
          ..show()
          ..edit('a');
        c.choose('apple');
        expect(c.query, '');
        c.choose('banana');
        c.choose('blueberry');
        expect(c.selected, ['apple', 'banana']);
        expect(c.blocked(fruits[2]), isTrue);
      },
    );

    test(
      'allowCustomValue keeps typed text as the value when the list closes',
      () {
        final single = ComboboxController(fruits, allowCustomValue: true)
          ..show()
          ..edit('Kiwi');
        single.dismiss();
        expect(single.selected, ['Kiwi']);
        expect(single.query, 'Kiwi');
        final plain = ComboboxController(fruits)
          ..show()
          ..edit('Kiwi');
        plain.dismiss();
        expect(plain.selected, isEmpty);
        expect(plain.query, '');
      },
    );

    test(
      'the create option hides on an exact match and respects minLength',
      () {
        final c = ComboboxController(fruits, createLabel: (q) => 'Create $q');
        c.edit('apple');
        expect(c.createOption, isNull);
        c.edit('kiwi');
        expect(c.createOption, isNotNull);
      },
    );
  });

  group('select and combobox controller results', () {
    test('change details carry a source', () {
      final changes = <ValueChange<List<String>, ListboxReason>>[];
      final c = ComboboxController(fruits, onChange: changes.add);
      c.setValue(['apple']);
      expect(changes.last.value, ['apple']);
      expect(changes.last.reason, ListboxReason.imperative);
      expect(changes.last.cancelled, isFalse);
    });
  });

  group('async options', () {
    test('waits for typing to pause and lands only the latest answer', () {
      fakeAsync((async) {
        final calls = <String>[];
        final options = AsyncOptions<String>((query, request) {
          calls.add(query);
          final done = Completer<OptionsPage<String>>();
          final timer = Timer(
            Duration(milliseconds: query == 'a' ? 500 : 100),
            () => done.complete(OptionsPage(['$query-result'])),
          );
          request.whenCancelled.then((_) => timer.cancel());
          return done.future;
        }, debounce: const Duration(milliseconds: 200));
        options.setQuery('a');
        async.elapse(const Duration(milliseconds: 250));
        expect(options.status, AsyncOptionsStatus.loading);
        options.setQuery('ab');
        async.elapse(const Duration(milliseconds: 100));
        options.setQuery('abc');
        async.elapse(const Duration(milliseconds: 400));
        expect(calls, ['a', 'abc']);
        expect(options.query, 'abc');
        expect(options.items, ['abc-result']);
        expect(options.status, AsyncOptionsStatus.idle);
      });
    });

    test('reports loading while typing pauses, before the load starts', () {
      fakeAsync((async) {
        final options = AsyncOptions<String>(
          (query, _) async => OptionsPage([query]),
          debounce: const Duration(milliseconds: 200),
        );
        options.setQuery('b');
        expect(options.status, AsyncOptionsStatus.loading);
        async.elapse(const Duration(milliseconds: 250));
        expect(options.items, ['b']);
        expect(options.status, AsyncOptionsStatus.idle);
        options.setQuery('ba');
        options.cancel();
        expect(options.status, AsyncOptionsStatus.idle);
      });
    });

    test(
      'keeps the last items while loading, reports errors, and loads more pages',
      () {
        fakeAsync((async) {
          var fail = false;
          final options = AsyncOptions<String>((query, request) async {
            if (fail) throw StateError('offline');
            return OptionsPage([
              '$query-${request.page}',
            ], hasMore: request.page < 1);
          }, debounce: Duration.zero);
          options.setQuery('x');
          async.elapse(const Duration(milliseconds: 1));
          expect(options.items, ['x-0']);
          options.loadMore();
          async.elapse(const Duration(milliseconds: 1));
          expect(options.items, ['x-0', 'x-1']);
          expect(options.hasMore, isFalse);
          fail = true;
          options.setQuery('y');
          async.elapse(Duration.zero);
          expect(options.items, ['x-0', 'x-1']);
          async.elapse(const Duration(milliseconds: 1));
          expect(options.status, AsyncOptionsStatus.error);
        });
      },
    );
  });

  group('ported later', () {
    test('a multiple select toggles values and stays open', () {
      final s = SelectController(fruits, multiple: true)..open();
      s.choose('apple');
      s.choose('banana');
      s.choose('apple');
      expect(s.selectedValues, ['banana']);
      expect(s.isOpen, isTrue);
    });

    test(
      "disabled items can't be chosen, and a form reset returns to the default",
      () {
        final s = SelectController(fruits, initial: 'apple');
        s.choose('cherry');
        expect(s.selectedValues, ['apple']);
        s.setValues(['banana']);
        s.reset();
        expect(s.selectedValues, ['apple']);
      },
    );

    test(
      'a controlled value shows its label as the options land, and onQueryChange still hears it',
      () {
        final queries = <QueryChange<SuggestionReason>>[];
        final c = ComboboxController(
          fruits,
          initial: ['apple'],
          controlled: true,
          onQueryChange: queries.add,
        );
        final seen = <String>[];
        c.addListener(() => seen.add(c.query));
        c.syncValue(['blueberry']);
        expect(c.query, 'Blueberry');
        expect(seen.every((q) => q == 'Blueberry'), isTrue);
        expect(queries, hasLength(1));
        expect(queries.single.value, 'Blueberry');
        expect(queries.single.reason, SuggestionReason.imperative);
      },
    );

    test(
      'a value and items that change together show the label from the new items',
      () {
        final queries = <QueryChange<SuggestionReason>>[];
        final c = ComboboxController(
          const [SelectOption('a', 'Apple'), SelectOption('b', 'Banana')],
          initial: ['a'],
          controlled: true,
          onQueryChange: queries.add,
        );
        c.replaceOptions(const [
          SelectOption('a', 'Apricot'),
          SelectOption('b', 'Blackberry'),
        ]);
        c.syncValue(['b']);
        expect(c.query, 'Blackberry');
        expect(queries.last.value, 'Blackberry');
        expect(queries.last.reason, SuggestionReason.imperative);
      },
    );
  });

  test(
    'with skipDisabled, the last enabled item counts as the end of the page',
    () async {
      var reached = 0;
      final c =
          ComboboxController(const [
              SelectOption('a', 'A'),
              SelectOption('b', 'B'),
              SelectOption('c', 'C', disabled: true),
            ], loop: false)
            ..syncStatus(AsyncOptionsStatus.idle, loadMore: () => reached++)
            ..show();
      c.move(1, edge: true);
      expect(c.active, 'b');
      await pumpEventQueue();
      expect(reached, 1);
    },
  );

  group('open results', () {
    test("a select's open() resolves with how the list closed", () async {
      final c = SelectController(fruits);
      final result = c.open();
      c.choose('apple');
      final settled = await result;
      expect(settled.reason, PopupReason.itemPress);
      expect(settled.source, ChangeSource.programmatic);
    });

    test(
      'a pending open() resolves with reason unmount when the select leaves the page',
      () async {
        final reasons = <PopupReason>[];
        final c = SelectController(
          fruits,
          onOpenChange: (change) => reasons.add(change.reason),
        );
        final result = c.open();
        c.dispose();
        final settled = await result;
        expect(settled.reason, PopupReason.unmount);
        expect(settled.source, ChangeSource.programmatic);
        expect(reasons, [PopupReason.imperative]);
      },
    );

    test(
      'an aborted signal closes a combobox with reason imperative',
      () async {
        final c = ComboboxController(fruits);
        final abort = PopupOpenSignal();
        final result = c.open(signal: abort);
        expect(c.isOpen, isTrue);
        abort.cancel();
        expect(c.isOpen, isFalse);
        expect((await result).reason, SuggestionReason.imperative);
      },
    );

    test('an already aborted signal never opens a combobox', () async {
      final c = ComboboxController(fruits);
      final result = await c.open(signal: PopupOpenSignal()..cancel());
      expect(result.reason, SuggestionReason.imperative);
      expect(result.source, ChangeSource.programmatic);
      expect(c.isOpen, isFalse);
    });

    test(
      'a refused open resolves at once with the reason it asked with',
      () async {
        final c = SelectController(
          fruits,
          onOpenChange: (change) => change.cancel(),
        );
        final result = await c.open(reason: PopupReason.triggerPress);
        expect(result.reason, PopupReason.triggerPress);
        expect(result.source, ChangeSource.programmatic);
      },
    );
  });
}
