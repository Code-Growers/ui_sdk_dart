import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream combobox.test.ts headless cases.
void main() {
  const frameworks = [
    SelectOption('next', 'Next.js'),
    SelectOption('astro', 'Astro'),
  ];

  test('clearing empties the value and the text', () {
    final c = ComboboxController(frameworks, initial: ['astro']);
    expect(c.query, 'Astro');
    c.clear();
    expect(c.formValue, isNull);
    expect(c.query, '');
  });

  test('a canceled choice keeps the value and its label in the input', () {
    final c = ComboboxController(
      frameworks,
      initial: ['astro'],
      onChange: (change) => change.cancel(),
    );
    c.setQuery('ne');
    c.show();
    c.choose('next');
    expect(c.formValue, 'astro');
    c.dismiss();
    expect(c.query, 'Astro');
  });

  test("a canceled custom value puts the value's label back in the input", () {
    final c = ComboboxController(
      frameworks,
      initial: ['astro'],
      allowCustomValue: true,
      onChange: (change) => change.cancel(),
    );
    c.edit('Remix');
    c.dismiss(reason: SuggestionReason.focusOut);
    expect(c.formValue, 'astro');
    expect(c.query, 'Astro');
  });

  test('Escape brings back the value deleted last, not an earlier one', () {
    final c = ComboboxController(frameworks, initial: ['astro']);
    c.edit('');
    c.dismiss();
    c.setValue(['next']);
    c.edit('N');
    c.edit('');
    c.dismiss(escape: true);
    expect(c.formValue, 'next');
    expect(c.query, 'Next.js');
  });

  test('clearing with nothing selected still empties the text', () {
    final c = ComboboxController(frameworks);
    c.setQuery('ne');
    c.clear();
    expect(c.query, '');
  });

  test('a read-only combobox ignores clear', () {
    final c = ComboboxController(
      frameworks,
      initial: ['astro'],
      readOnly: true,
    );
    c.clear();
    expect(c.formValue, 'astro');
    expect(c.query, 'Astro');
  });

  test(
    'a value set before its items load shows their label once they arrive',
    () {
      final c = ComboboxController(
        const [],
        initial: ['astro'],
        controlled: true,
      );
      c.replaceOptions(frameworks);
      expect(c.query, 'Astro');
    },
  );

  test('a multiple combobox keeps its text when new items arrive', () {
    final c = ComboboxController(frameworks, multiple: true, keepQuery: true);
    c.setQuery('astro');
    c.show();
    c.choose('astro');
    expect(c.formValue, ['astro']);
    c.replaceOptions([...frameworks]);
    expect(c.query, 'astro');
  });

  test('a canceled clear keeps the value and its label in the input', () {
    final c = ComboboxController(
      frameworks,
      initial: ['astro'],
      onChange: (change) => change.cancel(),
    );
    c.pressClear();
    expect(c.formValue, 'astro');
    expect(c.query, 'Astro');
  });

  test(
    'Escape after deleting the text brings the value back with the reason escape-key',
    () {
      final reasons = <ListboxReason>[];
      final c = ComboboxController(
        frameworks,
        initial: ['astro'],
        onChange: (change) => reasons.add(change.reason),
      );
      c.edit('');
      expect(c.formValue, isNull);
      c.dismiss(escape: true);
      expect(c.formValue, 'astro');
      expect(c.query, 'Astro');
      expect(reasons, [ListboxReason.inputChange, ListboxReason.escapeKey]);
    },
  );

  test('Escape after clearing keeps the value cleared', () {
    final c = ComboboxController(frameworks, initial: ['astro']);
    c.edit('');
    c.edit('N');
    c.pressClear();
    c.edit('N');
    c.dismiss(escape: true);
    expect(c.formValue, isNull);
  });

  test('resolving after the list closed and reopened leaves it open', () async {
    final save = Completer<void>();
    final c = ComboboxController(frameworks, onCreate: (_) => save.future);
    c.edit('Kiwi');
    expect(c.create(), isTrue);
    c.dismiss(imperative: true);
    c.show();
    save.complete();
    await pumpEventQueue();
    expect(c.isOpen, isTrue);
  });

  test('with multiple, text typed while it was pending stays', () async {
    final save = Completer<void>();
    final c = ComboboxController(
      frameworks,
      multiple: true,
      onCreate: (_) => save.future,
    );
    c.edit('Kiwi');
    expect(c.create(), isTrue);
    c.edit('Ast');
    save.complete();
    await pumpEventQueue();
    expect(c.query, 'Ast');
  });

  // Ported from upstream (#1980).
  test('a selected item renamed while its value stays shows its new label', () {
    final c = ComboboxController(
      const [SelectOption('a', 'Run A')],
      initial: ['a'],
    );
    expect(c.query, 'Run A');
    c.replaceOptions(const [SelectOption('a', 'Renamed')]);
    expect(c.query, 'Renamed');
    expect(c.selectedOptions.single.label, 'Renamed');
  });

  test('renaming the selected item keeps the text the user typed', () {
    final c = ComboboxController(frameworks, initial: ['astro']);
    c.edit('Ast');
    c.replaceOptions([frameworks[0], const SelectOption('astro', 'Astro 5')]);
    expect(c.query, 'Ast');
  });

  test(
    'a controlled primitive shows the new label its items give its value',
    () {
      final instance = comboboxPrimitive.create(
        const SdkComboboxOptions.declarative(
          id: 'c',
          items: [SelectOption('a', 'Run A')],
          value: ['a'],
        ),
      );
      addTearDown(instance.dispose);
      expect(instance.api.controller.query, 'Run A');
      instance.updateOptions(
        const SdkComboboxOptions.declarative(
          id: 'c',
          items: [SelectOption('a', 'Renamed')],
          value: ['a'],
        ),
      );
      expect(instance.api.controller.query, 'Renamed');
    },
  );
}
