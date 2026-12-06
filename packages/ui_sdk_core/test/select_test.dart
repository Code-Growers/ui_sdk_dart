import 'dart:async';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'select-all actions cover filtered enabled values in selection order',
    () {
      final select = SelectController(
        const [
          SelectOption('__select-all__', 'Keep'),
          SelectOption('a', 'Almond', group: 'Nuts'),
          SelectOption('b', 'Brazil', group: 'Nuts'),
          SelectOption('c', 'Cashew', group: 'Nuts', disabled: true),
          SelectOption('x', 'Artichoke', group: 'Other'),
        ],
        multiple: true,
        initialValues: ['__select-all__', 'b'],
        selectAllLabel: 'All matches',
        groupSelectAllLabel: (name) => 'All in $name',
      )..open();
      expect(select.active, '__select-all__');
      select.setQuery('a');
      List<SelectAllOption> actions() =>
          select.listRows.whereType<SelectAllOption>().toList();
      expect(select.visible.length, 4);
      expect(actions().map((row) => row.label), [
        'All matches',
        'All in Nuts',
        'All in Other',
      ]);
      expect(actions().first.value, isNot('__select-all__'));
      expect(actions()[1].indeterminate, true);
      select.highlight(actions()[1].value);
      select.choose(select.active);
      expect(select.selectedValues, ['__select-all__', 'b', 'a']);
      expect(actions()[1].checked, true);
      select.choose(select.active);
      expect(select.selectedValues, ['__select-all__']);
      select.boundary(last: false);
      select.choose(select.active);
      expect(select.selectedValues, ['__select-all__', 'a', 'b', 'x']);
      expect(select.isOpen, true);
      select.setQuery('absent');
      expect(actions().single.disabled, true);
      expect(select.active, isNull);
    },
  );

  test(
    'closed Select prefers a literal repeated prefix and clears it after 500 ms',
    () {
      final select = SelectController(const [
        SelectOption('a', 'Almond'),
        SelectOption('aa', ' Åarhus '),
      ]);
      expect(select.type('a', Duration.zero), true);
      expect(select.selected, 'a');
      expect(select.type('a', const Duration(milliseconds: 100)), true);
      expect(select.selected, 'aa');
      expect(select.type('a', const Duration(milliseconds: 600)), true);
      expect(select.selected, 'a');
    },
  );

  test('async Select follows results until the user moves the highlight', () {
    fakeAsync((clock) {
      final requests = <Completer<OptionsPage<SelectOption>>>[];
      final loader = AsyncOptions<SelectOption>((_, __) {
        final request = Completer<OptionsPage<SelectOption>>();
        requests.add(request);
        return request.future;
      }, debounce: Duration.zero);
      final select = SelectController(const [])..bindSource(loader);
      select.open();
      select.setQuery('a');
      clock.elapse(Duration.zero);
      expect(select.active, isNull);
      requests.last.complete(
        OptionsPage(const [
          SelectOption('b', 'Beta'),
          SelectOption('a', 'Alpha'),
        ]),
      );
      clock.flushMicrotasks();
      expect(select.active, 'b');

      select.setQuery('al');
      clock.elapse(Duration.zero);
      requests.last.complete(
        OptionsPage(const [
          SelectOption('disabled', 'Disabled', disabled: true),
          SelectOption('a', 'Alpha'),
          SelectOption('b', 'Beta'),
        ]),
      );
      clock.flushMicrotasks();
      expect(select.active, 'a');
      select.step(1);
      expect(select.active, 'b');
      select.reload();
      requests.last.complete(
        OptionsPage(const [
          SelectOption('a', 'Alpha'),
          SelectOption('b', 'Beta'),
          SelectOption('c', 'Charlie'),
        ]),
      );
      clock.flushMicrotasks();
      expect(select.active, 'b');
      select.reload();
      requests.last.complete(OptionsPage(const [SelectOption('c', 'Charlie')]));
      clock.flushMicrotasks();
      expect(select.active, 'c');
      expect(select.selected, isNull);
      select.dispose();
    });
  });

  test('recent options stay grouped and selectable across query changes', () {
    final c = SelectController(
      const [SelectOption('a', 'Alpha'), SelectOption('b', 'Beta')],
      emptyItems: const [SelectOption('r', 'Recent only', group: 'Recent')],
    );
    c.type('b', Duration.zero);
    expect(c.selected, 'b');
    c.open();
    expect(optionGroups(c.visible).single.label, 'Recent');
    c.choose(c.active);
    expect(c.selected, 'r');
    c.open();
    c.setQuery('Alpha');
    expect(c.active, 'a');
    c.replaceEmptyOptions(const [SelectOption('b', 'Beta', group: 'Recent')]);
    expect(c.visible.single.value, 'a');
    c.setQuery('');
    expect(c.active, 'b');
    expect(c.selectedOptions.single.label, 'Recent only');
    expect(c.formOptions.map((option) => option.value), contains('r'));
  });

  test('space continues a matching prefix and Alt+Up commits or closes', () {
    const options = [
      SelectOption('north', 'North America'),
      SelectOption('new', 'New Zealand'),
      SelectOption('south', 'South America'),
    ];
    final single = SelectController(options);
    single.open();
    expect(single.type('n', Duration.zero), true);
    expect(single.type('e', const Duration(milliseconds: 100)), true);
    expect(single.type('w', const Duration(milliseconds: 200)), true);
    expect(single.continueWithSpace(const Duration(milliseconds: 300)), true);
    expect(single.type('z', const Duration(milliseconds: 400)), true);
    single.chooseAndClose();
    expect(single.selected, 'new');
    expect(single.isOpen, false);

    final multi = SelectController(options, multiple: true, initial: 'new');
    expect(multi.type('s', Duration.zero), false);
    expect(multi.isOpen, false);
    multi.open();
    expect(multi.type('s', Duration.zero), true);
    expect(multi.active, 'south');
    multi.chooseAndClose();
    expect(multi.selectedValues, ['new']);
    expect(multi.isOpen, false);
  });
  final options = [
    const SelectOption('a', 'Apple'),
    const SelectOption('b', 'Berry', disabled: true),
    const SelectOption('c', 'Cherry'),
    const SelectOption('d', 'Citrus'),
  ];
  test(
    'object adapters preserve original items and consecutive groups keep keyboard order',
    () {
      final rows = [
        (id: 'a', group: 'First'),
        (id: 'b', group: 'Second'),
        (id: 'c', group: 'First'),
      ];
      final source = SelectCollection(
        rows,
        itemToValue: (row) => row.id,
        itemToLabel: (row) => row.id.toUpperCase(),
        itemToGroup: (row) => row.group,
      );
      expect(source.byValue['b'], rows[1]);
      expect(optionGroups(source.options).map((g) => g.label), [
        'First',
        'Second',
        'First',
      ]);
      final c = SelectController(source.options)
        ..open()
        ..step(1);
      expect(c.active, 'b');
      expect(
        () => SelectCollection(
          rows,
          itemToValue: (_) => 'x',
          itemToLabel: (r) => r.id,
        ),
        throwsArgumentError,
      );
    },
  );
  test(
    'owner controls open and query, custom filtering repairs the highlighted row, dismissals can be refused',
    () {
      final opens = <bool>[],
          queries = <String>[],
          highlights = <String?>[],
          attempts = <PopupReason>[];
      final c = SelectController(
        options,
        controlledOpen: false,
        controlledQuery: '',
        dismissible: false,
        onDismissAttempt: attempts.add,
        onOpenChange: (e) => opens.add(e.value),
        onQueryChange: (e) => queries.add(e.value),
        filter: (option, query) => option.value == query,
        onHighlight: (value, _) => highlights.add(value),
      );
      c.open();
      expect(opens, [true]);
      expect(c.isOpen, false);
      c.syncOpen(true);
      c.setQuery('d');
      expect(c.query, '');
      c.syncQuery('d');
      expect(c.visible.single.label, 'Citrus');
      expect(highlights, ['a', 'd']);
      c.dismiss(reason: PopupReason.escapeKey);
      expect(attempts, [PopupReason.escapeKey]);
      expect(opens, [true]);
      c.choose('d');
      expect(c.selected, 'd');
      expect(c.isOpen, true);
      c.syncOpen(false);
      expect(c.active, null);
      expect(queries, ['d', '']);
      c.syncQuery('');
      expect(c.query, '');
    },
  );
  test(
    'a controlled select retains its accepted opening reason until the owner responds',
    () {
      final c = SelectController(
        options,
        controlledOpen: false,
        onOpenChange: (change) {
          if (change.reason == PopupReason.shortcut) change.cancel();
        },
      );
      c.open(reason: PopupReason.triggerPress);
      expect(c.openingReason, isNull);
      c.syncOpen(true);
      expect(c.openingReason, PopupReason.triggerPress);
      c.syncOpen(false);
      c.open(reason: PopupReason.shortcut);
      c.syncOpen(true);
      expect(c.openingReason, PopupReason.imperative);
      c.syncOpen(false);
      c.open(reason: PopupReason.triggerPress);
      c.syncOpen(false);
      c.syncOpen(true);
      expect(c.openingReason, PopupReason.imperative);
    },
  );
  test(
    'initially open filtered select retains a selected value outside the filter',
    () {
      final c = SelectController(
        options,
        initial: 'a',
        initialOpen: true,
        initialQuery: 'Ch',
      );
      expect(c.selected, 'a');
      expect(c.active, 'c');
    },
  );
  test(
    'multiple selection stays open, validates, and a veto preserves the old value',
    () {
      final c = SelectController(
        options,
        multiple: true,
        loop: false,
        required: true,
        onChange: (e) {
          if (e.value.contains('d')) e.cancel();
        },
      );
      expect(c.invalid, true);
      c.open();
      c.step(-1);
      expect(c.active, 'a');
      c.choose('a');
      c.choose('c');
      c.choose('d');
      expect(c.selectedValues, ['a', 'c']);
      expect(c.isOpen, true);
      c.choose('a');
      expect(c.selectedValues, ['c']);
      expect(c.invalid, false);
      c.reset();
      expect(c.invalid, true);
      expect(c.isOpen, false);
    },
  );
  test('navigation skips disabled items and cancellation discards preview', () {
    final c = SelectController(options, initial: 'a')
      ..open()
      ..step(1);
    expect(c.active, 'c');
    expect(c.selected, 'a');
    c.choose('b');
    expect(c.isOpen, isTrue);
    c.dismiss();
    c.open();
    expect(c.active, 'a');
    c.step(-1);
    c.choose(c.active);
    expect(c.selected, 'd');
    expect(c.isOpen, isFalse);
  });
  test('prefix search cycles and commits only while closed', () {
    final c = SelectController(options)..type('c', Duration.zero);
    expect(c.selected, 'c');
    c.type('c', const Duration(milliseconds: 100));
    expect(c.selected, 'd');
    c.open();
    c.type('c', const Duration(seconds: 1));
    c.type('h', const Duration(milliseconds: 1100));
    expect(c.active, 'c');
    expect(c.selected, 'd');
    c.boundary(last: false);
    expect(c.active, 'a');
  });
  test(
    'replacement preserves form values and empty filters keep the popup open',
    () {
      final c = SelectController(options, initial: 'a', controlled: true)
        ..open();
      c.setQuery('unknown');
      expect(c.isOpen, true);
      expect(c.active, isNull);
      c.step(1);
      c.setQuery('ch');
      expect(c.active, 'c');
      c.choose('c');
      expect(c.selected, 'a');
      c.syncValues(['c']);
      c.replaceOptions([options.last]);
      expect(c.selectedOptions.single.label, 'Cherry');
      expect(c.formOptions.map((o) => o.value), containsAll(['c', 'a', 'd']));
      c.open();
      expect(c.active, 'd');
    },
  );

  test('empty and disabled collections stay closed', () {
    for (final items in [
      <SelectOption>[],
      [options[1]],
    ]) {
      final c = SelectController(items)
        ..open()
        ..boundary(last: true)
        ..step(1);
      expect(c.isOpen, isFalse);
      expect(c.hasChoices, isFalse);
    }
  });
}
