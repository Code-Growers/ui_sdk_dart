@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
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

  // Ported from list-touch-press-blur.test.ts: some touch browsers, like iOS
  // in-app webviews, blur the field at the end of a tap on an item, before
  // the tap's click.
  final touchViews = <String, SuggestionsController Function()>{
    'Autocomplete': () => AutocompleteController(_items, initialOpen: true),
    'Combobox': () => ComboboxController(_items, initialOpen: true),
  };
  for (final MapEntry(key: name, value: create) in touchViews.entries) {
    Future<(SuggestionsController, web.HTMLInputElement, web.Element)> shown(
      ClientTester tester,
    ) async {
      final c = create();
      tester.pumpComponent(
        SdkCombobox(id: 'fw', label: 'Framework', controller: c),
      );
      await pumpEventQueue();
      field().focus();
      await pumpEventQueue();
      expect(c.isOpen, isTrue);
      return (c, field(), web.document.getElementById('fw-option-astro')!);
    }

    void press(String type, web.Element target, String kind) =>
        target.dispatchEvent(
          web.PointerEvent(
            type,
            web.PointerEventInit(
              bubbles: true,
              cancelable: true,
              pointerId: 1,
              pointerType: kind,
              isPrimary: true,
            ),
          ),
        );
    Future<void> wait() => Future<void>.delayed(Duration.zero);

    testClient(
      '$name: a tap on an item chooses it when the field loses focus before its click',
      (tester) async {
        final (c, input, astro) = await shown(tester);
        press('pointerdown', astro, 'touch');
        input.blur();
        await wait();
        expect(c.isOpen, isTrue);
        astro.dispatchEvent(
          web.MouseEvent('click', web.MouseEventInit(bubbles: true, detail: 1)),
        );
        await wait();
        expect(c.query, 'Astro');
      },
    );

    testClient(
      "$name: a touch press that turns into a scroll closes the list once it's canceled, choosing nothing",
      (tester) async {
        final (c, input, astro) = await shown(tester);
        press('pointerdown', astro, 'touch');
        input.blur();
        expect(c.isOpen, isTrue);
        press('pointercancel', astro, 'touch');
        await wait();
        await pumpEventQueue();
        expect(c.isOpen, isFalse);
        expect(c.query, '');
      },
    );

    testClient(
      '$name: focus that comes back to the field during a touch press keeps the list open',
      (tester) async {
        final (c, input, astro) = await shown(tester);
        press('pointerdown', astro, 'touch');
        input.blur();
        input.focus();
        press('pointercancel', astro, 'touch');
        await wait();
        await pumpEventQueue();
        expect(c.isOpen, isTrue);
      },
    );

    testClient(
      '$name: focus lost during a touch press that never ends closes the list a moment later',
      (tester) async {
        final (c, input, astro) = await shown(tester);
        press('pointerdown', astro, 'touch');
        input.blur();
        await Future<void>.delayed(const Duration(milliseconds: 500));
        expect(c.isOpen, isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 700));
        expect(c.isOpen, isFalse);
      },
    );

    testClient(
      '$name: focus lost during a mouse press closes the list at once',
      (tester) async {
        final (c, input, astro) = await shown(tester);
        press('pointerdown', astro, 'mouse');
        input.blur();
        expect(c.isOpen, isFalse);
      },
    );

    testClient('$name: focus lost with no press closes the list at once', (
      tester,
    ) async {
      final (c, input, _) = await shown(tester);
      input.blur();
      expect(c.isOpen, isFalse);
    });
  }

  // Ported from combobox-popup-input.test.ts.
  for (final inPopup in [true, false]) {
    testClient(
      'deleting the text of an input ${inPopup ? 'in' : 'outside'} the popup '
      '${inPopup ? 'keeps' : 'clears'} the selection after focus leaves',
      (tester) async {
        final c = ComboboxController(
          const [SelectOption('jp', 'Japan'), SelectOption('de', 'Germany')],
          initial: ['jp'],
        );
        tester.pumpComponent(
          div([
            SdkCombobox(
              id: 'country',
              label: 'Country',
              triggerLabel: inPopup ? 'Country' : null,
              inputInPopup: inPopup,
              controller: c,
            ),
            button(id: 'away', []),
          ]),
        );
        await pumpEventQueue();
        if (inPopup) {
          (web.document.getElementById('country-trigger') as web.HTMLElement)
              .click();
          await pumpEventQueue();
        }
        final input =
            web.document.getElementById('country-input') as web.HTMLInputElement
              ..focus();
        void type(String text) => input
          ..value = text
          ..dispatchEvent(
            web.InputEvent('input', web.InputEventInit(bubbles: true)),
          );
        if (inPopup) type('ger');
        type('');
        await pumpEventQueue();
        expect(c.formValue, inPopup ? 'jp' : isNull);
        (web.document.getElementById('away') as web.HTMLElement).focus();
        await pumpEventQueue();
        expect(c.isOpen, isFalse);
        expect(c.formValue, inPopup ? 'jp' : isNull);
      },
    );
  }
}
