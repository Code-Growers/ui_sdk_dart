@TestOn('browser')
library;

import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

const _items = [
  SelectOption('astro', 'Astro'),
  SelectOption('next', 'Next.js'),
];

void main() {
  // Ported from list-named-by-field.test.ts: a list takes the name its field has.
  final views = <String, Component Function(String? labelledBy)>{
    'combobox': (labelledBy) => SdkCombobox(
      id: 'fw',
      label: 'Framework',
      labelledBy: labelledBy,
      controller: ComboboxController(_items, initialOpen: true),
    ),
    'autocomplete': (labelledBy) => SdkCombobox(
      id: 'fw',
      label: 'Framework',
      labelledBy: labelledBy,
      controller: AutocompleteController(_items, initialOpen: true),
    ),
    'command': (labelledBy) => SdkCommand(
      id: 'fw',
      label: 'Framework',
      labelledBy: labelledBy,
      controller: CommandController(const [
        CommandItem('astro', 'Astro'),
        CommandItem('next', 'Next.js'),
      ]),
    ),
  };
  web.Element list() => web.document.getElementById('fw-list')!;
  web.HTMLInputElement field() =>
      web.document.querySelector('[role=combobox]') as web.HTMLInputElement;

  for (final MapEntry(key: name, value: view) in views.entries) {
    testClient(
      "a $name list takes its field's aria-label, not the text typed in it",
      (tester) async {
        tester.pumpComponent(view(null));
        await pumpEventQueue();
        field()
          ..value = 'Ast'
          ..dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
        await pumpEventQueue();
        expect(field().getAttribute('aria-label'), 'Framework');
        expect(list().getAttribute('aria-label'), 'Framework');
        expect(list().hasAttribute('aria-labelledby'), isFalse);
      },
    );

    testClient('a $name list takes the ids that name its field', (
      tester,
    ) async {
      tester.pumpComponent(view('framework-heading'));
      await pumpEventQueue();
      final heading = web.document.body!.appendChild(
        web.document.createElement('h2'),
      ) as web.Element;
      heading.id = 'framework-heading';
      addTearDown(() => heading.remove());
      expect(field().getAttribute('aria-labelledby'), 'framework-heading');
      expect(list().getAttribute('aria-labelledby'), 'framework-heading');
    });
  }

  // Ported from combobox-chip-role.test.ts.
  testClient('a chip is a group named by its label', (tester) async {
    tester.pumpComponent(
      SdkCombobox(
        id: 'labels',
        label: 'Labels',
        controller: ComboboxController(
          const [SelectOption('perf', 'Performance')],
          multiple: true,
          initial: ['perf'],
        ),
      ),
    );
    await pumpEventQueue();
    final chip = web.document.querySelector('[data-value=perf]')!;
    expect(chip.getAttribute('role'), 'group');
    expect(chip.getAttribute('aria-label'), 'Performance');
  });
}
