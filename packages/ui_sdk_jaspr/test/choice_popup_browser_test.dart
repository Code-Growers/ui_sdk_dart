@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'a select keeps focus in the list when its option becomes disabled',
    (tester) async {
      final control = SelectController(const [
        SelectOption('a', 'Almond'),
        SelectOption('b', 'Brazil'),
      ]);
      tester.pumpComponent(
        SdkSelect(
          id: 'keep-select-focus',
          label: 'Nuts',
          placeholder: 'Choose',
          virtualFocus: false,
          controller: control,
        ),
      );
      await pumpEventQueue();
      final trigger = web.document.getElementById('keep-select-focus-trigger')!;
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
      final list = web.document.getElementById('keep-select-focus-list')!;
      final active = web.document.activeElement!;
      expect(active.getAttribute('role'), 'option');
      active.setAttribute('aria-disabled', 'true');
      await pumpEventQueue();
      expect(list.contains(web.document.activeElement), isTrue);
      expect(web.document.activeElement, isNot(active));
      expect(control.isOpen, isTrue);
    },
  );

  for (final combo in [false, true]) {
    testClient(
      'filtered select-all rows expose mixed state and submit covered values (combobox=$combo)',
      (tester) async {
        const items = [
          SelectOption('a', 'Almond', group: 'Nuts'),
          SelectOption('b', 'Brazil', group: 'Nuts'),
          SelectOption('c', 'Cashew', group: 'Nuts', disabled: true),
          SelectOption('k', 'Kiwi'),
        ];
        final select = SelectController(
          items,
          multiple: true,
          initialValues: ['k', 'b'],
          selectAllLabel: 'All matches',
          groupSelectAllLabel: (s) => 'All $s',
        );
        final box = ComboboxController(
          items,
          multiple: true,
          initial: ['k', 'b'],
          selectAllLabel: 'All matches',
          groupSelectAllLabel: (s) => 'All $s',
        );
        tester.pumpComponent(
          form(id: 'outer', [
            if (combo)
              SdkCombobox(
                id: 'choices',
                label: 'Choices',
                name: 'v',
                controller: box,
              )
            else
              SdkSelect(
                id: 'choices',
                label: 'Choices',
                name: 'v',
                placeholder: 'Choose',
                controller: select,
              ),
          ]),
        );
        await pumpEventQueue();
        if (combo) {
          box.show();
          box.setQuery('a');
        } else {
          select.open();
          select.setQuery('a');
        }
        await pumpEventQueue();
        web.HTMLElement action(String label) {
          final nodes = web.document.querySelectorAll('[data-slot=select-all]');
          return [
            for (var i = 0; i < nodes.length; i++)
              nodes.item(i) as web.HTMLElement,
          ].singleWhere((el) => el.textContent == label);
        }

        final group = action('All Nuts');
        expect(group.closest('[role=group]'), isNotNull);
        expect(group.getAttribute('aria-checked'), 'mixed');
        expect(group.getAttribute('aria-selected'), 'false');
        group.click();
        await pumpEventQueue();
        expect(action('All matches').getAttribute('aria-checked'), 'true');
        expect(action('All Nuts').getAttribute('aria-selected'), 'true');
        final outer =
            web.document.getElementById('outer') as web.HTMLFormElement;
        List<String> submitted() =>
            web.FormData(outer)
                .getAll('v')
                .toDart
                .map((v) => (v as JSString).toDart)
                .toList();
        expect(submitted(), unorderedEquals(['k', 'b', 'a']));
        action('All matches').click();
        await pumpEventQueue();
        expect(submitted(), ['k']);
        expect(action('All Nuts').hasAttribute('data-unchecked'), true);
      },
    );
  }

  for (final virtual in [false, true]) {
    testClient(
      'Select reveals highlighted rows in its own viewport (virtual=$virtual)',
      (tester) async {
        final c = SelectController([
          for (var i = 0; i < 100; i++) SelectOption('$i', 'Row $i'),
        ], initial: '90');
        tester.pumpComponent(
          SdkSelect(
            id: 'choice',
            label: 'Choice',
            placeholder: 'Choose',
            controller: c,
            virtualFocus: virtual,
            optionBuilder: (row, _, _) =>
                div(attributes: {'style': 'height:28px'}, [.text(row.label)]),
          ),
        );
        await pumpEventQueue();
        final trigger = web.document.getElementById(
          'choice-trigger',
        ) as web.HTMLButtonElement;
        trigger.focus();
        trigger.click();
        await pumpEventQueue();
        final panel = web.document.querySelector(
          '[data-slot=choice-popup]',
        ) as web.HTMLElement;
        void check(String value) {
          final row = panel.querySelector('[data-active]')!;
          expect(row.textContent, 'Row $value');
          expect(
            row.getBoundingClientRect().top,
            greaterThanOrEqualTo(panel.getBoundingClientRect().top - 1),
          );
          expect(
            row.getBoundingClientRect().bottom,
            lessThanOrEqualTo(panel.getBoundingClientRect().bottom + 1),
          );
          expect(web.document.activeElement, virtual ? trigger : row);
        }

        check('90');
        c.highlight('2');
        await pumpEventQueue();
        check('2');
        final offset = panel.scrollTop;
        c.highlight('3');
        await pumpEventQueue();
        check('3');
        expect(panel.scrollTop, offset);
      },
    );
  }

  for (final search in [false, true]) {
    testClient(
      'closing a select sheet leaves focus in its successor (search=$search)',
      (tester) async {
        final select = SelectController(const [
          SelectOption('one', 'One'),
        ], controlledOpen: false);
        final next = PopoverController<void, void>();
        tester.pumpComponent(
          div([
            SdkSelect(
              id: 'choice',
              label: 'Choice',
              placeholder: 'Choose',
              controller: select,
              searchLabel: search ? 'Search' : null,
              presentation: PopupPresentation.sheet,
            ),
            SdkPopover<void, void>(
              id: 'next',
              label: 'Next',
              trigger: 'More',
              controller: next,
              initialFocusSelector: '#editor',
              content: (_) => input(id: 'editor'),
            ),
          ]),
        );
        await pumpEventQueue();
        (web.document.getElementById('choice-trigger') as web.HTMLElement)
            .focus();
        select.syncOpen(true);
        await pumpEventQueue();
        expect(
          web.document.activeElement?.id,
          search ? 'choice-search' : 'choice-list',
        );
        select.syncOpen(false);
        next.open();
        await pumpEventQueue();
        expect(web.document.activeElement?.id, 'editor');
      },
    );
  }
  testClient(
    'command ignores touch hover and reports the pointer highlight reason',
    (tester) async {
      final reasons = <CommandReason>[];
      final c = CommandController(const [
        CommandItem('a', 'A'),
        CommandItem('b', 'B'),
      ], onValueChange: (event) => reasons.add(event.reason));
      tester.pumpComponent(
        SdkCommand(id: 'tools', label: 'Commands', controller: c),
      );
      await pumpEventQueue();
      final option = web.document.getElementById('tools-command-b')!;
      void move(String kind) => option.dispatchEvent(
        web.PointerEvent(
          'pointermove',
          web.PointerEventInit(pointerType: kind, bubbles: true),
        ),
      );
      move('touch');
      expect(c.active, 'a');
      move('pen');
      move('mouse');
      expect(c.active, 'b');
      expect(reasons, [CommandReason.hover]);
    },
  );

  testClient(
    'select keeps its highlight when scrolling moves rows under a stationary pointer',
    (tester) async {
      final c = SelectController(const [
        SelectOption('a', 'A'),
        SelectOption('b', 'B'),
      ]);
      tester.pumpComponent(
        SdkSelect(
          id: 'letters',
          label: 'Letters',
          placeholder: 'Choose',
          controller: c,
          optionBuilder: (option, _, _) => Component.text(option.label),
        ),
      );
      c.open();
      await pumpEventQueue();
      void move(String id, int x, String kind) => web.document
          .getElementById('letters-option-$id')!
          .dispatchEvent(
            web.PointerEvent(
              'pointermove',
              web.PointerEventInit(
                pointerType: kind,
                clientX: x,
                bubbles: true,
              ),
            ),
          );
      move('b', 20, 'mouse');
      expect(c.active, 'b');
      move('a', 20, 'mouse');
      move('a', 45, 'touch');
      expect(c.active, 'b');
      move('a', 21, 'mouse');
      expect(c.active, 'a');
    },
  );

  testClient('controlled command highlight only references a rendered result', (
    tester,
  ) async {
    late CommandController c;
    c = CommandController(
      const [CommandItem('one', 'One'), CommandItem('two', 'Two')],
      initialQuery: 'One',
      initialValue: 'one',
      controlledQuery: true,
      controlledValue: true,
      onValueChange: (event) => c.syncValue(event.value),
    );
    tester.pumpComponent(
      SdkCommand(id: 'tools', label: 'Commands', controller: c),
    );
    await pumpEventQueue();
    final editor =
        web.document.getElementById('tools-search') as web.HTMLInputElement;
    expect(editor.getAttribute('aria-activedescendant'), 'tools-command-one');
    editor.value = 'Two';
    editor.dispatchEvent(web.Event('input'));
    await pumpEventQueue();
    expect(c.active, 'two');
    expect(editor.hasAttribute('aria-activedescendant'), isFalse);
    c.syncQuery('Two');
    await pumpEventQueue();
    final target = editor.getAttribute('aria-activedescendant')!;
    expect(web.document.getElementById(target)!.textContent, 'Two');
  });

  testClient(
    'command editor reports provisional text and settles the list on commit',
    (tester) async {
      final changes = <(String, bool)>[];
      final c = CommandController(const [
        CommandItem('old', 'London'),
        CommandItem('new', '東京'),
      ], onQueryChange: (event) => changes.add((event.value, event.composing)));
      tester.pumpComponent(
        SdkCommand(id: 'tools', label: 'Commands', controller: c),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('tools-search') as web.HTMLInputElement;
      editor.value = '東';
      editor.dispatchEvent(
        web.InputEvent(
          'input',
          web.InputEventInit(data: '東', isComposing: true),
        ),
      );
      await pumpEventQueue();
      expect(c.query, '東');
      expect(web.document.getElementById('tools-command-old'), isNotNull);
      editor.dispatchEvent(web.Event('compositionend'));
      await pumpEventQueue();
      expect(web.document.getElementById('tools-command-old'), isNull);
      expect(c.active, 'new');
      expect(changes, [('東', true), ('東', false)]);
    },
  );

  for (final combo in [true, false]) {
    final kind = combo ? 'combobox' : 'autocomplete';
    testClient(
      '$kind highlights hovered suggestions without changing the text',
      (tester) async {
        const rows = [
          SelectOption('one', 'Bravo'),
          SelectOption('two', 'Brisk'),
          SelectOption('off', 'Broken', disabled: true),
        ];
        final c = combo
            ? ComboboxController(rows)
            : AutocompleteController(rows, inlineComplete: true);
        tester.pumpComponent(
          c is ComboboxController
              ? SdkCombobox(id: 'hover', label: 'Choices', controller: c)
              : SdkAutocomplete(
                  id: 'hover',
                  label: 'Choices',
                  controller: c as AutocompleteController,
                ),
        );
        await pumpEventQueue();
        final editor =
            web.document.getElementById('hover-input') as web.HTMLInputElement;
        editor.focus();
        editor.value = 'Br';
        editor.setSelectionRange(2, 2);
        editor.dispatchEvent(
          web.InputEvent(
            'input',
            web.InputEventInit(inputType: 'insertText', data: 'r'),
          ),
        );
        await pumpEventQueue();
        final original = editor.value, initial = c.active;
        void move(String id, String kind) => web.document
            .getElementById('hover-option-$id')!
            .dispatchEvent(
              web.PointerEvent(
                'pointermove',
                web.PointerEventInit(pointerType: kind, bubbles: true),
              ),
            );
        move('two', 'touch');
        expect(c.active, initial);
        move('two', 'mouse');
        expect(c.active, 'two');
        move('off', 'pen');
        expect(c.active, 'two');
        await pumpEventQueue();
        expect(editor.value, original);
        expect(web.document.activeElement, editor);
        expect(
          editor.getAttribute('aria-activedescendant'),
          'hover-option-two',
        );
      },
    );

    testClient('$kind only consumes PageDown when its list is open', (
      tester,
    ) async {
      final rows = [
        for (var i = 0; i < 13; i++) SelectOption('$i', 'Choice $i'),
      ];
      final model = combo
          ? ComboboxController(rows)
          : AutocompleteController(rows);
      tester.pumpComponent(
        model is ComboboxController
            ? SdkCombobox(id: 'choices', label: 'Choices', controller: model)
            : SdkAutocomplete(
                id: 'choices',
                label: 'Choices',
                controller: model as AutocompleteController,
              ),
      );
      await pumpEventQueue();
      final input =
          web.document.getElementById('choices-input') as web.HTMLInputElement;
      bool press(String key, {bool meta = false}) {
        final event = web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: key,
            bubbles: true,
            cancelable: true,
            metaKey: meta,
          ),
        );
        input.dispatchEvent(event);
        return event.defaultPrevented;
      }

      expect(press('PageDown'), false);
      expect(press('ArrowDown'), true);
      expect(model.active, '0');
      expect(press('PageDown'), true);
      expect(model.active, '10');
      expect(press('ArrowUp', meta: true), true);
      expect(model.active, '0');
    });
  }

  testClient(
    'command editor pages the highlight and keeps native Home and End',
    (tester) async {
      final command = CommandController([
        for (var i = 0; i < 13; i++) CommandItem('$i', 'Item $i'),
      ]);
      tester.pumpComponent(
        SdkCommand(id: 'commands', label: 'Commands', controller: command),
      );
      await pumpEventQueue();
      final editor = web.document.getElementById(
        'commands-search',
      ) as web.HTMLInputElement;
      bool press(String key, {bool meta = false}) {
        final event = web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: key,
            metaKey: meta,
            bubbles: true,
            cancelable: true,
          ),
        );
        editor.dispatchEvent(event);
        return event.defaultPrevented;
      }

      editor.focus();
      expect(press('PageDown'), true);
      expect(command.active, '10');
      expect(press('End'), false);
      expect(press('Home'), false);
      expect(command.active, '10');
      expect(press('ArrowDown', meta: true), true);
      expect(command.active, '12');
      expect(web.document.activeElement, editor);
    },
  );

  testClient('an observed command runs only while its result is shown', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final selected = <String>[];
    final command = CommandController(const [
      CommandItem('new', 'New file'),
      CommandItem('save', 'Save file'),
    ], onAction: selected.add);
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkCommand(id: 'tools', label: 'Tools', controller: command),
      ),
    );
    await pumpEventQueue();
    final step = AgentStep('Tools', 'run', ['NEW FILE']);
    expect((await registry.act([step])).status, AgentStatus.completed);
    command.search('save');
    expect((await registry.act([step])).status, AgentStatus.refused);
    expect(selected, ['new']);
  });

  testClient(
    'large Select snapshots report an option count and expose the options through queries',
    (tester) async {
      final registry = ObservationRegistry();
      final list = SelectController([
        for (var i = 0; i < 11; i++) SelectOption('p$i', 'Place $i'),
      ]);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkSelect(
            id: 'listed-select',
            label: 'Places',
            placeholder: 'Choose',
            controller: list,
          ),
        ),
      );
      await pumpEventQueue();
      expect(registry.snapshot().single.items, isEmpty);
      expect(registry.snapshot().single.moreItems, 11);
      expect(
        registry
            .query(within: 'Places', text: 'Place 10')
            .single
            .items
            .single
            .value,
        'p10',
      );
      expect(list.isOpen, false);
    },
  );

  testClient(
    'Select searches mounted option labels and leaves unmatched keys available',
    (tester) async {
      final select = SelectController(const [
        SelectOption('a', 'First'),
        SelectOption('b', 'Second'),
      ]);
      tester.pumpComponent(
        SdkSelect(
          id: 'typed-select',
          label: 'Places',
          placeholder: 'Choose a place',
          controller: select,
          keepMounted: true,
          optionBuilder: (o, _, _) =>
              span([.text(o.value == 'a' ? 'Paris' : 'Zürich')]),
        ),
      );
      await pumpEventQueue();
      final trigger = web.document.getElementById(
        'typed-select-trigger',
      ) as web.HTMLElement;
      bool key(String value) {
        final event = web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: value, bubbles: true, cancelable: true),
        );
        trigger.dispatchEvent(event);
        return event.defaultPrevented;
      }

      expect(key('z'), true);
      expect(select.selected, 'b');
      expect(key('q'), false);
      expect(select.isOpen, false);
    },
  );

  for (final initiallyOpen in [true, false]) {
    testClient(
      'opening a select positions its panel without probing animations (initially open: $initiallyOpen)',
      (tester) async {
        final reads = <String>[];
        final type = globalContext.getProperty<JSObject>('Element'.toJS);
        final prototype = type.getProperty<JSObject>('prototype'.toJS);
        final key = 'getAnimations'.toJS;
        final original = prototype.getProperty<JSFunction>(key);
        prototype.setProperty(
          key,
          ((web.Element el) {
            if (el.getAttribute('data-slot') == 'choice-popup') {
              reads.add(el.id);
            }
            return original.callAsFunction(el);
          }).toJSCaptureThis,
        );
        addTearDown(() => prototype.setProperty(key, original));
        final c = SelectController(const [
          SelectOption('red', 'Red'),
        ], initialOpen: initiallyOpen);
        tester.pumpComponent(
          SdkSelect(
            id: 'first-paint',
            label: 'Color',
            placeholder: 'Choose',
            controller: c,
          ),
        );
        await pumpEventQueue();
        if (!initiallyOpen) {
          expect(
            web.document.querySelector('[data-slot=choice-popup]'),
            isNull,
          );
          c.open();
          await pumpEventQueue();
        }
        final panel = web.document.querySelector(
          '[data-slot=choice-popup]',
        ) as web.HTMLElement;
        final trigger = web.document.getElementById('first-paint-trigger')!;
        expect(panel.hidden, isFalse);
        expect(panel.getBoundingClientRect().width, greaterThan(0));
        expect(
          panel.getBoundingClientRect().left,
          closeTo(trigger.getBoundingClientRect().left, 1),
        );
        expect(panel.getAttribute('data-side'), isNotNull);
        expect(reads, isEmpty);
      },
    );
  }

  testClient(
    'command announces an empty search once with or without an authored empty message',
    (tester) async {
      final commands = [
        for (var index = 0; index < 2; index++)
          CommandController(const [CommandItem('new', 'New file')]),
      ];
      tester.pumpComponent(
        div([
          for (final (index, controller) in commands.indexed)
            SdkCommand(
              id: 'commands-$index',
              label: 'Commands',
              controller: controller,
              emptyLabel: index == 0 ? 'No commands found' : '',
            ),
        ]),
      );
      await pumpEventQueue();
      for (final controller in commands) {
        controller.search('zzz');
      }
      await Future<void>.delayed(const Duration(milliseconds: 600));
      await pumpEventQueue();
      for (final (index, expected) in [
        'No commands found',
        'No results',
      ].indexed) {
        final nodes = web.document
            .getElementById('commands-$index')!
            .querySelectorAll('[role=status], [aria-live=polite]');
        expect(
          [
            for (var i = 0; i < nodes.length; i++)
              if (nodes.item(i)!.textContent!.isNotEmpty)
                nodes.item(i)!.textContent,
          ],
          [expected],
        );
      }
    },
  );

  for (final kind in ['select', 'combobox', 'autocomplete']) {
    testClient('$kind exposes its empty part as the only live search message', (
      tester,
    ) async {
      const options = [SelectOption('a', 'Alpha')];
      final empty = span(id: 'empty-message', [.text('No letters match')]);
      final Component control;
      final void Function() search;
      if (kind == 'select') {
        final c = SelectController(options);
        control = SdkSelect(
          id: 'letters',
          label: 'Letters',
          placeholder: 'Choose',
          searchLabel: 'Search',
          controller: c,
          empty: empty,
        );
        search = () {
          c.open();
          c.setQuery('zzz');
        };
      } else if (kind == 'combobox') {
        final c = ComboboxController(options);
        control = SdkCombobox(
          id: 'letters',
          label: 'Letters',
          controller: c,
          empty: empty,
        );
        search = () => c.edit('zzz');
      } else {
        final c = AutocompleteController(options);
        control = SdkAutocomplete(
          id: 'letters',
          label: 'Letters',
          controller: c,
          empty: empty,
        );
        search = () => c.edit('zzz');
      }
      tester.pumpComponent(control);
      await pumpEventQueue();
      search();
      await Future<void>.delayed(const Duration(milliseconds: 600));
      await pumpEventQueue();
      final message = web.document.getElementById('empty-message')!;
      expect(message.closest('[role=status]')?.textContent, 'No letters match');
      expect(
        web.document
            .querySelector('[data-slot=list-results-status]')!
            .textContent,
        isEmpty,
      );
    });
  }

  testClient('auto presentation samples the sheet query on each open', (
    tester,
  ) async {
    final key = 'matchMedia'.toJS;
    final original = globalContext.getProperty<JSFunction>(key);
    addTearDown(() => globalContext.setProperty(key, original));
    globalContext.setProperty(key, null);
    expect(matchesSheet(), isFalse);
    expect(PopupPresentation.sheet.resolvesToSheet, isTrue);

    var smallTouchScreen = true;
    globalContext.setProperty(
      key,
      ((JSString query) {
        final media = query.toDart == '(max-width: 640px) and (pointer: coarse)'
            ? (smallTouchScreen ? 'all' : 'not all').toJS
            : query;
        return original.callAsFunction(globalContext, media);
      }).toJS,
    );
    expect(matchesSheet(), isTrue);
    final controller = ComboboxController(const [SelectOption('a', 'Alpha')]);
    tester.pumpComponent(
      SdkCombobox(
        id: 'responsive',
        label: 'Letters',
        presentation: PopupPresentation.auto,
        controller: controller,
      ),
    );
    await pumpEventQueue();
    String? presentation() => web.document
        .querySelector('[data-anchor-owner="responsive-input"][data-open]')
        ?.getAttribute('data-presentation');

    controller.show();
    await pumpEventQueue();
    expect(presentation(), 'sheet');
    smallTouchScreen = false;
    expect(matchesSheet(), isFalse);
    controller.edit('a');
    await pumpEventQueue();
    expect(presentation(), 'sheet');
    controller.dismiss();
    await pumpEventQueue();
    controller.show();
    await pumpEventQueue();
    expect(presentation(), 'popover');
  });

  testClient('anchored modal positions below its trigger and holds focus', (
    tester,
  ) async {
    final c = SelectController(const [SelectOption('a', 'Alpha')]);
    tester.pumpComponent(
      div([
        SdkSelect(
          id: 'modal-select',
          label: 'Letters',
          placeholder: 'Pick',
          controller: c,
          modality: PopupModality.modal,
        ),
        button(id: 'background', [.text('Background')]),
      ]),
    );
    await pumpEventQueue();
    final trigger =
        web.document.getElementById('modal-select-trigger') as web.HTMLElement;
    trigger.focus();
    c.open();
    await pumpEventQueue();
    final panel = web.document.querySelector('dialog:modal')!;
    expect(panel.getAttribute('data-presentation'), 'popover');
    expect(
      panel.getBoundingClientRect().top,
      greaterThanOrEqualTo(trigger.getBoundingClientRect().bottom),
    );
    (web.document.getElementById('background') as web.HTMLElement).focus();
    expect(web.document.activeElement?.id, 'modal-select-list');
    c.dismiss();
    await pumpEventQueue();
    expect(web.document.activeElement, trigger);
  });

  for (final modality in [PopupModality.pointer, PopupModality.nonmodal]) {
    testClient('outside press follows ${modality.name} select policy', (
      tester,
    ) async {
      final c = SelectController(const [SelectOption('a', 'Alpha')]);
      var activations = 0;
      tester.pumpComponent(
        div([
          SdkSelect(
            id: 'policy-select',
            label: 'Letters',
            placeholder: 'Pick',
            controller: c,
            modality: modality,
          ),
          button(id: 'background', onClick: () => activations++, [
            .text('Background'),
          ]),
        ]),
      );
      await pumpEventQueue();
      c.open();
      await pumpEventQueue();
      final background = web.document.getElementById('background')!;
      background.dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            pointerType: 'mouse',
          ),
        ),
      );
      background.dispatchEvent(
        web.MouseEvent(
          'click',
          web.MouseEventInit(detail: 1, bubbles: true, cancelable: true),
        ),
      );
      expect(c.isOpen, false);
      expect(activations, modality == PopupModality.pointer ? 0 : 1);
    });
  }

  testClient('searchable select debounces and localizes its results status', (
    tester,
  ) async {
    final c = SelectController(const [
      SelectOption('a', 'Alpha'),
      SelectOption('b', 'Beta'),
    ]);
    tester.pumpComponent(
      SdkSelect(
        id: 'announcing-select',
        keepMounted: true,
        label: 'Letters',
        placeholder: 'Choose',
        controller: c,
        searchLabel: 'Search',
        optionBuilder: (option, _, _) =>
            SdkMatchedText(option.label, query: c.query),
        announcement: (results) =>
            '${results.query} has ${results.count} matches',
      ),
    );
    c.open();
    await pumpEventQueue();
    final status = web.document.querySelector(
      '[data-slot=list-results-status]',
    )!;
    c.setQuery('b');
    c.setQuery('be');
    await pumpEventQueue();
    expect(status.textContent, isEmpty);
    final option = web.document.getElementById('announcing-select-option-b')!;
    expect(option.querySelector('mark')?.textContent, 'Be');
    expect(option.textContent, 'Beta');
    await Future<void>.delayed(const Duration(milliseconds: 550));
    await pumpEventQueue();
    expect(status.textContent, 'be has 1 matches');
    c.setQuery('a');
    c.dismiss();
    await pumpEventQueue();
    expect(status.textContent, isEmpty);
  });

  for (final presentation in [
    PopupPresentation.popover,
    PopupPresentation.sheet,
  ]) {
    testClient('select focuses actual options in ${presentation.name}', (
      tester,
    ) async {
      final c = SelectController(const [
        SelectOption('a', 'Alpha'),
        SelectOption('b', 'Beta', disabled: true),
        SelectOption('g', 'Gamma'),
      ]);
      tester.pumpComponent(
        div([
          div(id: 'focus-portal', []),
          SdkSelect(
            id: 'focus-select',
            label: 'Letter',
            placeholder: 'Pick',
            controller: c,
            presentation: presentation,
            container: '#focus-portal',
            virtualFocus: false,
          ),
          button(id: 'after-select', [.text('After')]),
        ]),
      );
      await pumpEventQueue();
      final trigger = web.document.getElementById(
        'focus-select-trigger',
      ) as web.HTMLElement;
      void send(String key, {bool alt = false}) =>
          web.document.activeElement!.dispatchEvent(
            web.KeyboardEvent(
              'keydown',
              web.KeyboardEventInit(
                key: key,
                bubbles: true,
                cancelable: true,
                altKey: alt,
              ),
            ),
          );

      trigger.focus();
      send('ArrowDown');
      await pumpEventQueue();
      expect(
        web.document.activeElement?.id,
        'focus-select-option-a',
        reason:
            'Focus on ${web.document.activeElement?.tagName}, '
            'open panels ${web.document.querySelectorAll("dialog:modal").length}, '
            'available row ${web.document.getElementById("focus-select-option-a")?.isConnected}',
      );
      expect(trigger.hasAttribute('aria-activedescendant'), false);
      send('ArrowDown');
      await pumpEventQueue();
      expect(web.document.activeElement?.id, 'focus-select-option-g');
      send('Escape');
      await pumpEventQueue();
      expect(c.isOpen, false);
      expect(web.document.activeElement, trigger);
      send('ArrowDown');
      await pumpEventQueue();
      if (presentation == PopupPresentation.popover) {
        final previous = web.document.activeElement;
        expect(previous?.id, 'focus-select-option-a');
        final next =
            web.document.getElementById('after-select') as web.HTMLElement;
        next.focus();
        // An inactive Firefox test iframe updates activeElement without
        // delivering the native focus event.
        if (!web.document.hasFocus() && c.isOpen) {
          next.dispatchEvent(
            web.FocusEvent(
              'focus',
              web.FocusEventInit(relatedTarget: previous),
            ),
          );
        }
        await pumpEventQueue();
        expect(web.document.activeElement?.id, 'after-select');
        expect(c.isOpen, false);
      } else {
        send('PageDown');
        await pumpEventQueue();
        send('ArrowUp', alt: true);
        await pumpEventQueue();
        expect(c.selected, 'g');
        expect(web.document.activeElement, trigger);
      }
    });
  }

  testClient(
    'desktop select opens on pointer press and can choose on a dragged release',
    (tester) async {
      final css = web.HTMLStyleElement()
        ..textContent =
            '[data-slot=select-clear], [data-slot=choice-popup] { display:flex }';
      web.document.head!.append(css);
      addTearDown(() => css.remove());
      final c = SelectController(const [
        SelectOption('a', 'Alpha'),
        SelectOption('b', 'Beta'),
      ]);
      tester.pumpComponent(
        SdkSelect(
          id: 'drag-select',
          keepMounted: true,
          label: 'Letter',
          placeholder: 'Pick',
          controller: c,
          maxLabels: 1,
          clearLabel: 'Clear letter',
          keepClearMounted: true,
        ),
      );
      await pumpEventQueue();
      final trigger =
          web.document.getElementById('drag-select-trigger') as web.HTMLElement;
      void pointer(
        web.Element node,
        String type,
        int id, {
        int x = 100,
        int y = 100,
      }) {
        node.dispatchEvent(
          web.PointerEvent(
            type,
            web.PointerEventInit(
              bubbles: true,
              pointerType: 'mouse',
              pointerId: id,
              clientX: x,
              clientY: y,
            ),
          ),
        );
      }

      pointer(trigger, 'pointerdown', 1);
      expect(c.isOpen, true);
      pointer(trigger, 'pointerup', 1);
      trigger.click();
      expect(c.isOpen, true);
      expect(c.selected, isNull);
      pointer(trigger, 'pointerdown', 1);
      pointer(trigger, 'pointerup', 1);
      trigger.click();
      expect(c.isOpen, false);
      pointer(trigger, 'pointerdown', 2);
      await pumpEventQueue();
      final beta = web.document.getElementById('drag-select-option-b')!;
      pointer(beta, 'pointerup', 2, x: 140, y: 160);
      await pumpEventQueue();
      expect(c.selected, 'b');
      expect(c.isOpen, false);
      final clear = web.document.querySelector(
        '[data-slot=select-clear]',
      ) as web.HTMLElement;
      expect(web.window.getComputedStyle(clear).display, 'flex');
      expect(clear.hasAttribute('hidden'), false);
      clear.click();
      await pumpEventQueue();
      expect(c.selected, isNull);
      expect(clear.hasAttribute('hidden'), true);
      expect(web.window.getComputedStyle(clear).display, 'none');
      expect(
        web.window
            .getComputedStyle(
              web.document.querySelector('[data-slot=choice-popup]')!,
            )
            .display,
        'none',
      );
      expect(web.document.activeElement, trigger);
    },
  );

  testClient(
    'multiple values use a capped label while the full form values remain selected',
    (tester) async {
      final c = SelectController(
        const [
          SelectOption('a', 'Alpha'),
          SelectOption('b', 'Beta'),
          SelectOption('c', 'Gamma'),
        ],
        multiple: true,
        initialValues: ['a', 'b', 'c'],
      );
      tester.pumpComponent(
        SdkSelect(
          id: 'capped-select',
          label: 'Letters',
          placeholder: 'Pick',
          controller: c,
          maxLabels: 2,
          getMoreLabel: (count) => '+$count',
        ),
      );
      await pumpEventQueue();
      expect(
        web.document.getElementById('capped-select-value')?.textContent,
        'Alpha, Beta, and +1',
      );
      expect(c.selectedValues, ['a', 'b', 'c']);
    },
  );

  testClient(
    'select can place its selected row over the trigger and falls back at an edge or on touch',
    (tester) async {
      final c = SelectController(const [
        SelectOption('a', 'Alpha'),
        SelectOption('b', 'Beta'),
        SelectOption('c', 'Gamma'),
      ], initial: 'b');
      tester.pumpComponent(
        div(
          id: 'alignment-select-host',
          attributes: {'style': 'position:fixed;top:220px;left:100px'},
          [
            SdkSelect(
              id: 'alignment-select',
              label: 'Letter',
              placeholder: 'Pick',
              controller: c,
              alignItemWithTrigger: true,
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final host = web.document.getElementById(
        'alignment-select-host',
      ) as web.HTMLElement;
      final trigger = web.document.getElementById(
        'alignment-select-trigger',
      ) as web.HTMLElement;
      web.Element item() =>
          web.document.getElementById('alignment-select-option-b')!;
      double center(web.Element e) {
        final rect = e.getBoundingClientRect();
        return rect.top + rect.height / 2;
      }

      c.open();
      await pumpEventQueue();
      expect(center(item()), closeTo(center(trigger), 1));
      c.dismiss();
      await pumpEventQueue();
      trigger.dispatchEvent(
        web.PointerEvent(
          'click',
          web.PointerEventInit(pointerType: 'touch', bubbles: true),
        ),
      );
      await pumpEventQueue();
      expect(
        center(item()),
        greaterThan(trigger.getBoundingClientRect().bottom),
      );
      c.dismiss();
      host.style.top = '0px';
      c.open();
      await pumpEventQueue();
      expect(
        center(item()),
        greaterThan(trigger.getBoundingClientRect().bottom),
      );
    },
  );

  testClient(
    'the choice panel exposes custom content and unmounts by default',
    (tester) async {
      final c = SelectController(const [SelectOption('a', 'Alpha')]);
      tester.pumpComponent(
        SdkSelect(
          id: 'custom-choice',
          label: 'Letter',
          placeholder: 'Pick',
          controller: c,
          header: span([.text('Header')]),
          empty: span(id: 'choice-empty', [.text('No choices')]),
          arrow: .text('^'),
          searchLabel: 'Filter',
          optionBuilder: (option, active, selected) =>
              strong([.text(option.label)]),
        ),
      );
      await pumpEventQueue();
      web.Element? panel() => web.document.querySelector(
        '[data-anchor-owner=custom-choice-trigger]',
      );
      expect(panel(), isNull);
      c.open();
      await pumpEventQueue();
      final popup = panel()!;
      expect(popup.textContent, contains('Header'));
      expect(popup.querySelector('[role=option] strong')?.textContent, 'Alpha');
      expect(
        popup.querySelector('[data-choice-arrow]')?.getAttribute('aria-hidden'),
        'true',
      );
      c.setQuery('missing');
      await pumpEventQueue();
      expect(popup.querySelector('#choice-empty')?.textContent, 'No choices');
      c.dismiss();
      await pumpEventQueue();
      expect(popup.isConnected, false);
    },
  );

  testClient(
    'select reports completion after its inert closing panel settles',
    (tester) async {
      final c = SelectController(const [SelectOption('report', 'Report')]);
      final completed = <bool>[];
      tester.pumpComponent(
        div([
          Component.element(
            tag: 'style',
            children: [
              .text(
                '@keyframes sdkChoiceExit {to{opacity:0}} [data-slot=choice-popup][data-closed]:not([hidden]){animation:sdkChoiceExit 10s linear}',
              ),
            ],
          ),
          SdkSelect(
            id: 'animate-choice',
            label: 'Report',
            placeholder: 'Choose',
            controller: c,
            onOpenChangeComplete: completed.add,
          ),
        ]),
      );
      c.open();
      await pumpEventQueue();
      final trigger = web.document.getElementById('animate-choice-trigger')!;
      expect(trigger.getAttribute('aria-controls'), 'animate-choice-list');
      expect(trigger.hasAttribute('aria-activedescendant'), isTrue);
      c.dismiss();
      await pumpEventQueue();
      final popup = web.document.querySelector(
        '[data-slot=choice-popup]',
      ) as web.HTMLElement;
      expect(trigger.getAttribute('aria-controls'), 'animate-choice-list');
      expect(trigger.hasAttribute('aria-activedescendant'), isFalse);
      expect(popup.hasAttribute('inert'), true);
      expect(popup.hasAttribute('hidden'), false);
      expect(completed, [true]);
      for (final a in popup.getAnimations().toDart) {
        a.finish();
      }
      await pumpEventQueue();
      expect(popup.isConnected, isFalse);
      expect(trigger.hasAttribute('aria-controls'), isFalse);
      expect(completed, [true, false]);
    },
  );

  testClient(
    'select sheet traps focus in a native modal and commits a keyboard selection',
    (tester) async {
      final c = SelectController(const [
        SelectOption('a', 'Alpha'),
        SelectOption('b', 'Beta'),
      ]);
      tester.pumpComponent(
        SdkSelect(
          id: 'sheet-select',
          label: 'Letter',
          placeholder: 'Pick',
          controller: c,
          presentation: PopupPresentation.sheet,
          keepMounted: false,
        ),
      );
      await pumpEventQueue();
      final button = web.document.getElementById(
        'sheet-select-trigger',
      ) as web.HTMLElement;
      button.focus();
      button.click();
      await pumpEventQueue();
      final panel = web.document.querySelector('[data-presentation=sheet]')!;
      expect(panel.matches(':modal'), true);
      final list = web.document.getElementById('sheet-select-list')!;
      expect(web.document.activeElement, list);
      for (final key in ['ArrowDown', 'Enter']) {
        list.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
          ),
        );
      }
      await pumpEventQueue();
      expect(c.selected, 'b');
      expect(c.isOpen, false);
      expect(panel.matches(':modal'), false);
      expect(panel.isConnected, false);
      expect(web.document.activeElement, button);
    },
  );
  testClient(
    'select flips above a low trigger and scrolling loads the next page',
    (tester) async {
      final source = AsyncOptions<SelectOption>(
        (_, request) => OptionsPage([
          for (var i = 0; i < 80; i++)
            SelectOption('${request.page}-$i', 'Item ${request.page}-$i'),
        ], hasMore: request.page == 0),
      );
      await source.reload();
      final c = SelectController([])..bindSource(source);
      tester.pumpComponent(
        div(
          attributes: {'style': 'position:fixed;left:40px;bottom:2px'},
          [
            SdkSelect(
              id: 'paged',
              label: 'Options',
              placeholder: 'Choose',
              controller: c,
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final trigger =
          web.document.getElementById('paged-trigger') as web.HTMLButtonElement;
      trigger.click();
      await pumpEventQueue();
      final popup = web.document.querySelector(
        '[data-slot=choice-popup]',
      ) as web.HTMLElement;
      expect(popup.getAttribute('data-side'), 'top');
      expect(
        popup.getBoundingClientRect().bottom,
        lessThanOrEqualTo(trigger.getBoundingClientRect().top),
      );
      popup.scrollTop = popup.scrollHeight.toDouble();
      popup.dispatchEvent(web.Event('scroll'));
      await pumpEventQueue();
      expect(c.options.length, 160);
    },
  );
}
