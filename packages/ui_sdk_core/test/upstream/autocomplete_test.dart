import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream autocomplete.test.ts headless cases.
void main() {
  const fruits = [
    SelectOption('Apple', 'Apple'),
    SelectOption('Apricot', 'Apricot'),
    SelectOption('Banana', 'Banana'),
    SelectOption('Blueberry', 'Blueberry'),
    SelectOption('cherry', 'Cherry', disabled: true),
  ];
  List<String> keys(AutocompleteController c) =>
      c.visible.map((o) => o.value).toList();

  test(
    'Enter with nothing highlighted closes the suggestions as a commit of the text',
    () {
      final reasons = <(bool, SuggestionReason)>[];
      final c = AutocompleteController(
        fruits,
        autoHighlight: false,
        onOpenChange: (change) => reasons.add((change.value, change.reason)),
      );
      c.edit('ap', insertionAtEnd: true);
      expect(c.isOpen, true);
      c.handleKey('Enter');
      expect(c.isOpen, false);
      expect(reasons.last, (false, SuggestionReason.inputCommit));
    },
  );

  test(
    'the text is the value, and typing filters and opens the suggestions',
    () {
      final changes = <QueryChange<SuggestionReason>>[];
      final c = AutocompleteController(fruits, onQueryChange: changes.add);
      c.edit('ap', insertionAtEnd: true);
      expect(c.formValue, 'ap');
      expect(keys(c), ['Apple', 'Apricot']);
      expect(c.isOpen, true);
      expect(changes.last.value, 'ap');
      expect(changes.last.reason, SuggestionReason.input);
    },
  );

  test('Enter with nothing highlighted submits the text', () {
    final submitted = <String>[];
    final c = AutocompleteController(fruits, onSubmit: submitted.add);
    c.edit('kiwi', insertionAtEnd: true);
    c.handleKey('Enter');
    expect(submitted, ['kiwi']);
    expect(c.isOpen, false);
    // Upstream leaves the native form submission alone (defaultPrevented is
    // false); Dart reports the key as handled when onSubmit is set. See GAP.
  });

  test('the first match is highlighted while typing by default', () {
    final c = AutocompleteController(fruits)..edit('blu');
    expect(c.active, 'Blueberry');
  });

  test(
    'emptying the text drops the highlight, so Enter submits the empty text',
    () {
      final submitted = <String>[];
      final c = AutocompleteController(fruits, onSubmit: submitted.add);
      c.edit('ap');
      expect(c.active, 'Apple');
      c.edit('');
      expect(c.active, isNull);
      c.handleKey('Enter');
      expect(submitted, ['']);
    },
  );

  test('a suggestion that is the text wins over an earlier partial match', () {
    final c = AutocompleteController(const [
      SelectOption('js', 'JavaScript'),
      SelectOption('java', 'Java'),
    ])..edit('java');
    expect(c.active, 'java');
  });

  test('text set from code highlights nothing', () {
    final submitted = <String>[];
    final c = AutocompleteController(
      fruits,
      initialOpen: true,
      onSubmit: submitted.add,
    );
    c.setQuery('ap');
    expect(c.active, isNull);
    c.handleKey('Enter');
    expect(submitted, ['ap']);
  });

  test('autoHighlight: false highlights nothing while typing', () {
    final c = AutocompleteController(fruits, autoHighlight: false)..edit('blu');
    expect(c.active, isNull);
  });

  test('an owner that passes the same text again keeps the highlight', () {
    final c = AutocompleteController(fruits, controlledValue: '');
    c.edit('ap');
    c.syncValue('ap');
    expect(c.active, 'Apple');
    c.handleKey('ArrowDown');
    expect(c.active, 'Apricot');
    c.syncValue('ap');
    expect(c.active, 'Apricot');
  });

  test('typed text that its owner changes or keeps highlights a match', () {
    final c = AutocompleteController(fruits, controlledValue: '');
    c.edit('ap');
    c.syncValue('AP');
    expect(c.active, 'Apple');
    c.edit('AP1');
    c.syncValue('AP');
    expect(c.active, 'Apple');
    c.syncValue('b');
    expect(c.active, isNull);
  });

  test('Enter on a highlighted suggestion fills it in without submitting', () {
    final submitted = <String>[];
    final c = AutocompleteController(
      fruits,
      autoHighlight: true,
      onSubmit: submitted.add,
    );
    c.edit('blu', insertionAtEnd: true);
    expect(c.handleKey('Enter'), true);
    expect(c.formValue, 'Blueberry');
    expect(submitted, isEmpty);
  });

  test('a value from outside also becomes what filters', () {
    final c = AutocompleteController(fruits);
    c.setQuery('blue');
    expect(keys(c), ['Blueberry']);
  });

  test(
    'a value that onValueChange puts in place of the typed one is what filters',
    () {
      late AutocompleteController c;
      c = AutocompleteController(
        fruits,
        onQueryChange: (change) {
          if (change.value == 'ap') c.setQuery('ban');
        },
      );
      c.edit('ap', insertionAtEnd: true);
      expect(c.formValue, 'ban');
      expect(c.filterQuery, 'ban');
      expect(keys(c), ['Banana']);
    },
  );

  test(
    'items that drop the highlighted suggestion clear the highlight in the same change',
    () {
      final c = AutocompleteController(fruits, initialOpen: true);
      c.handleKey('ArrowDown');
      expect(c.active, 'Apple');
      final seen = <String?>[];
      c.addListener(() => seen.add(c.active));
      c.replaceOptions(const [SelectOption('Banana', 'Banana')]);
      expect(c.active, isNull);
      expect(seen, [null]);
    },
  );

  test('Escape takes an inline completion back out', () {
    final changes = <QueryChange<SuggestionReason>>[];
    final c = AutocompleteController(
      fruits,
      inlineComplete: true,
      onQueryChange: changes.add,
    );
    c.edit('apr', insertionAtEnd: true);
    expect(c.formValue, 'apricot');
    c.handleKey('Escape');
    expect(c.formValue, 'apr');
    expect(changes.last.value, 'apr');
    expect(changes.last.reason, SuggestionReason.escapeKey);
  });

  test('a canceled change keeps the text', () {
    final c = AutocompleteController(
      fruits,
      initial: 'a',
      onQueryChange: (change) => change.cancel(),
    );
    c.edit('ab', insertionAtEnd: true);
    expect(c.formValue, 'a');
    expect(keys(c), ['Apple', 'Apricot', 'Banana']);
  });

  test('a pick says which suggestion it was, though two share a label', () {
    final changes = <QueryChange<SuggestionReason>>[];
    final c = AutocompleteController(const [
      SelectOption('site-1', 'Example'),
      SelectOption('site-2', 'Example'),
    ], onQueryChange: changes.add);
    c.edit('ex', insertionAtEnd: true);
    expect(changes.last.item, isNull);
    expect(c.choose('site-2'), isTrue);
    expect(changes.last.value, 'Example');
    expect(changes.last.reason, SuggestionReason.choose);
    expect(changes.last.item?.value, 'site-2');
  });

  // Ported from upstream autocomplete-strict-mode.test.tsx (#1944). Dart
  // items always carry their label, so there is no item that lost its text
  // to a double bind; the first open filters by the field's text.
  test("the first open shows the suggestions that match the field's text", () {
    final c = AutocompleteController(const [
      SelectOption('Coca-Cola 2 L', 'Coca-Cola 2 L'),
      SelectOption('Coca-Cola Zero 2 L', 'Coca-Cola Zero 2 L'),
      SelectOption('Fanta Orange 2 L', 'Fanta Orange 2 L'),
    ], initial: 'Coca-Cola');
    expect(c.handleKey('ArrowDown'), isTrue);
    expect(c.isOpen, isTrue);
    expect(
      [for (final o in c.visible) o.label],
      ['Coca-Cola 2 L', 'Coca-Cola Zero 2 L'],
    );
  });

  for (final typed in ['', 'b']) {
    test(
      'every suggestion shows again after a pick the owner emptied, typed "$typed"',
      () async {
        late final AutocompleteController c;
        final picked = <String>[];
        c = AutocompleteController(
          const [
            SelectOption('apple', 'Apple'),
            SelectOption('banana', 'Banana'),
            SelectOption('cherry', 'Cherry'),
          ],
          controlledValue: '',
          onQueryChange: (change) {
            final choosing = change.reason == SuggestionReason.choose;
            if (choosing) picked.add(change.value);
            // The owner renders after the change.
            Future(() => c.syncValue(choosing ? '' : change.value));
          },
        );
        addTearDown(c.dispose);
        if (typed.isEmpty) {
          c.show();
        } else {
          c.edit(typed, insertionAtEnd: true);
        }
        await pumpEventQueue();
        expect(c.choose('banana'), isTrue);
        await pumpEventQueue();
        expect(picked, ['Banana']);
        expect(c.query, '');
        c.handleKey('ArrowDown');
        expect(
          [for (final o in c.visible) o.label],
          ['Apple', 'Banana', 'Cherry'],
        );
      },
    );
  }
}
