import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

const items = [
  SelectOption('a', 'Alpha'),
  SelectOption('b', 'Albatross', disabled: true),
  SelectOption('c', 'Charlie'),
];
void main() {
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
      expect(c.handleKey('Enter'), false);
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
