import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the controller side of the pinned upstream listbox-root.test.ts
/// cases. The active option is the one that holds the tab stop.
void main() {
  const items = [
    SelectOption('basil', 'Basil'),
    SelectOption('cheese', 'Cheese'),
    SelectOption('olive', 'Olive', disabled: true),
    SelectOption('onion', 'Onion'),
  ];

  group('listbox', () {
    test(
      'before options bind, with nothing selected, the first enabled one claims the tab stop',
      () {
        final c = ListboxController(const [
          SelectOption('olive', 'Olive', disabled: true),
          SelectOption('onion', 'Onion'),
          SelectOption('basil', 'Basil'),
        ]);
        expect(c.active, 'onion');
      },
    );

    test('data items know their tab stop at once', () {
      expect(ListboxController(items, initial: ['onion']).active, 'onion');
      expect(ListboxController(items).active, 'basil');
    });

    test(
      'selection follows focus in a single list, and waits for a press with several',
      () {
        expect(ListboxController(items).automatic, isTrue);
        expect(ListboxController(items, multiple: true).automatic, isFalse);
        expect(
          ListboxController(items, multiple: true, automatic: true).automatic,
          isTrue,
        );
      },
    );

    test('a press chooses the option', () {
      final reasons = <ListboxReason>[];
      final c = ListboxController(
        items,
        onChange: (change) => reasons.add(change.reason),
      );
      c.press('cheese');
      expect(c.value, ['cheese']);
      expect(reasons.first, ListboxReason.itemPress);
    });

    test(
      'pressing the selected option keeps it, unless the listbox is deselectable',
      () {
        final kept = ListboxController(items, initial: ['cheese']);
        kept.press('cheese');
        expect(kept.value, ['cheese']);
        final cleared = ListboxController(
          items,
          initial: ['cheese'],
          deselectable: true,
        );
        cleared.press('cheese');
        expect(cleared.value, isEmpty);
      },
    );

    test("a disabled option can't be chosen", () {
      final c = ListboxController(items);
      c.press('olive');
      expect(c.value, isEmpty);
    });

    test(
      'presses without modifiers toggle with multiple, whatever the activation',
      () {
        for (final automatic in [false, true]) {
          final c = ListboxController(
            items,
            multiple: true,
            automatic: automatic,
            preserveSelectionOrder: true,
          );
          c.press('onion');
          c.press('basil');
          expect(c.value, ['onion', 'basil'], reason: 'automatic=$automatic');
          c.press('onion');
          expect(c.value, ['basil'], reason: 'automatic=$automatic');
        }
      },
    );

    test("a read-only listbox doesn't change", () {
      final c = ListboxController(items, readOnly: true, initial: ['basil']);
      c.press('cheese');
      c.setValue(['onion']);
      expect(c.value, ['basil']);
    });

    test('a canceled change keeps the value', () {
      final c = ListboxController(items, onChange: (change) => change.cancel());
      c.press('cheese');
      expect(c.value, isEmpty);
    });

    test('the controller sets, clears and selects every enabled item', () {
      final reasons = <ListboxReason>[];
      final c = ListboxController(
        items,
        multiple: true,
        onChange: (change) => reasons.add(change.reason),
      );
      final actions = c.observationActions();
      expect(actions['selectAll']!(const []), isTrue);
      expect(c.value, ['basil', 'cheese', 'onion']);
      expect(actions['clear']!(const []), isTrue);
      expect(c.value, isEmpty);
      c.setValue(['onion']);
      expect(c.value, ['onion']);
      expect(reasons.every((r) => r == ListboxReason.imperative), isTrue);
    });

    test('a form reset returns to the default value', () {
      final c = ListboxController(items, initial: ['basil']);
      c.press('onion');
      c.reset();
      expect(c.value, ['basil']);
    });
  });
}
