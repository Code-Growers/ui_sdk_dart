// Ported from upstream packages/core/test/controller-writes.test.ts: "value
// writes say whether the value changed" and "controller verbs". Dart
// values are keys of options, so each list has the option it selects.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

const options = [SelectOption('a', 'A'), SelectOption('b', 'B')];

void main() {
  group('value writes say whether the value changed', () {
    test('select', () {
      final c = SelectController(options);
      expect(c.setValues(['a']), isTrue);
      expect(c.setValues(['a']), isFalse);
      expect(c.clear(), isTrue);
      expect(c.clear(), isFalse);
      expect(c.setQuery('x'), isTrue);
      expect(c.setQuery('x'), isFalse);
      expect(
        SelectController(options, readOnly: true).setValues(['a']),
        isFalse,
      );
    });

    test('combobox', () {
      final c = ComboboxController(options);
      expect(c.setValue(['a']), isTrue);
      expect(c.setValue(['a']), isFalse);
      expect(c.setQuery('x'), isTrue);
      expect(c.setQuery('x'), isFalse);
      expect(c.clear(), isTrue);
      expect(c.clear(), isFalse);
    });

    test('autocomplete', () {
      final c = AutocompleteController(options);
      expect(c.setQuery('a'), isTrue);
      expect(c.setQuery('a'), isFalse);
      expect(c.clear(), isTrue);
      expect(c.clear(), isFalse);
    });

    test('listbox', () {
      final c = ListboxController(options);
      expect(c.setValue(['a']), isTrue);
      expect(c.setValue(['a']), isFalse);
      expect(c.clear(), isTrue);
      expect(c.clear(), isFalse);
      expect(c.selectAll(), isFalse);
      final many = ListboxController(options, multiple: true);
      expect(many.selectAll(), isTrue);
      expect(many.selectAll(), isFalse);
    });

    test('input', () {
      final c = InputController();
      expect(c.setValue('a'), isTrue);
      expect(c.setValue('a'), isFalse);
      expect(c.clear(), isTrue);
      expect(c.clear(), isFalse);
    });

    test('otp input', () {
      final c = OtpController();
      expect(c.setValue('12'), isTrue);
      expect(c.setValue('12'), isFalse);
      expect(c.clear(), isTrue);
      expect(c.clear(), isFalse);
    });

    test('token input', () {
      final c = TokenInputController();
      expect(c.setValue(const [TokenText('hi')]), isTrue);
      expect(c.setValue(const [TokenText('hi')]), isFalse);
      expect(c.clear(), isTrue);
      expect(c.clear(), isFalse);
    });

    test('command', () {
      final c = CommandController(const [
        CommandItem(
          'settings',
          'Settings',
          children: [CommandItem('theme', 'Theme')],
        ),
        CommandItem('a', 'A', children: [CommandItem('x', 'X')]),
      ]);
      expect(c.search('x'), isTrue);
      expect(c.search('x'), isFalse);
      expect(c.setPages(['settings']), isTrue);
      expect(c.back(), isTrue);
      expect(c.back(), isFalse);
      expect(c.setPages(['a']), isTrue);
      expect(c.setPages(['a']), isFalse);
    });

    test('drawer snap point', () {
      final c = DrawerController<void, void>(
        points: const [DrawerSnap.fraction(.5), DrawerSnap.fraction(1)],
      );
      expect(c.setSnap(const DrawerSnap.fraction(1)), isTrue);
      expect(c.setSnap(const DrawerSnap.fraction(1)), isFalse);
    });
  });

  group('controller verbs', () {
    test('date picker clears its value', () {
      final c = DatePickerController(initial: [DateTime(2026, 10, 16)]);
      expect(c.clear(), isTrue);
      expect(c.value, isEmpty);
      expect(c.clear(), isFalse);
    });
  });
}
