@TestOn('browser')
library;

import 'dart:async';
import 'package:jaspr/dom.dart';
import 'package:universal_web/js_interop.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  for (final presentation in [
    PopupPresentation.sheet,
    PopupPresentation.popover,
  ]) {
    testClient(
      'modal ${presentation.name} filters the same options and restores the opener',
      (tester) async {
        final c = AutocompleteController(
          const [SelectOption('b', 'Bravo')],
          autoHighlight: true,
          openOnFocus: true,
        );
        tester.pumpComponent(
          SdkAutocomplete(
            id: 'sheet',
            label: 'Search',
            controller: c,
            presentation: presentation,
            modality: PopupModality.modal,
          ),
        );
        await pumpEventQueue();
        final anchor =
            web.document.getElementById('sheet-input') as web.HTMLInputElement;
        anchor.focus();
        if (!web.document.hasFocus())
          anchor.dispatchEvent(web.FocusEvent('focus'));
        await pumpEventQueue();
        final dialog = web.document.querySelector('#sheet dialog')!;
        for (var i = 0; i < 40 && !dialog.matches(':modal'); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
        }
        expect(c.isOpen, isTrue);
        expect(dialog.matches(':modal'), isTrue);
        expect(dialog.getAttribute('data-presentation'), presentation.name);
        final editor =
            web.document.getElementById('sheet-sheet-input')
                as web.HTMLInputElement;
        expect(web.document.activeElement, editor);
        editor.value = 'Br';
        editor.dispatchEvent(web.Event('input'));
        await pumpEventQueue();
        editor.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: 'Enter', bubbles: true),
          ),
        );
        await pumpEventQueue();
        expect(c.query, 'Bravo');
        expect(c.isOpen, isFalse);
        expect(dialog.matches(':modal'), isFalse);
        expect(web.document.activeElement, anchor);
      },
    );
  }
  testClient(
    'external form validates committed values and resets grouped multi-select',
    (tester) async {
      final c = ComboboxController(const [
        SelectOption('a', 'Alpha', group: 'Letters'),
        SelectOption('b', 'Beta', group: 'Letters'),
      ], multiple: true);
      tester.pumpComponent(
        div([
          form(id: 'order', []),
          SdkCombobox(
            id: 'codes',
            label: 'Codes',
            name: 'code',
            form: 'order',
            required: true,
            controller: c,
          ),
        ]),
      );
      await pumpEventQueue();
      final f = web.document.getElementById('order') as web.HTMLFormElement;
      expect(f.checkValidity(), isFalse);
      c.show();
      await pumpEventQueue();
      expect(
        web.document.querySelector('#codes [role=group]')?.textContent,
        contains('Letters'),
      );
      c.choose('b');
      c.choose('a');
      await pumpEventQueue();
      expect(f.checkValidity(), isTrue);
      expect(web.FormData(f).getAll('code').toDart.map((x) => x.dartify()), [
        'b',
        'a',
      ]);
      final chips = web.document.querySelectorAll(
        '#codes button[aria-label^="Remove "]',
      );
      expect(
        [for (var i = 0; i < chips.length; i++) chips.item(i)!.textContent],
        ['Beta', 'Alpha'],
      );
      f.reset();
      await pumpEventQueue();
      expect(c.selected, isEmpty);
      expect(f.checkValidity(), isFalse);
    },
  );
  testClient(
    'selecting a recent search submits its full label to the external form',
    (tester) async {
      final c = AutocompleteController(
        [],
        emptyItems: const [SelectOption('par', 'Paris')],
        openOnFocus: true,
        submitOnSelect: true,
      );
      final data = <Object?>[];
      tester.pumpComponent(
        div([
          form(
            id: 'search',
            events: {
              'submit': (e) {
                e.preventDefault();
                data.add(
                  web.FormData(
                    e.target as web.HTMLFormElement,
                  ).get('q')?.dartify(),
                );
              },
            },
            [],
          ),
          SdkAutocomplete(
            id: 'city',
            label: 'City',
            controller: c,
            form: 'search',
            name: 'q',
            required: true,
          ),
        ]),
      );
      await pumpEventQueue();
      final input =
          web.document.getElementById('city-input') as web.HTMLInputElement;
      input.focus();
      await pumpEventQueue();
      (web.document.getElementById('city-option-par') as web.HTMLElement)
          .click();
      await pumpEventQueue();
      expect(data, ['Paris']);
      expect(input.value, 'Paris');
    },
  );

  testClient(
    'IME commit loads suggestions and reports busy and result states',
    (tester) async {
      final result = Completer<OptionsPage<SelectOption>>();
      final queries = <String>[];
      final source = AsyncOptions<SelectOption>((text, _) {
        queries.add(text);
        return result.future;
      }, debounce: Duration.zero);
      final c = ComboboxController(
        [],
        autoHighlight: true,
        filter: SuggestionFilter.none,
      )..bindSource(source);
      tester.pumpComponent(
        SdkCombobox(id: 'combo', label: 'Cities', controller: c),
      );
      await pumpEventQueue();
      final input =
          web.document.getElementById('combo-input') as web.HTMLInputElement;
      final list = web.document.getElementById('combo-list')!;
      input.value = '東';
      input.dispatchEvent(
        web.InputEvent('input', web.InputEventInit(isComposing: true)),
      );
      await pumpEventQueue();
      expect(queries, isEmpty);
      input.dispatchEvent(web.Event('compositionend'));
      await pumpEventQueue();
      expect(queries, ['東']);
      expect(list.getAttribute('aria-busy'), 'true');
      result.complete(OptionsPage([const SelectOption('tokyo', '東京')]));
      await pumpEventQueue();
      expect(list.hasAttribute('aria-busy'), false);
      expect(input.getAttribute('aria-activedescendant'), 'combo-option-tokyo');
      expect(
        web.document.getElementById('combo-option-tokyo')?.textContent,
        '東京',
      );
      c.dispose();
    },
  );
}
