@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:universal_web/js_interop.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  for (final popupEditor in [false, true]) {
    testClient(
      'a combobox field names the entry control and its list (popup=$popupEditor)',
      (tester) async {
        final c = ComboboxController(const [SelectOption('a', 'Almond')]);
        tester.pumpComponent(
          SdkField(
            id: 'nuts',
            label: 'Destination',
            description: 'Where the order goes',
            invalid: true,
            builder: (field) => SdkCombobox(
              id: field.id,
              label: 'Search destinations',
              inputInPopup: popupEditor,
              controller: c,
            ),
          ),
        );
        await pumpEventQueue();
        final doc = web.document;
        final control = doc.getElementById(
          popupEditor ? 'nuts-trigger' : 'nuts-input',
        ) as web.HTMLElement;
        expect(control.getAttribute('aria-labelledby'), contains('nuts-label'));
        expect(control.getAttribute('aria-describedby'), 'nuts-description');
        expect(control.getAttribute('aria-invalid'), 'true');
        (doc.getElementById('nuts-label') as web.HTMLElement).click();
        expect(doc.activeElement, control);
        expect(c.isOpen, isFalse);
        c.show();
        await pumpEventQueue();
        final editor = doc.getElementById('nuts-input') as web.HTMLElement;
        if (popupEditor) {
          expect(editor.getAttribute('aria-labelledby'), isNull);
          expect(editor.getAttribute('aria-describedby'), isNull);
        }
        editor.setAttribute('aria-label', 'Renamed');
        editor.removeAttribute('aria-labelledby');
        await pumpEventQueue();
        expect(
          doc.getElementById('nuts-list')!.getAttribute('aria-label'),
          'Renamed',
        );
      },
    );
  }

  for (final presentation in [
    PopupPresentation.popover,
    PopupPresentation.sheet,
  ]) {
    testClient(
      'a popup editor opens from the tab stop and validates the closed field ($presentation)',
      (tester) async {
        final c = ComboboxController(
          const [SelectOption('a', 'Almond'), SelectOption('b', 'Brazil')],
          initial: ['b'],
        );
        tester.pumpComponent(
          div([
            form(id: 'form', []),
            div(id: 'portal', []),
            SdkCombobox(
              id: 'nuts',
              label: 'Nuts',
              triggerLabel: 'Choose nuts',
              form: 'form',
              name: 'nut',
              required: true,
              controller: c,
              inputInPopup: true,
              presentation: presentation,
              container: '#portal',
              valueBuilder: (selection) => span([
                .text(selection.label.isEmpty ? 'Choose' : selection.label),
              ]),
            ),
          ]),
        );
        await pumpEventQueue();
        final outer =
            web.document.getElementById('form') as web.HTMLFormElement;
        final trigger = web.document.getElementById(
          'nuts-trigger',
        ) as web.HTMLButtonElement;
        web.HTMLInputElement? editor() =>
            web.document.getElementById('nuts-input') as web.HTMLInputElement?;
        expect(editor(), isNull);
        expect(trigger.tabIndex, 0);
        expect(trigger.textContent, 'Brazil');
        expect(outer.checkValidity(), true);
        trigger.focus();
        trigger.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(
              key: 'ArrowDown',
              bubbles: true,
              cancelable: true,
            ),
          ),
        );
        await pumpEventQueue();
        expect(web.document.activeElement, editor());
        expect(editor()!.closest('#portal'), isNotNull);
        editor()!.value = 'Al';
        editor()!.dispatchEvent(
          web.Event('input', web.EventInit(bubbles: true)),
        );
        await pumpEventQueue();
        (web.document.getElementById('nuts-option-a') as web.HTMLElement)
            .click();
        await pumpEventQueue();
        expect(c.isOpen, false);
        expect(web.document.activeElement, trigger);
        expect(trigger.textContent, 'Almond');
        expect((web.FormData(outer).get('nut') as JSString).toDart, 'a');
        c.clear();
        await pumpEventQueue();
        expect(outer.checkValidity(), false);
        outer.reset();
        await pumpEventQueue();
        expect(outer.checkValidity(), true);
        expect(trigger.textContent, 'Brazil');
        expect((web.FormData(outer).get('nut') as JSString).toDart, 'b');
      },
    );
  }

  for (final portal in [false, true]) {
    testClient(
      'focus moves into popup content and offers one cancellable close when leaving (portal=$portal)',
      (tester) async {
        final reasons = <SuggestionReason>[];
        var veto = true;
        final c = ComboboxController(
          const [SelectOption('a', 'Almond')],
          onOpenChange: (event) {
            if (!event.value) {
              reasons.add(event.reason);
              if (veto) event.cancel();
            }
          },
        );
        tester.pumpComponent(
          div([
            div(id: 'portal', []),
            SdkCombobox(
              id: 'choice',
              container: portal ? '#portal' : null,
              label: 'Choice',
              controller: c,
              header: input(id: 'in-panel', type: InputType.text),
            ),
            input(id: 'elsewhere', type: InputType.text),
          ]),
        );
        await pumpEventQueue();
        web.HTMLInputElement field(String id) =>
            web.document.getElementById(id) as web.HTMLInputElement;
        field('choice-input').focus();
        field('choice-input').click();
        await pumpEventQueue();
        void move(String from, String to) {
          field(to).focus();
          if (!web.document.hasFocus()) {
            field(from).dispatchEvent(
              web.FocusEvent(
                'focusout',
                web.FocusEventInit(relatedTarget: field(to), bubbles: true),
              ),
            );
          }
        }

        move('choice-input', 'in-panel');
        expect(reasons, isEmpty);
        move('in-panel', 'elsewhere');
        expect(reasons, [SuggestionReason.focusOut]);
        expect(c.isOpen, true);
        veto = false;
        field('choice-input').focus();
        move('choice-input', 'elsewhere');
        expect(reasons, [SuggestionReason.focusOut, SuggestionReason.focusOut]);
        expect(c.isOpen, false);
      },
    );
  }
  testClient(
    'creating from the editor exposes pending state and keeps newer text',
    (tester) async {
      final save = Completer<void>();
      final queries = <String>[];
      final c = ComboboxController(
        const [],
        multiple: true,
        createMinLength: 2,
        onCreate: (query) {
          queries.add(query);
          return save.future;
        },
      );
      tester.pumpComponent(
        SdkCombobox(
          id: 'tags',
          label: 'Tags',
          controller: c,
          pendingAnnouncement: 'Saving tag',
        ),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('tags-input') as web.HTMLInputElement;
      void type(String text) {
        editor.value = text;
        editor.dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
      }

      web.HTMLElement? row() =>
          web.document.querySelector('[data-slot=create]') as web.HTMLElement?;
      type('a');
      await pumpEventQueue();
      expect(row(), isNull);
      type('abc');
      await pumpEventQueue();
      expect(row()!.getAttribute('role'), 'option');
      expect(row()!.textContent, 'Create “abc”');
      row()!.click();
      await pumpEventQueue();
      expect(row()!.getAttribute('aria-busy'), 'true');
      expect(row()!.getAttribute('aria-disabled'), 'true');
      row()!.click();
      expect(queries, ['abc']);
      await Future<void>.delayed(const Duration(milliseconds: 1150));
      expect(
        web.document.querySelector('[data-slot=create-status]')?.textContent,
        'Saving tag',
      );
      type('abcd');
      save.complete();
      await pumpEventQueue();
      expect(editor.value, 'abcd');
      expect(row()!.hasAttribute('data-pending'), false);
      expect(
        web.document.querySelector('[data-slot=create-status]')?.textContent,
        isEmpty,
      );
    },
  );

  testClient(
    'native labels leave the Combobox closed while direct editor clicks open it',
    (tester) async {
      final c = ComboboxController(const [SelectOption('a', 'Almond')]);
      final nested = ComboboxController(const [SelectOption('b', 'Brazil')]);
      tester.pumpComponent(
        div([
          label(htmlFor: 'nuts-input', [
            span(id: 'caption', [.text('Nuts')]),
          ]),
          SdkCombobox(id: 'nuts', label: 'Nuts', controller: c),
          label([
            SdkCombobox(id: 'nested', label: 'Nested', controller: nested),
          ]),
        ]),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('nuts-input') as web.HTMLInputElement;
      final caption = web.document.getElementById('caption') as web.HTMLElement;
      caption.click();
      await pumpEventQueue();
      expect(c.isOpen, false);
      editor.click();
      expect(c.isOpen, true);
      c.dismiss();
      await pumpEventQueue();
      final nestedEditor =
          web.document.getElementById('nested-input') as web.HTMLInputElement;
      nestedEditor.click();
      expect(nested.isOpen, true);
    },
  );

  testClient(
    'overflow chips track container size, preserve values and skip hidden keyboard targets',
    (tester) async {
      final style = web.document.createElement('style') as web.HTMLStyleElement;
      style.textContent = '#tags-chips {column-gap:4px} #tags-chips > [data-value] {width:50px} #tags-chips > [data-slot=chips-overflow] {width:40px}';
      web.document.head!.append(style);
      addTearDown(() => style.remove());
      final c = ComboboxController(
        const [
          SelectOption('a', 'Alpha'),
          SelectOption('b', 'Beta'),
          SelectOption('c', 'Charlie'),
        ],
        multiple: true,
        initial: ['a', 'b', 'c'],
      );
      tester.pumpComponent(
        form(
          id: 'outer',
          attributes: {'style': 'width:300px'},
          [
            SdkCombobox(
              id: 'tags',
              label: 'Tags',
              name: 'tags',
              controller: c,
              collapseChips: true,
              chipsOverflowLabel: (labels) => labels.join(', '),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final outer = web.document.getElementById('outer') as web.HTMLFormElement;
      final editor =
          web.document.getElementById('tags-input') as web.HTMLInputElement;
      final toolbar = web.document.getElementById('tags-chips')!;
      final overflow = toolbar.querySelector(
        '[data-slot=chips-overflow]',
      ) as web.HTMLElement;
      Future<void> size(int width, int expected) async {
        outer.style.width = '${width}px';
        for (var i = 0; i < 80; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          if (toolbar.getAttribute('data-visible-chips') == '$expected') break;
        }
        expect(toolbar.getAttribute('data-visible-chips'), '$expected');
        expect(
          toolbar.querySelectorAll('[data-value]:not([hidden])').length,
          expected,
        );
      }

      void press(String key) => web.document.activeElement!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
        ),
      );
      await size(300, 3);
      expect(overflow.hidden, true);
      web.PointerEvent pointer() => web.PointerEvent(
        'pointerdown',
        web.PointerEventInit(bubbles: true, cancelable: true),
      );
      final chip = toolbar.querySelector('[data-value]') as web.HTMLElement;
      chip.focus();
      chip.dispatchEvent(pointer());
      expect(web.document.activeElement, chip);
      final blank = pointer();
      toolbar.dispatchEvent(blank);
      expect(blank.defaultPrevented, true);
      expect(web.document.activeElement, editor);
      expect(c.isOpen, false);
      await size(220, 2);
      expect(overflow.textContent, 'Charlie');
      expect(web.FormData(outer).getAll('tags').toDart.length, 3);
      editor.focus();
      press('ArrowLeft');
      expect(web.document.activeElement?.id, 'tags-chip-b');
      c.setValue(['c', 'a', 'b']);
      await pumpEventQueue();
      expect(web.document.activeElement, editor);
      press('ArrowLeft');
      expect(web.document.activeElement?.id, 'tags-chip-a');
      await size(140, 0);
      expect(web.document.activeElement, editor);
      expect(overflow.textContent, 'Charlie, Alpha, Beta');
      press('ArrowLeft');
      expect(web.document.activeElement, editor);
      c.setValue(['c', 'a']);
      await size(300, 2);
      expect(overflow.hidden, true);
      press('ArrowLeft');
      expect(web.document.activeElement?.id, 'tags-chip-a');
      press('Delete');
      await size(300, 1);
      expect(c.selected, ['c']);
    },
  );

  testClient(
    'custom value content follows committed chips and refreshed labels',
    (tester) async {
      final c = ComboboxController(
        const [SelectOption('a', 'Alpha'), SelectOption('b', 'Beta')],
        multiple: true,
        initial: ['b', 'a'],
      );
      tester.pumpComponent(
        SdkCombobox(
          id: 'city',
          label: 'City',
          controller: c,
          maxLabels: 1,
          valueBuilder: (value) => span(id: 'summary', [.text(value.label)]),
        ),
      );
      await pumpEventQueue();
      String? summary() => web.document.getElementById('summary')?.textContent;
      expect(summary(), 'Beta and 1 more');
      c.replaceOptions(const [SelectOption('b', 'Bravo')]);
      await pumpEventQueue();
      expect(summary(), 'Bravo and 1 more');
      c.remove('b');
      await pumpEventQueue();
      expect(summary(), 'Alpha');
    },
  );

  testClient(
    'chip toolbars follow field label changes and preserve an authored name',
    (tester) async {
      final c = ComboboxController(
        const [SelectOption('a', 'Alpha')],
        multiple: true,
        initial: ['a'],
      );
      tester.pumpComponent(
        div([
          span(id: 'field-name', [.text('Recipients')]),
          span(id: 'chip-name', [.text('Selected recipients')]),
          for (final id in ['inherited', 'text', 'reference'])
            SdkCombobox(
              id: id,
              label: 'Names',
              controller: c,
              labelledBy: 'field-name',
              chipsLabel: id == 'text' ? 'Selection' : null,
              chipsLabelledBy: id == 'reference' ? 'chip-name' : null,
            ),
        ]),
      );
      await pumpEventQueue();
      web.Element toolbar(String id) =>
          web.document.querySelector('#$id [role=toolbar]')!;
      expect(
        toolbar('inherited').getAttribute('aria-orientation'),
        'horizontal',
      );
      expect(
        toolbar('inherited').getAttribute('aria-labelledby'),
        'field-name',
      );
      expect(toolbar('text').getAttribute('aria-label'), 'Selection');
      expect(toolbar('text').hasAttribute('aria-labelledby'), false);
      expect(toolbar('reference').getAttribute('aria-labelledby'), 'chip-name');
      for (final id in ['inherited', 'text', 'reference']) {
        web.document.getElementById('$id-input')!
          ..setAttribute('aria-label', 'People')
          ..removeAttribute('aria-labelledby');
      }
      await pumpEventQueue();
      expect(toolbar('inherited').hasAttribute('aria-labelledby'), false);
      expect(toolbar('inherited').getAttribute('aria-label'), 'People');
      expect(toolbar('text').getAttribute('aria-label'), 'Selection');
      expect(toolbar('reference').getAttribute('aria-labelledby'), 'chip-name');
    },
  );

  testClient(
    'opening and programmatic highlights reveal their row within the popup',
    (tester) async {
      final c = ComboboxController(
        [for (var i = 0; i < 100; i++) SelectOption('$i', 'Option $i')],
        initial: ['95'],
        autoHighlightMode: ComboboxAutoHighlight.selected,
      );
      tester.pumpComponent(
        SdkCombobox(
          id: 'city',
          label: 'City',
          controller: c,
          optionBuilder: (row, _, _) =>
              div(attributes: {'style': 'height:28px'}, [.text(row.label)]),
        ),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('city-input') as web.HTMLInputElement;
      editor.focus();
      final pageOffset = web.window.scrollY;
      c.show();
      await pumpEventQueue();
      final popup = web.document.querySelector(
        '[data-slot=choice-popup]',
      ) as web.HTMLElement;
      void expectVisible(String key) {
        final item = web.document
            .getElementById('city-option-$key')!
            .getBoundingClientRect();
        final box = popup.getBoundingClientRect();
        expect(item.top, greaterThanOrEqualTo(box.top - 1));
        expect(item.bottom, lessThanOrEqualTo(box.bottom + 1));
        expect(web.window.scrollY, pageOffset);
        expect(web.document.activeElement, editor);
      }

      expectVisible('95');
      expect(popup.scrollTop, greaterThan(0));
      c.highlight('2');
      await pumpEventQueue();
      expectVisible('2');
      final offset = popup.scrollTop;
      c.highlight('3');
      await pumpEventQueue();
      expect(popup.scrollTop, offset);
      c.highlight(null);
      await pumpEventQueue();
      expect(editor.hasAttribute('aria-activedescendant'), false);
    },
  );

  testClient(
    'chip removal announces the configured message in its owning document',
    (tester) async {
      final c = ComboboxController(
        const [SelectOption('a', 'Alpha'), SelectOption('b', 'Beta')],
        initial: ['a', 'b'],
        multiple: true,
      );
      tester.pumpComponent(
        SdkCombobox(
          id: 'city',
          label: 'City',
          controller: c,
          removalAnnouncement: (label) =>
              label == 'Beta' ? 'Removed city Beta' : null,
        ),
      );
      await pumpEventQueue();
      (web.document.querySelector(
        '#city-chip-b button',
      ) as web.HTMLButtonElement).click();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      final status = web.document.querySelector('[data-ui-sdk-announcer=""]');
      expect(status?.textContent, 'Removed city Beta');
      c.remove('a');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(status?.textContent, 'Removed city Beta');
    },
  );

  for (final rtl in [true, false]) {
    testClient(
      'chip navigation follows the caret and reading direction (rtl=$rtl)',
      (tester) async {
        final requests = <ListboxReason>[];
        var veto = true;
        final c = ComboboxController(
          const [SelectOption('a', 'Alpha'), SelectOption('b', 'Beta')],
          multiple: true,
          initial: ['a', 'b'],
          initialQuery: 'ab',
          onChange: (event) {
            requests.add(event.reason);
            if (veto) event.cancel();
          },
        );
        tester.pumpComponent(
          div(
            attributes: {'dir': rtl ? 'rtl' : 'ltr'},
            [
              SdkCombobox(id: 'city', label: 'City', controller: c),
              input(id: 'outside'),
            ],
          ),
        );
        await pumpEventQueue();
        final editor =
            web.document.getElementById('city-input') as web.HTMLInputElement;
        final back = rtl ? 'ArrowRight' : 'ArrowLeft',
            forward = rtl ? 'ArrowLeft' : 'ArrowRight';
        void press(String key) => web.document.activeElement!.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
          ),
        );
        editor.focus();
        c.show();
        editor.setSelectionRange(0, 1);
        press(back);
        expect(web.document.activeElement, editor);
        editor.setSelectionRange(0, 0);
        press(back);
        expect(web.document.activeElement?.id, 'city-chip-b');
        expect(c.isOpen, true);
        press(back);
        expect(web.document.activeElement?.id, 'city-chip-a');
        press('Delete');
        expect(c.selected, ['a', 'b']);
        expect(web.document.activeElement?.id, 'city-chip-b');
        press(forward);
        expect(web.document.activeElement, editor);
        press(back);
        veto = false;
        press('Backspace');
        await pumpEventQueue();
        expect(c.selected, ['a']);
        expect(web.document.activeElement?.id, 'city-chip-a');
        press('Escape');
        expect(web.document.activeElement, editor);
        expect(c.isOpen, true);
        press(back);
        (web.document.getElementById('outside') as web.HTMLInputElement)
            .focus();
        if (c.isOpen && !web.document.hasFocus()) {
          web.document
              .getElementById('city-chip-a')!
              .dispatchEvent(
                web.FocusEvent(
                  'focusout',
                  web.FocusEventInit(
                    relatedTarget: web.document.getElementById('outside'),
                    bubbles: true,
                  ),
                ),
              );
        }
        expect(c.isOpen, false);
        expect(requests, List.filled(2, ListboxReason.removePress));
      },
    );
  }

  testClient(
    'opening highlights the selected row while the editor keeps DOM focus',
    (tester) async {
      final c = ComboboxController(
        const [SelectOption('a', 'Alpha'), SelectOption('b', 'Beta')],
        initial: ['b'],
        autoHighlightMode: ComboboxAutoHighlight.selected,
      );
      tester.pumpComponent(
        SdkCombobox(id: 'city', label: 'City', controller: c),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('city-input') as web.HTMLInputElement;
      editor.focus();
      void key(String value) => editor.dispatchEvent(
        web.KeyboardEvent('keydown', web.KeyboardEventInit(key: value)),
      );
      key('ArrowDown');
      await pumpEventQueue();
      expect(web.document.activeElement, editor);
      expect(editor.getAttribute('aria-activedescendant'), 'city-option-b');
      key('ArrowDown');
      await pumpEventQueue();
      expect(editor.getAttribute('aria-activedescendant'), 'city-option-a');
      expect(editor.value, 'Beta');
      key('Enter');
      await pumpEventQueue();
      expect(editor.value, 'Alpha');
    },
  );

  testClient(
    'deleting the selected label removes its form value until Escape',
    (tester) async {
      final c = ComboboxController(
        const [SelectOption('a', 'Alpha')],
        initial: ['a'],
      );
      tester.pumpComponent(
        form(id: 'city-form', [
          SdkCombobox(id: 'city', label: 'City', controller: c, name: 'city'),
        ]),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('city-input') as web.HTMLInputElement;
      final owner =
          web.document.getElementById('city-form') as web.HTMLFormElement;
      editor.focus();
      editor.value = '';
      editor.dispatchEvent(web.Event('input'));
      await pumpEventQueue();
      expect(web.FormData(owner).has('city'), false);
      editor.dispatchEvent(
        web.KeyboardEvent('keydown', web.KeyboardEventInit(key: 'Escape')),
      );
      await pumpEventQueue();
      expect(editor.value, 'Alpha');
      expect(web.FormData(owner).get('city')?.dartify(), 'a');
    },
  );
  for (final autocomplete in [true, false]) {
    testClient(
      'clear button empties the editor and form (autocomplete=$autocomplete)',
      (tester) async {
        final reasons = <SuggestionReason>[];
        void onQuery(QueryChange<SuggestionReason> event) =>
            reasons.add(event.reason);
        const rows = [SelectOption('a', 'Alpha')];
        final c = autocomplete
            ? AutocompleteController(
                rows,
                initial: 'Alpha',
                onQueryChange: onQuery,
              )
            : ComboboxController(rows, initial: ['a'], onQueryChange: onQuery);
        tester.pumpComponent(
          form(id: 'city-form', [
            SdkCombobox(
              id: 'city',
              label: 'City',
              clearLabel: 'Clear city',
              controller: c,
              name: 'city',
            ),
          ]),
        );
        await pumpEventQueue();
        final button =
            web.document.getElementById('city-clear') as web.HTMLButtonElement;
        expect(button.type, 'button');
        expect(button.tabIndex, autocomplete ? -1 : 0);
        button.click();
        await pumpEventQueue();
        expect(
          web.document.activeElement,
          web.document.getElementById('city-input'),
        );
        expect(web.document.getElementById('city-clear'), isNull);
        final formElement =
            web.document.getElementById('city-form') as web.HTMLFormElement;
        expect(
          web.FormData(formElement).get('city')?.dartify(),
          autocomplete ? '' : null,
        );
        expect(c.query, isEmpty);
        expect(c.hasValue, false);
        expect(reasons, [SuggestionReason.clearPress]);
      },
    );
  }
  for (final autocomplete in [false, true]) {
    testClient(
      'adjacent trigger toggles the editor once (autocomplete=$autocomplete)',
      (tester) async {
        final requests = <SuggestionReason>[];
        var veto = true;
        void onOpen(ValueChange<bool, SuggestionReason> event) {
          requests.add(event.reason);
          if (veto) event.cancel();
        }

        const items = [SelectOption('a', 'Alpha'), SelectOption('b', 'Beta')];
        final c = autocomplete
            ? AutocompleteController(
                items,
                openOnFocus: true,
                onOpenChange: onOpen,
              )
            : ComboboxController(items, onOpenChange: onOpen);
        tester.pumpComponent(
          form([
            SdkCombobox(
              id: 'city',
              label: 'City',
              triggerLabel: 'Show cities',
              controller: c,
            ),
          ]),
        );
        await pumpEventQueue();
        final button = web.document.getElementById(
          'city-trigger',
        ) as web.HTMLButtonElement;
        final editor = web.document.getElementById('city-input');
        expect(button.type, 'button');
        expect(button.tabIndex, -1);
        expect(button.hasAttribute('aria-controls'), false);
        button.click();
        await pumpEventQueue();
        expect(c.isOpen, false);
        expect(requests, [SuggestionReason.triggerPress]);
        expect(web.document.activeElement, editor);
        veto = false;
        if (autocomplete) {
          button.click();
        } else {
          button.focus();
          button.dispatchEvent(
            web.KeyboardEvent(
              'keydown',
              web.KeyboardEventInit(key: 'ArrowUp', cancelable: true),
            ),
          );
        }
        await pumpEventQueue();
        expect(c.isOpen, true);
        expect(web.document.activeElement, editor);
        if (!autocomplete) expect(c.active, 'b');
        expect(button.getAttribute('aria-expanded'), 'true');
        expect(button.getAttribute('aria-controls'), 'city-list');
        button.click();
        await pumpEventQueue();
        expect(c.isOpen, false);
        expect(button.getAttribute('aria-expanded'), 'false');
        expect(button.hasAttribute('aria-controls'), false);
        expect(requests, List.filled(3, SuggestionReason.triggerPress));
      },
    );
  }
  testClient(
    'composition holds local suggestions and Hangul filters immediately',
    (tester) async {
      final changes = <(String, bool)>[];
      final c = AutocompleteController(const [
        SelectOption('ja', '東京'),
        SelectOption('ko', '가방'),
        SelectOption('en', 'London'),
      ], onQueryChange: (event) => changes.add((event.value, event.composing)));
      tester.pumpComponent(
        SdkAutocomplete(id: 'ime', label: 'Search', controller: c),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('ime-input') as web.HTMLInputElement;
      void edit(String text, {bool composing = false}) {
        editor.value = text;
        editor.dispatchEvent(
          web.InputEvent(
            'input',
            web.InputEventInit(
              data: text,
              inputType: composing ? 'insertCompositionText' : 'insertText',
              isComposing: composing,
            ),
          ),
        );
      }

      edit('Lon');
      edit('東', composing: true);
      await pumpEventQueue();
      expect(editor.value, '東');
      expect(web.document.getElementById('ime-option-en'), isNotNull);
      expect(web.document.getElementById('ime-option-ja'), isNull);
      editor.dispatchEvent(web.Event('compositionend'));
      await pumpEventQueue();
      expect(web.document.getElementById('ime-option-ja'), isNotNull);
      edit('가', composing: true);
      await pumpEventQueue();
      expect(web.document.getElementById('ime-option-ko'), isNotNull);
      editor.dispatchEvent(web.Event('compositionend'));
      expect(changes, [
        ('Lon', false),
        ('東', true),
        ('東', false),
        ('가', false),
      ]);
    },
  );

  testClient(
    'inline typing selects only the suffix and accepts caret navigation',
    (tester) async {
      final c = AutocompleteController(const [
        SelectOption('id', 'Bravo'),
        SelectOption('2', 'Brisk'),
      ], inlineComplete: true);
      tester.pumpComponent(
        SdkAutocomplete(id: 'search', label: 'Search', controller: c),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('search-input') as web.HTMLInputElement;
      editor.focus();
      void edit(
        String text,
        String kind, {
        int? caret,
        bool composing = false,
      }) {
        editor.value = text;
        editor.setSelectionRange(caret ?? text.length, caret ?? text.length);
        editor.dispatchEvent(
          web.InputEvent(
            'input',
            web.InputEventInit(
              inputType: kind,
              isComposing: composing,
              bubbles: true,
            ),
          ),
        );
      }

      void press(String key) => editor.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
        ),
      );
      edit('br', 'insertText');
      await pumpEventQueue();
      expect(editor.value, 'bravo');
      expect([editor.selectionStart, editor.selectionEnd], [2, 5]);
      press('ArrowDown');
      await pumpEventQueue();
      expect(editor.value, 'Brisk');
      expect([editor.selectionStart, editor.selectionEnd], [2, 5]);
      press('End');
      press('Escape');
      await pumpEventQueue();
      expect(editor.value, 'Brisk');
      for (final kind in ['deleteContentBackward', 'insertReplacementText']) {
        edit('br', kind);
        expect(editor.value, 'br');
      }
      edit('br', 'insertText', caret: 1);
      expect(editor.value, 'br');
      edit('br', 'insertCompositionText', composing: true);
      expect(editor.value, 'br');
      edit('b', 'insertText');
      press('Escape');
      await pumpEventQueue();
      expect(editor.value, 'b');
    },
  );

  testClient(
    'controlled sheet selects the suffix when the owner accepts the text',
    (tester) async {
      String? requested;
      final c = AutocompleteController(
        const [SelectOption('one', 'Bravo')],
        controlledValue: '',
        inlineComplete: true,
        openOnFocus: true,
        onQueryChange: (event) => requested = event.value,
      );
      tester.pumpComponent(
        SdkAutocomplete(
          id: 'controlled',
          label: 'Search',
          controller: c,
          presentation: PopupPresentation.sheet,
        ),
      );
      await pumpEventQueue();
      c.show();
      await pumpEventQueue();
      final editor = web.document.getElementById(
        'controlled-sheet-input',
      ) as web.HTMLInputElement;
      editor.value = 'b';
      editor.setSelectionRange(1, 1);
      editor.dispatchEvent(
        web.InputEvent(
          'input',
          web.InputEventInit(inputType: 'insertText', bubbles: true),
        ),
      );
      expect(editor.value, '');
      expect(requested, 'bravo');
      c.syncValue(requested!);
      await pumpEventQueue();
      expect(editor.value, 'bravo');
      expect([editor.selectionStart, editor.selectionEnd], [1, 5]);
    },
  );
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
        if (!web.document.hasFocus()) {
          anchor.dispatchEvent(web.FocusEvent('focus'));
        }
        await pumpEventQueue();
        final dialog = web.document.querySelector('#sheet dialog')!;
        for (var i = 0; i < 40 && !dialog.matches(':modal'); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
        }
        expect(c.isOpen, isTrue);
        expect(dialog.matches(':modal'), isTrue);
        expect(dialog.getAttribute('data-presentation'), presentation.name);
        final editor = web.document.getElementById(
          'sheet-sheet-input',
        ) as web.HTMLInputElement;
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
  for (final controlled in [false, true]) {
    testClient(
      'selecting a recent search submits its full label to the external form (controlled=$controlled)',
      (tester) async {
        final c = AutocompleteController(
          [],
          emptyItems: const [SelectOption('par', 'Paris')],
          controlledValue: controlled ? '' : null,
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
                    web.FormData(e.target as web.HTMLFormElement)
                        .get('q')
                        ?.dartify(),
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
        // Headless Firefox updates activeElement in a background test frame
        // without delivering the focus event.
        if (!web.document.hasFocus()) {
          input.dispatchEvent(web.FocusEvent('focus'));
        }
        await pumpEventQueue();
        expect(c.isOpen, isTrue);
        (web.document.getElementById('city-option-par') as web.HTMLElement)
            .click();
        await pumpEventQueue();
        expect(data, ['Paris']);
        expect(c.query, controlled ? '' : 'Paris');
        if (!controlled) expect(input.value, 'Paris');
      },
    );
  }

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
      expect(web.document.getElementById('combo-list'), isNull);
      expect(input.hasAttribute('aria-controls'), isFalse);
      input.value = '東';
      input.dispatchEvent(
        web.InputEvent('input', web.InputEventInit(isComposing: true)),
      );
      await pumpEventQueue();
      expect(queries, isEmpty);
      input.dispatchEvent(web.Event('compositionend'));
      await pumpEventQueue();
      expect(queries, ['東']);
      final list = web.document.getElementById('combo-list')!;
      expect(input.getAttribute('aria-controls'), list.id);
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
