import 'package:test/test.dart';
import 'package:ui_sdk_core/src/list_input_step.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream listbox-keyboard.test.ts cases. Upstream's
/// listStep is listInputStep here: a last or first step is an edge step, and
/// the platform is passed as `apple` instead of a global setting.
void main() {
  group('listStep', () {
    Object? step(
      String key, {
      bool apple = true,
      bool control = false,
      bool meta = false,
      bool alt = false,
      bool shift = false,
    }) {
      final found = listInputStep(
        key,
        apple: apple,
        control: control,
        meta: meta,
        alt: alt,
        shift: shift,
      );
      if (found == null) return null;
      if (found.edge) return found.delta > 0 ? 'last' : 'first';
      return found.delta;
    }

    test('arrows step by one item', () {
      expect(step('ArrowDown'), 1);
      expect(step('ArrowUp'), -1);
    });

    test('Cmd with an arrow goes to the last or first item', () {
      expect(step('ArrowDown', meta: true), 'last');
      expect(step('ArrowUp', meta: true), 'first');
    });

    test('PageDown and PageUp step by a page', () {
      expect(step('PageDown'), 10);
      expect(step('PageUp'), -10);
    });

    test('Ctrl+N and Ctrl+P step by one item on Apple platforms only', () {
      expect(step('n', control: true), 1);
      expect(step('p', control: true), -1);
      expect(step('n', control: true, apple: false), isNull);
    });

    test('Ctrl+N with another modifier, and N alone, are no step', () {
      expect(step('n', control: true, shift: true), isNull);
      expect(step('n', control: true, alt: true), isNull);
      expect(step('n'), isNull);
    });

    test('Home, End and other keys are no step', () {
      expect(step('Home'), isNull);
      expect(step('End'), isNull);
      expect(step('Enter'), isNull);
    });
  });

  group('combobox list keys', () {
    const fruits = [
      SelectOption('apple', 'Apple'),
      SelectOption('banana', 'Banana'),
      SelectOption('cherry', 'Cherry'),
      SelectOption('date', 'Date'),
    ];
    ComboboxController open() => ComboboxController(fruits)..show();

    test('Ctrl+N and Ctrl+P move the highlight on Apple platforms', () {
      final c = open();
      c.handleKey('n', control: true, apple: true);
      c.handleKey('n', control: true, apple: true);
      expect(c.active, 'banana');
      c.handleKey('p', control: true, apple: true);
      expect(c.active, 'apple');
    });

    test('Ctrl+N moves nothing on other platforms', () {
      final c = open();
      expect(c.handleKey('n', control: true), isFalse);
      expect(c.active, isNull);
    });

    test('Ctrl+N opens a closed list on Apple platforms', () {
      final c = ComboboxController(fruits);
      c.handleKey('n', control: true, apple: true);
      expect(c.isOpen, isTrue);
    });

    test('Cmd with an arrow highlights the last or first item', () {
      final c = open();
      c.handleKey('ArrowDown', meta: true);
      expect(c.active, 'date');
      c.handleKey('ArrowUp', meta: true);
      expect(c.active, 'apple');
    });
  });
}
