@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show Component;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'queries and pending actions follow privacy changes on the rendered ancestor',
    (tester) async {
      final registry = ObservationRegistry();
      final list = ListboxController(const [SelectOption('v', 'Member email')]);
      final editor = InputController(initial: 'draft');
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div(id: 'member', [
            SdkListbox(id: 'members', label: 'Members', controller: list),
            SdkInput(id: 'note', label: 'Note', controller: editor),
            SdkPrimitive(
              definition: togglePrimitive,
              options: const ToggleOptions(),
              observationLabel: 'Pin',
              builder: (_) => button([.text('Pin')]),
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      final row = web.document.getElementById('member')!;
      final refs = registry.snapshot().map((entry) => entry.ref).toList();
      expect(registry.query(text: 'Member email').single.ref, refs.first);
      final hidden = await registry.act(
        [
          AgentStep('Note', 'setValue', ['edited']),
        ],
        allow: (_, _) {
          row.setAttribute('data-agent-hidden', '');
          return true;
        },
      );
      expect(hidden.status, AgentStatus.unavailable);
      expect(editor.value, 'draft');
      expect(registry.snapshot(), isEmpty);
      row.removeAttribute('data-agent-hidden');
      row.setAttribute('data-agent-secret', '');
      expect(registry.query(text: 'Member email'), isEmpty);
      for (final entry in registry.snapshot()) {
        expect(entry.state, {'value': '[redacted]'});
        expect(entry.items, isEmpty);
      }
      row.removeAttribute('data-agent-secret');
      expect(registry.snapshot().map((entry) => entry.ref), refs);
      expect(registry.query(text: 'Member email').single.ref, refs.first);
    },
  );

  testClient(
    'row text names SDK editors and custom primitives without including their contents',
    (tester) async {
      final registry = ObservationRegistry();
      final title = InputController(initial: 'draft');
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: ul([
            li([
              .text('Pat'),
              label(htmlFor: 'row-title', [.text('Title')]),
              SdkInput(id: 'row-title', controller: title, label: 'Title'),
            ]),
            li([
              .text('Kim'),
              SdkPrimitive(
                definition: togglePrimitive,
                options: const ToggleOptions(),
                observationLabel: 'Pin',
                builder: (_) => button([.text('Own button text')]),
              ),
            ]),
            li([
              .text('Jay'),
              SdkDateInput(
                id: 'deadline',
                label: 'Due',
                controller: DateInputController(),
              ),
            ]),
          ]),
        ),
      );
      await pumpEventQueue();
      expect(registry.query(within: 'Title Pat').single.row, 'Pat');
      expect(registry.query(within: 'Pin Kim').single.row, 'Kim');
      expect(registry.query(within: 'Due Jay').single.row, 'Jay');
      final edited = await registry.act([
        AgentStep('Title Pat', 'setValue', ['edited']),
      ]);
      expect(edited.status, AgentStatus.completed);
      expect(title.value, 'edited');
    },
  );

  testClient(
    'rendered roots qualify text fields, controller views and custom primitives in repeated sections',
    (tester) async {
      final registry = ObservationRegistry();
      final titles = [InputController(), InputController()];
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            for (final (index, name) in ['Billing', 'Shipping'].indexed)
              fieldset([
                legend([
                  span(id: 'legend-$index', [.text(name)]),
                  span(
                    attributes: {'data-agent-secret': ''},
                    [.text('Private')],
                  ),
                ]),
                SdkInput(
                  id: 'title-$index',
                  label: 'Title',
                  controller: titles[index],
                ),
                SdkDateInput(
                  id: 'due-$index',
                  label: 'Due',
                  controller: DateInputController(),
                ),
                SdkPrimitive(
                  definition: togglePrimitive,
                  options: const ToggleOptions(),
                  observationLabel: 'Flag',
                  builder: (_) => button([.text('Flag')]),
                ),
              ]),
          ]),
        ),
      );
      await pumpEventQueue();
      for (final name in ['Title', 'Due', 'Flag']) {
        expect(
          registry.query(within: name).map((entry) => entry.qualifiedLabel),
          ['Billing > $name', 'Shipping > $name'],
        );
      }
      final result = await registry.act([
        AgentStep('Shipping > Title', 'setValue', ['parcel']),
      ]);
      expect(result.status, AgentStatus.completed);
      expect(titles.map((editor) => editor.value), ['', 'parcel']);
      web.document.getElementById('legend-1')!.textContent = 'Delivery';
      expect(registry.query(within: 'Shipping > Flag'), isEmpty);
      expect(registry.query(within: 'Delivery > Flag').single.sections, [
        'Delivery',
      ]);
    },
  );

  testClient(
    'snapshots follow live page order across native controls, nested components and shadow hosts',
    (tester) async {
      final registry = ObservationRegistry();
      final outer = AccordionController(['shipping'], initial: ['shipping']);
      final inner = AccordionController(['express']);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkDomObservation(
            id: 'page-order',
            child: div(id: 'order-parent', [
              button(
                id: 'order-native',
                attributes: {'data-agent-native': ''},
                [.text('Start')],
              ),
              div(id: 'order-host', []),
              SdkAccordion(
                id: 'outer-accordion',
                observationLabel: 'Help topics',
                controller: outer,
                triggerBuilder: (_, _) => .text('Shipping'),
                panelBuilder: (_) => SdkAccordion(
                  id: 'inner-accordion',
                  observationLabel: 'Shipping regions',
                  controller: inner,
                  triggerBuilder: (_, _) => .text('Express'),
                  panelBuilder: (_) => .text('Next day'),
                ),
              ),
              SdkButton(
                attributes: {'id': 'order-button'},
                builder: (_) => .text('Finish'),
                action: () {},
              ),
            ]),
          ),
        ),
      );
      await pumpEventQueue();
      List<String?> names() => registry
          .snapshot()
          // The closed tabs and sections the agent can reach end it.
          .where((entry) => entry.component != 'closed')
          .map((entry) => entry.label)
          .toList();
      final refs = {
        for (final entry in registry.snapshot())
          if (entry.component != 'closed') entry.label: entry.ref,
      };
      expect(names(), ['Start', 'Help topics', 'Shipping regions', 'Finish']);
      web.Element el(String id) => web.document.getElementById(id)!;
      final parent = el('order-parent'),
          host = el('order-host'),
          finish = el('order-button'),
          start = el('order-native');
      final buttonParent = finish.parentNode!,
          buttonSibling = finish.nextSibling;
      final shadow = host.attachShadow(web.ShadowRootInit(mode: 'open'));
      final nestedHost = web.document.createElement('div');
      shadow.appendChild(nestedHost);
      final innerShadow = nestedHost.attachShadow(
        web.ShadowRootInit(mode: 'open'),
      );
      try {
        innerShadow.appendChild(finish);
        expect(names(), ['Start', 'Finish', 'Help topics', 'Shipping regions']);
        parent.appendChild(start);
        expect(names(), ['Finish', 'Help topics', 'Shipping regions', 'Start']);
        expect({
          for (final entry in registry.query()) entry.label: entry.ref,
        }, refs);
      } finally {
        parent.insertBefore(start, host);
        buttonParent.insertBefore(finish, buttonSibling);
      }
    },
  );

  testClient(
    'row text distinguishes native and SDK buttons with the same label',
    (tester) async {
      final registry = ObservationRegistry();
      final pressed = <String>[];
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkDomObservation(
            id: 'row-controls',
            child: ul([
              li([
                span(id: 'street-name', [.text('Straße')]),
                span(attributes: {'data-agent-secret': ''}, [.text('private')]),
                SdkButton(
                  builder: (_) => .text('Édit'),
                  action: () => pressed.add('sdk'),
                ),
              ]),
              li([
                .text('Straßenbahn'),
                button(
                  attributes: {'data-agent-native': ''},
                  onClick: () => pressed.add('native'),
                  [.text('Édit')],
                ),
              ]),
              li([
                .text('Ada'),
                label(htmlFor: 'row-notes', [.text('Notes')]),
                input(id: 'row-notes', attributes: {'data-agent-native': ''}),
              ]),
            ]),
          ),
        ),
      );
      await pumpEventQueue();
      Future<AgentStatus> press(String target) async =>
          (await registry.act([AgentStep(target, 'press')])).status;
      expect(
        registry.query(within: 'edit').map((entry) => entry.row),
        unorderedEquals(['Straße', 'Straßenbahn']),
      );
      expect(registry.query(within: 'Notes Ada').single.row, 'Ada');
      expect(await press('Edit'), AgentStatus.ambiguous);
      expect(await press('Edit Strass'), AgentStatus.unavailable);
      expect(await press('EDIT STRASSE'), AgentStatus.completed);
      expect(await press('Edit Straßenbahn'), AgentStatus.completed);
      expect(pressed, ['sdk', 'native']);
      final renamed = await registry.act(
        [AgentStep('Edit Straße', 'press')],
        allow: (_, _) async {
          web.document.getElementById('street-name')!.textContent = 'Gasse';
          return true;
        },
      );
      expect(renamed.status, AgentStatus.unavailable);
      expect(pressed, ['sdk', 'native']);
      expect(await press('Edit Gasse'), AgentStatus.completed);
    },
  );

  testClient(
    'native and SDK text editors disclose empty placeholders and redact sensitive fields immediately',
    (tester) async {
      final registry = ObservationRegistry();
      final controller = InputController();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkDomObservation(
            id: 'native',
            child: div([
              input(
                id: 'native-text',
                attributes: {
                  'aria-label': 'Native',
                  'data-agent-native': '',
                  'placeholder': 'Type a name',
                },
              ),
              SdkInput(
                id: 'sdk-text',
                controller: controller,
                label: 'SDK',
                multiline: true,
                placeholder: 'Type a note',
              ),
            ]),
          ),
        ),
      );
      await pumpEventQueue();
      for (final (label, id, initial) in [
        ('Native', 'native-text', 'Type a name'),
        ('SDK', 'sdk-text', 'Type a note'),
      ]) {
        AgentComponent snapshot() => registry.query(within: label).single;
        final node = web.document.getElementById(id)!;
        expect(snapshot().placeholder, initial);
        node.setAttribute('placeholder', 'Updated hint');
        expect(snapshot().placeholder, 'Updated hint');
        expect(
          (await registry.act([
            AgentStep(label, 'setValue', ['hello']),
          ])).status,
          AgentStatus.completed,
        );
        expect(snapshot().placeholder, isNull);
        expect(
          (await registry.act([
            AgentStep(label, 'setValue', ['']),
          ])).status,
          AgentStatus.completed,
        );
        final displayed = node.getAttribute('placeholder');
        expect(displayed, isNotEmpty);
        node.setAttribute('autocomplete', 'one-time-code');
        expect(snapshot().placeholder, isNull);
        expect(snapshot().state, {'value': '[redacted]'});
        expect(snapshot().actions, isEmpty);
        node.removeAttribute('autocomplete');
        expect(snapshot().placeholder, displayed);
      }
      final node = web.document.getElementById('sdk-text')!;
      node.setAttribute('data-agent-secret', '');
      final changes = <ObservedChange>[];
      registry.observe(changes.add);
      controller.setValue('typed');
      expect(changes.single.value, '[redacted]');
      expect(changes.single.previous, '[redacted]');
    },
  );

  testClient('empty suggestions expose the live editor placeholder', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    const options = [SelectOption('one', 'First')];
    final combo = ComboboxController(options);
    final auto = AutocompleteController(options);
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div([
          SdkCombobox(
            id: 'combo',
            label: 'Choices',
            name: 'choice',
            placeholder: 'Pick one',
            controller: combo,
          ),
          SdkAutocomplete(
            id: 'auto',
            label: 'Search',
            placeholder: 'Type a letter',
            controller: auto,
          ),
        ]),
      ),
    );
    await pumpEventQueue();
    AgentComponent snapshot(String label) =>
        registry.query(within: label).single;
    expect(snapshot('Choices').placeholder, 'Pick one');
    expect(snapshot('Search').placeholder, 'Type a letter');
    final root = web.document.getElementById('combo')!;
    final proxy = web.document.createElement('input')
      ..setAttribute('type', 'hidden')
      ..setAttribute('placeholder', 'Internal form field');
    root.prepend(proxy);
    final editor = web.document.getElementById('combo-input')!;
    editor.setAttribute('placeholder', 'Choose a framework');
    expect(snapshot('Choices').placeholder, 'Choose a framework');
    expect(
      (await registry.act([
        AgentStep('Choices', 'setValue', ['one']),
      ])).status,
      AgentStatus.completed,
    );
    expect(snapshot('Choices').placeholder, isNull);
    combo.clear();
    root.setAttribute('data-agent-secret', '');
    expect(snapshot('Choices').placeholder, isNull);
    expect(snapshot('Choices').state, {'value': '[redacted]'});
    root.removeAttribute('data-agent-secret');
    editor.removeAttribute('placeholder');
    expect(snapshot('Choices').placeholder, isNull);
    auto.edit('f');
    expect(snapshot('Search').placeholder, isNull);
  });
  for (final kind in ['checkbox', 'toggle', 'single toggle']) {
    testClient(
      'private $kind reads current DOM privacy and item availability',
      (tester) async {
        final registry = ObservationRegistry();
        final checks = CheckboxGroupController(
          const [CheckboxChoice('a', 'Alpha'), CheckboxChoice('b', 'Beta')],
          initial: ['b'],
        );
        final toggles = ToggleGroupController(
          const [ToggleItem('a', 'Alpha'), ToggleItem('b', 'Beta')],
          multiple: kind == 'toggle',
          deselectable: kind != 'single toggle',
          initial: ['b'],
        );
        tester.pumpComponent(
          SdkObservationScope(
            registry: registry,
            child: div(id: 'group-area', [
              if (kind == 'checkbox')
                SdkCheckboxGroup(
                  id: 'choices',
                  label: 'Choices',
                  parentLabel: 'All',
                  controller: checks,
                )
              else
                SdkToggleGroup(
                  id: 'choices',
                  label: 'Choices',
                  controller: toggles,
                ),
            ]),
          ),
        );
        await pumpEventQueue();
        final root = web.document.getElementById('group-area')!;
        final item = web.document.getElementById('choices-a')!;
        final ref = registry.query(within: 'Choices').single.ref;
        final keep = AgentStep(ref, 'setValue', ['b']);
        for (final attribute in ['aria-disabled', 'disabled']) {
          final result = await registry.act(
            [keep],
            allow: (_, _) async {
              root.setAttribute('data-agent-secret', '');
              item.setAttribute(attribute, 'true');
              return true;
            },
          );
          expect(result.status, AgentStatus.refused);
          final snapshots = registry.snapshot();
          for (final entry in snapshots) {
            expect(entry.state, {'value': '[redacted]'});
            if (entry.ref != ref) {
              expect(entry.label, isNull);
              expect(entry.actions, isEmpty);
            }
          }
          root.removeAttribute('data-agent-secret');
          expect((await registry.act([keep])).status, AgentStatus.completed);
          expect(
            (await registry.act([
              AgentStep(ref, 'setValue', ['a']),
            ])).status,
            AgentStatus.refused,
          );
          item.removeAttribute(attribute);
        }
        root.setAttribute('data-agent-secret', '');
        expect(
          (await registry.act([
            AgentStep(ref, 'setValue', ['a']),
          ])).status,
          AgentStatus.completed,
        );
        expect(kind == 'checkbox' ? checks.value : toggles.value, ['a']);
      },
    );
  }
  testClient(
    'multi-choice actions accept a single key and refuse malformed replacements',
    (tester) async {
      final registry = ObservationRegistry();
      const options = [SelectOption('a', 'Alpha'), SelectOption('b', 'Bravo')];
      final checks = CheckboxGroupController(const [
        CheckboxChoice('a', 'A'),
        CheckboxChoice('b', 'B'),
        CheckboxChoice('locked', 'Locked', disabled: true),
      ]);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            SdkCheckboxGroup(id: 'checks', label: 'Checks', controller: checks),
            SdkToggleGroup(
              id: 'toggles',
              label: 'Toggles',
              controller: ToggleGroupController(const [
                ToggleItem('a', 'A'),
                ToggleItem('b', 'B'),
              ], multiple: true),
            ),
            SdkSelect(
              id: 'select',
              label: 'Select items',
              placeholder: 'Choose',
              controller: SelectController(options, multiple: true),
            ),
            SdkCombobox(
              id: 'combo',
              label: 'Combo',
              controller: ComboboxController(options, multiple: true),
            ),
            SdkListbox(
              id: 'list',
              label: 'List',
              controller: ListboxController(options, multiple: true),
            ),
            SdkAccordion(
              id: 'accordion',
              observationLabel: 'Sections',
              controller: AccordionController(['a', 'b'], multiple: true),
              triggerBuilder: (key, _) => .text(key),
              panelBuilder: (key) => .text(key),
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      Future<AgentStatus> write(String label, Object? value) async =>
          (await registry.act([
            AgentStep(label, 'setValue', [value]),
          ])).status;
      for (final label in [
        'Checks',
        'Toggles',
        'Select items',
        'Combo',
        'List',
        'Sections',
      ]) {
        expect(await write(label, 'a'), AgentStatus.completed, reason: label);
        for (final invalid in [
          true,
          ['b', 1],
          'unknown',
        ]) {
          expect(
            await write(label, invalid),
            AgentStatus.refused,
            reason: label,
          );
        }
        expect(registry.query(within: label).single.state['value'], [
          'a',
        ], reason: label);
      }
      for (final label in ['Select items', 'List', 'Combo']) {
        expect(await write(label, ['Bravo', 'a']), AgentStatus.completed);
        expect(
          registry.query(within: label).single.state['value'],
          unorderedEquals(['a', 'b']),
        );
        expect(await write(label, ['a', 'Alpha']), AgentStatus.refused);
      }
      expect(await write('Checks', ['b', 'a']), AgentStatus.completed);
      expect(checks.value, ['a', 'b']);
      expect(await write('Checks', 'locked'), AgentStatus.refused);
      checks.sync(['locked']);
      expect(await write('Checks', 'b'), AgentStatus.refused);
      expect(checks.value, ['locked']);
    },
  );

  testClient('named sections distinguish duplicate native and SDK controls', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final pressed = <String>[];
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkDomObservation(
          id: 'named-sections',
          child: div([
            section(
              id: 'agent-drafts',
              attributes: {'aria-label': 'Drafts'},
              [
                button(
                  attributes: {'data-agent-native': ''},
                  onClick: () => pressed.add('draft'),
                  [.text('Delete')],
                ),
              ],
            ),
            section(
              attributes: {'aria-labelledby': 'account-title'},
              [
                h2(id: 'account-title', [.text('Account')]),
                fieldset([
                  legend([
                    .text('Payments '),
                    span(
                      attributes: {'data-agent-secret': ''},
                      [.text('4242')],
                    ),
                  ]),
                  SdkButton(
                    builder: (_) => .text('Delete'),
                    action: () => pressed.add('payment'),
                  ),
                ]),
              ],
            ),
            fieldset([
              legend(
                attributes: {'data-agent-hidden': ''},
                [.text('Private group')],
              ),
              button(
                attributes: {'data-agent-native': ''},
                onClick: () => pressed.add('ungrouped'),
                [.text('Reset')],
              ),
            ]),
            section([
              h2([.text('Unlabelled content')]),
              button(
                attributes: {'data-agent-native': ''},
                onClick: () => pressed.add('save'),
                [.text('Save')],
              ),
            ]),
          ]),
        ),
      ),
    );
    await pumpEventQueue();
    final deletes = registry.snapshot(query: 'Delete');
    expect(
      deletes.map((entry) => entry.qualifiedLabel),
      unorderedEquals(['Drafts > Delete', 'Account > Payments > Delete']),
    );
    expect(registry.snapshot(query: 'Payments').single.sections, [
      'Account',
      'Payments',
    ]);
    expect(
      registry.query(within: 'Account > Payments > Delete').single.label,
      'Delete',
    );
    expect(registry.snapshot(query: 'Reset').single.sections, isEmpty);
    expect(registry.snapshot(query: 'Save').single.sections, isEmpty);
    expect(registry.snapshot(query: '4242'), isEmpty);
    expect(registry.snapshot(query: 'Private group'), isEmpty);

    Future<AgentStatus> press(String target) async =>
        (await registry.act([AgentStep(target, 'press')])).status;
    expect(await press('Delete'), AgentStatus.ambiguous);
    expect(await press('Account > Payments > Delete'), AgentStatus.completed);
    expect(await press('Drafts > Delete'), AgentStatus.completed);
    expect(pressed, ['payment', 'draft']);

    final drafts = web.document.getElementById('agent-drafts')!;
    final result = await registry.act(
      [AgentStep('Drafts > Delete', 'press')],
      allow: (_, _) async {
        drafts.setAttribute('aria-label', 'Archived');
        return true;
      },
    );
    expect(result.status, AgentStatus.unavailable);
    expect(pressed, ['payment', 'draft']);
    expect(await press('Archived > Delete'), AgentStatus.completed);
    expect(pressed, ['payment', 'draft', 'draft']);
  });

  Future<ObservationRegistry> setShippingStatus(
    ClientTester tester, {
    required Component billing,
    required Component shipping,
    required Object value,
    String label = 'Status',
    String action = 'setValue',
  }) async {
    final registry = ObservationRegistry();
    Component area(String name, Component group) => fieldset([
      legend([
        .text(name),
        span(attributes: {'data-agent-secret': ''}, [.text('Private detail')]),
      ]),
      group,
    ]);
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div([area('Billing', billing), area('Shipping', shipping)]),
      ),
    );
    await pumpEventQueue();
    expect(
      registry
          .snapshot()
          .where((entry) => entry.label == label)
          .map((entry) => entry.qualifiedLabel),
      unorderedEquals(['Billing > $label', 'Shipping > $label']),
    );
    expect(registry.snapshot(query: 'Private detail'), isEmpty);
    Future<AgentStatus> setStatus(String target) async => (await registry.act([
      AgentStep(target, action, [value]),
    ])).status;
    expect(await setStatus(label), AgentStatus.ambiguous);
    expect(await setStatus('Shipping > $label'), AgentStatus.completed);
    return registry;
  }

  testClient(
    'composites follow names on their own roots, including with one item',
    (tester) async {
      final registry = ObservationRegistry();
      const ids = 'public-name protected-name';
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            span(id: 'public-name', [.text('Original')]),
            span(
              id: 'protected-name',
              attributes: {'data-agent-secret': ''},
              [.text('Private detail')],
            ),
            SdkCheckboxGroup(
              id: 'checks',
              labelledBy: ids,
              controller: CheckboxGroupController(const [
                CheckboxChoice('x', 'Only checkbox'),
              ]),
            ),
            SdkRadioGroup<String>(
              id: 'radios',
              label: 'Radio fallback',
              labelledBy: ids,
              controller: RadioController(['x']),
              itemBuilder: (_, _) => .text('Only radio'),
            ),
            SdkToggleGroup(
              id: 'toggles',
              labelledBy: ids,
              controller: ToggleGroupController(const [
                ToggleItem('x', 'Only toggle'),
              ]),
            ),
            SdkTree(
              id: 'tree',
              labelledBy: ids,
              controller: TreeController([TreeItem('x', 'Only tree item')]),
            ),
            SdkAccordion(
              id: 'accordion',
              labelledBy: ids,
              controller: AccordionController(['x']),
              triggerBuilder: (_, _) => .text('Only section'),
              panelBuilder: (_) => .text('Panel'),
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      expect(registry.query(within: 'Original'), hasLength(5));
      expect(registry.query(text: 'Private detail'), isEmpty);
      final heading = web.document.getElementById('public-name')!;
      heading.textContent = 'Updated';
      expect(registry.query(within: 'Original'), isEmpty);
      expect(registry.query(within: 'Updated'), hasLength(5));
      heading.setAttribute('data-agent-hidden', '');
      expect(
        registry.snapshot(component: 'radio').single.label,
        'Radio fallback',
      );
      for (final kind in [
        'checkbox-group',
        'toggle-group',
        'tree',
        'accordion',
      ]) {
        expect(registry.snapshot(component: kind).single.label, isNull);
      }
      final tree = web.document.getElementById('tree')!;
      tree.setAttribute('aria-label', 'Files');
      expect(registry.query(within: 'Files').single.component, 'tree');
      final result = await registry.act(
        [
          AgentStep('Files', 'setSelected', ['x']),
        ],
        allow: (_, _) async {
          tree.setAttribute('aria-label', 'Renamed');
          return true;
        },
      );
      expect(result.status, AgentStatus.unavailable);
      expect(
        registry.query(within: 'Renamed').single.state['selected'],
        isEmpty,
      );
    },
  );

  testClient(
    'unnamed groups inherit their nearest legends and yield to authored names',
    (tester) async {
      final registry = ObservationRegistry();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: fieldset([
            legend([.text('Outer')]),
            fieldset([
              legend([.text('Options')]),
              span(
                id: 'extra',
                attributes: {'data-slot': 'field-legend'},
                [.text('today')],
              ),
              SdkRadioGroup<String>(
                id: 'radios',
                controller: RadioController(['x']),
                itemBuilder: (_, _) => .text('Alpha'),
              ),
              SdkCheckboxGroup(
                id: 'checks',
                controller: CheckboxGroupController(const [
                  CheckboxChoice('x', 'Alpha'),
                ]),
              ),
              fieldset([
                legend([.text('Nested')]),
              ]),
            ]),
          ]),
        ),
      );
      await pumpEventQueue();
      final radio = web.document.getElementById('radios')!;
      final checks = web.document.getElementById('checks')!;
      final ids = radio.getAttribute('aria-labelledby')!.split(' ');
      expect(checks.getAttribute('aria-labelledby'), ids.join(' '));
      expect(ids, hasLength(2));
      expect(web.document.getElementById(ids.first)!.textContent, 'Options');
      expect(ids.last, 'extra');
      expect(registry.query(within: 'Options today'), hasLength(2));
      radio.setAttribute('aria-label', 'Own name');
      (radio.querySelector('input') as web.HTMLElement).focus();
      await pumpEventQueue();
      expect(radio.hasAttribute('aria-labelledby'), isFalse);
      expect(registry.query(within: 'Own name').single.component, 'radio');
      // A name the page takes back gives way to the legends again.
      radio.removeAttribute('aria-label');
      await pumpEventQueue();
      expect(radio.getAttribute('aria-labelledby'), ids.join(' '));
      radio.setAttribute('aria-label', 'Own name');
      await pumpEventQueue();
      checks.setAttribute('aria-labelledby', 'extra');
      (checks.querySelector('button') as web.HTMLElement).focus();
      expect(checks.getAttribute('aria-labelledby'), 'extra');
      expect(
        registry.query(within: 'today').single.component,
        'checkbox-group',
      );
    },
  );

  testClient('fieldset legends qualify radio group actions', (tester) async {
    final billing = RadioController(['ready']);
    final shipping = RadioController(['ready']);
    Component group(String id, RadioController<String> controller) =>
        SdkRadioGroup<String>(
          id: id,
          label: 'Status',
          controller: controller,
          itemBuilder: (value, _) => .text(value),
        );
    await setShippingStatus(
      tester,
      billing: group('billing-radio', billing),
      shipping: group('shipping-radio', shipping),
      value: 'ready',
    );
    expect(billing.value, isNull);
    expect(shipping.value, 'ready');
  });

  testClient('fieldset legends qualify checkbox group actions', (tester) async {
    const choices = [CheckboxChoice('ready', 'Ready')];
    final billing = CheckboxGroupController(choices);
    final shipping = CheckboxGroupController(choices);
    await setShippingStatus(
      tester,
      billing: SdkCheckboxGroup(
        id: 'billing-checks',
        label: 'Status',
        controller: billing,
      ),
      shipping: SdkCheckboxGroup(
        id: 'shipping-checks',
        label: 'Status',
        controller: shipping,
      ),
      value: ['ready'],
    );
    expect(billing.value, isEmpty);
    expect(shipping.value, ['ready']);
  });

  testClient('fieldset legends qualify toggle group actions', (tester) async {
    const items = [ToggleItem('ready', 'Ready'), ToggleItem('sent', 'Sent')];
    final billing = ToggleGroupController(items, multiple: true);
    final shipping = ToggleGroupController(items, multiple: true);
    final registry = await setShippingStatus(
      tester,
      billing: SdkToggleGroup(
        id: 'billing-toggles',
        label: 'Status',
        controller: billing,
      ),
      shipping: SdkToggleGroup(
        id: 'shipping-toggles',
        label: 'Status',
        controller: shipping,
      ),
      value: ['ready'],
    );
    final result = await registry.act([
      AgentStep('Shipping > Status', 'toggle', ['sent']),
    ]);
    expect(result.status, AgentStatus.completed);
    expect(billing.value, isEmpty);
    expect(shipping.value, ['ready', 'sent']);
  });

  testClient('individual checkboxes use live names and qualified targets', (
    tester,
  ) async {
    final billing = CheckboxController();
    final shipping = CheckboxController();
    SdkCheckbox check(CheckboxController controller) => SdkCheckbox(
      controller: controller,
      keepIndicatorMounted: true,
      indicatorBuilder: (_) => .text('Decorative mark'),
      child: .text('Notifications'),
    );
    final registry = await setShippingStatus(
      tester,
      billing: check(billing),
      shipping: check(shipping),
      label: 'Notifications',
      action: 'setChecked',
      value: true,
    );
    expect(billing.value, CheckState.unchecked);
    expect(shipping.value, CheckState.checked);
    expect(registry.snapshot(query: 'Decorative mark'), isEmpty);
    final button =
        web.document.querySelectorAll('button[role=checkbox]').item(1)
            as web.Element;
    button.setAttribute('aria-label', 'Delivery updates');
    expect(
      registry.snapshot(query: 'Delivery updates').single.qualifiedLabel,
      'Shipping > Delivery updates',
    );
  });

  testClient(
    'individual switches use qualified names and retain explicit IDs',
    (tester) async {
      final billing = SwitchController();
      final shipping = SwitchController();
      final registry = await setShippingStatus(
        tester,
        billing: SdkSwitch(controller: billing, child: .text('Notifications')),
        shipping: div([
          SdkSwitch(controller: shipping, child: .text('Notifications')),
          SdkSwitch(id: 'legacy-id', child: .text('Display text')),
        ]),
        label: 'Notifications',
        action: 'setChecked',
        value: true,
      );
      expect(billing.value, isFalse);
      expect(shipping.value, isTrue);
      expect(
        (await registry.act([
          AgentStep('legacy-id', 'setChecked', [true]),
        ])).status,
        AgentStatus.completed,
      );
    },
  );

  testClient('qualified SDK actions reveal the right unmounted control', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final draftSettings = AccordionController(['filters']);
    final accountSettings = AccordionController(['filters']);
    final draftStatus = SelectController(const [
      SelectOption('ready', 'Ready'),
    ]);
    final accountStatus = SelectController(const [
      SelectOption('ready', 'Ready'),
    ]);

    Component settings(
      String id,
      String region,
      AccordionController accordion,
      SelectController status,
    ) => section(
      attributes: {'aria-label': region},
      [
        SdkAccordion(
          id: '$id-settings',
          observationLabel: 'Settings',
          controller: accordion,
          triggerBuilder: (_, _) => .text('Filters'),
          panelBuilder: (_) => SdkSelect(
            id: '$id-status',
            label: 'Status',
            placeholder: 'Choose status',
            controller: status,
          ),
        ),
      ],
    );

    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div([
          settings('drafts', 'Drafts', draftSettings, draftStatus),
          settings('account', 'Account', accountSettings, accountStatus),
        ]),
      ),
    );
    await pumpEventQueue();
    final unregister = registry.registerRevealPath(
      AgentRevealPath('Account > Filters > Status', [
        AgentStep('Account > Settings', 'open', ['filters']),
      ], settled: pumpEventQueue),
    );
    addTearDown(unregister);
    expect(registry.revealTargets(), ['Account > Filters > Status']);
    expect(registry.snapshot(query: 'Status'), isEmpty);
    final ambiguous = await registry.act([
      AgentStep('Settings', 'open', ['filters']),
    ]);
    expect(ambiguous.status, AgentStatus.ambiguous);

    final result = await registry.act([
      AgentStep('Account > Filters > Status', 'setValue', ['ready']),
    ]);
    expect(result.status, AgentStatus.completed);
    expect(accountSettings.isOpen('filters'), isTrue);
    expect(accountStatus.selected, 'ready');
    expect(draftSettings.isOpen('filters'), isFalse);
    expect(draftStatus.selected, isNull);
    expect(registry.revealTargets(), isEmpty);
    final target = registry.snapshot(query: 'Status').single;
    expect(target.qualifiedLabel, 'Account > Filters > Status');
  });

  testClient(
    'shadow roots resolve local labels and honor private host ancestry',
    (tester) async {
      final registry = ObservationRegistry();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            span(id: 'shadow-label', [.text('Document label')]),
            div(id: 'shadow-host', []),
            SdkDomObservation(
              id: 'shadow-controls',
              child: div([
                span(id: 'shadow-label', [.text('Local label')]),
                input(
                  attributes: {
                    'aria-labelledby': 'shadow-label',
                    'data-agent-native': '',
                  },
                ),
              ]),
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      final host = web.document.getElementById('shadow-host')!;
      final root = web.document.getElementById('shadow-controls')!;
      final originalParent = root.parentNode!;
      final shadow = host.attachShadow(web.ShadowRootInit(mode: 'open'));
      shadow.appendChild(root);
      try {
        expect(registry.query(text: 'Local label').single.label, 'Local label');
        expect(registry.query(text: 'Document label'), isEmpty);
        host.setAttribute('data-agent-secret', '');
        expect(registry.query(text: 'Local label'), isEmpty);
      } finally {
        originalParent.appendChild(root);
      }
    },
  );

  testClient('private label text never enters live agent control names', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div([
          span(id: 'outside-name', [
            .text('Release '),
            span(id: 'private-label', [.text('internal-code')]),
          ]),
          SdkDomObservation(
            id: 'observed-names',
            child: input(
              type: InputType.text,
              attributes: {
                'data-agent-native': '',
                'aria-labelledby': 'outside-name',
              },
            ),
          ),
          SdkButton(
            action: () {},
            builder: (_) => span([
              .text('Apply '),
              span(
                attributes: {'data-agent-hidden': ''},
                [.text('secret step')],
              ),
            ]),
          ),
        ]),
      ),
    );
    await pumpEventQueue();
    final original = registry.query(text: 'Release internal-code').single;
    web.document
        .getElementById('private-label')!
        .setAttribute('data-agent-secret', '');
    expect(registry.query(text: 'internal-code'), isEmpty);
    expect(registry.query(text: 'secret step'), isEmpty);
    expect(registry.query(text: 'Apply').single.label, 'Apply');
    final renamed = registry.query(text: 'Release').single;
    expect(renamed.label, 'Release');
    expect(renamed.ref, original.ref);
    expect(
      (await registry.act([
        AgentStep('Release internal-code', 'setValue', ['X']),
      ])).status,
      AgentStatus.unavailable,
    );
  });

  testClient(
    'marked native controls join observation and honor dynamic privacy and confirmation',
    (tester) async {
      final registry = ObservationRegistry(), history = SdkHistory(registry);
      var saves = 0;
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkDomObservation(
            id: 'observed-native',
            child: div([
              label(attributes: {'for': 'native-title'}, [.text('Title')]),
              input(
                id: 'native-title',
                type: InputType.text,
                value: 'Draft',
                attributes: {'data-agent-native': ''},
              ),
              label(
                attributes: {'for': 'native-private'},
                [.text('Secret key')],
              ),
              input(
                id: 'native-private',
                type: InputType.password,
                value: 'private',
                attributes: {'data-agent-native': ''},
              ),
              select(
                id: 'native-filters',
                multiple: true,
                attributes: {'data-agent-native': '', 'aria-label': 'Filters'},
                [
                  option(value: 'test', [.text('Test')]),
                  option(value: 'release', [.text('Release')]),
                ],
              ),
              button(
                id: 'native-save',
                attributes: {
                  'data-agent-native': '',
                  'data-agent-confirm': 'Save now?',
                },
                onClick: () => saves++,
                [.text('Save draft')],
              ),
              button(onClick: () => fail('unmarked'), [.text('Unmarked')]),
            ]),
          ),
        ),
      );
      await pumpEventQueue();
      expect(registry.query(text: 'Unmarked'), isEmpty);
      expect(registry.query(text: 'Secret key').single.state, {
        'value': '[redacted]',
      });
      expect(registry.query(text: 'Secret key').single.actions, isEmpty);
      expect(
        registry
            .query(within: 'Filters', text: 'release')
            .single
            .items
            .single
            .value,
        'release',
      );
      final title =
          web.document.getElementById('native-title') as web.HTMLInputElement;
      final edited = await registry.act([
        AgentStep('Title', 'setValue', ['Updated']),
        AgentStep('Filters', 'setValue', [
          ['release', 'test'],
        ]),
      ]);
      expect(edited.status, AgentStatus.completed);
      expect(title.value, 'Updated');
      expect(history.entries.first.source, ChangeSource.agent);
      expect(history.seek(0), true);
      expect(title.value, 'Draft');
      final press = AgentStep('Save draft', 'press');
      expect(
        (await registry.act([press])).status,
        AgentStatus.confirmationRequired,
      );
      expect(
        (await registry.act([press], allow: (_, __) => true)).status,
        AgentStatus.completed,
      );
      expect(saves, 1);
      title.setAttribute('autocomplete', 'one-time-code');
      expect(registry.query(text: 'Title').single.state, {
        'value': '[redacted]',
      });
      title.setAttribute('data-agent-hidden', '');
      expect(registry.query(text: 'Title'), isEmpty);
      expect(
        (await registry.act([
          AgentStep('Title', 'setValue', ['Hidden']),
        ])).status,
        AgentStatus.unavailable,
      );
      (web.document.getElementById('native-save') as web.HTMLElement).remove();
      await pumpEventQueue();
      expect(registry.query(text: 'Save draft'), isEmpty);
      history.dispose();
    },
  );

  testClient(
    'a declared path reveals a closed section before applying an agent step',
    (tester) async {
      final registry = ObservationRegistry();
      final settings = AccordionController(['notifications']);
      final digest = InputController(initial: 'Weekly');
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkAccordion(
            id: 'settings-route',
            observationLabel: 'Settings',
            controller: settings,
            triggerBuilder: (_, _) => .text('Notifications'),
            panelBuilder: (_) => SdkInput(
              id: 'live-digest',
              label: 'Digest frequency',
              controller: digest,
            ),
          ),
        ),
      );
      await pumpEventQueue();
      expect(registry.query(text: 'Digest'), isEmpty);
      final unregister = registry.registerRevealPath(
        AgentRevealPath('Digest frequency', [
          AgentStep('Settings', 'open', ['notifications']),
        ], settled: () => pumpEventQueue()),
      );
      expect(registry.revealTargets(query: 'digest'), ['Digest frequency']);
      final calls = <String>[];
      final result = await registry.act(
        [
          AgentStep.expect('Digest frequency', 'Weekly'),
          AgentStep('Digest frequency', 'setValue', ['Daily']),
          AgentStep.expect('Digest frequency', 'Weekly'),
          AgentStep('Digest frequency', 'setValue', ['Never']),
        ],
        allow: (control, _) {
          calls.add(control.label!);
          return true;
        },
      );
      await pumpEventQueue();
      expect(calls, ['Settings', 'Digest frequency']);
      expect(result.status, AgentStatus.refused);
      expect(result.completed, 2);
      expect(digest.value, 'Daily');
      expect(
        (web.document.getElementById(
          'live-digest',
        ) as web.HTMLInputElement).value,
        'Daily',
      );
      expect(registry.revealTargets(), isEmpty);
      unregister();
    },
  );

  testClient(
    'date picker restores ranges and one-time codes stay redacted throughout history',
    (tester) async {
      final registry = ObservationRegistry(), history = SdkHistory(registry);
      final otp = OtpController();
      final picker = DatePickerController(range: true, locale: 'de');
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            SdkOtpInput(id: 'otp', label: 'Code', controller: otp),
            SdkDatePicker(id: 'period', label: 'Period', controller: picker),
          ]),
        ),
      );
      await pumpEventQueue();
      final code = registry.snapshot(query: 'Code').single;
      expect(code.actions, isEmpty);
      otp.setValue('123456');
      expect(registry.snapshot(query: 'Code').single.state, {
        'value': '[redacted]',
      });
      final record = history.entries.single;
      expect(record.previous, '[redacted]');
      expect(record.value, '[redacted]');
      expect(record.redacted, true);
      final result = await registry.act([
        AgentStep('Period', 'setValue', [
          ['2026-05-08', '2026-05-11'],
        ]),
      ]);
      expect(result.status, AgentStatus.completed);
      expect(picker.text(1), '11.05.2026');
      expect(registry.snapshot(query: 'Period').single.state['value'], [
        '2026-05-08',
        '2026-05-11',
      ]);
      expect(history.seek(1), true);
      expect(picker.value, isEmpty);
      expect(history.seek(0), false);
      history.dispose();
    },
  );

  testClient(
    'JSON arrays update live slider thumbs and history restores them',
    (tester) async {
      final registry = ObservationRegistry(),
          history = SdkHistory(registry, keys: {'values'});
      final c = SliderController(initial: [20, 80]);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkSlider(
            id: 'price',
            controller: c,
            thumbLabel: (i) => i == 0 ? 'Minimum price' : 'Maximum price',
          ),
        ),
      );
      await pumpEventQueue();
      expect(
        (await registry.act([
          AgentStep('Minimum price', 'setValues', [
            <Object?>[25, 70],
          ]),
        ])).status,
        AgentStatus.completed,
      );
      expect(c.values, [25, 70]);
      expect(history.entries.single.source, ChangeSource.agent);
      expect(
        (await registry.act([
          AgentStep('Minimum price', 'setValues', [
            <Object?>[10, 'invalid'],
          ]),
        ])).status,
        AgentStatus.refused,
      );
      expect(c.values, [25, 70]);
      expect(history.seek(0), true);
      expect(c.values, [20, 80]);
      history.dispose();
    },
  );
  testClient(
    'agent edits reach the native input and disabled fieldsets block actions',
    (tester) async {
      final registry = ObservationRegistry();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: fieldset(id: 'controls', [
            SdkInput(
              id: 'title',
              label: 'Title',
              controller: InputController(),
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      final setTitle = AgentStep('Title', 'setValue', ['Export']);
      expect((await registry.act([setTitle])).status, AgentStatus.completed);
      await pumpEventQueue();
      final el = web.document.getElementById('title') as web.HTMLInputElement;
      expect(el.value, 'Export');
      (web.document.getElementById(
        'controls',
      ) as web.HTMLFieldSetElement).disabled = true;
      expect(registry.snapshot().single.actions, isEmpty);
      expect(
        (await registry.act([AgentStep('Title', 'clear')])).status,
        AgentStatus.unavailable,
      );
      expect(el.value, 'Export');
    },
  );

  testClient(
    'text editor history restores its native value and redacts a revealed password',
    (tester) async {
      final registry = ObservationRegistry(),
          editor = InputController(initial: 'before'),
          password = PasswordController(visible: true);
      final history = SdkHistory(registry);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            SdkInput(id: 'title', controller: editor),
            SdkPasswordInput(
              id: 'password',
              label: 'Secret',
              controller: password,
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      editor.setValue('after');
      expect(history.seek(0), true);
      await pumpEventQueue();
      expect(
        (web.document.getElementById('title') as web.HTMLInputElement).value,
        'before',
      );
      password.setValue('secret');
      expect(history.entries.single.redacted, true);
      expect(history.entries.single.value, '[redacted]');
      expect(history.seek(0), false);
      history.dispose();
    },
  );
  testClient(
    'a scoped toggle participates in history and undo updates its native state',
    (tester) async {
      final registry = ObservationRegistry();
      final history = SdkHistory(registry);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkToggle(id: 'pin', child: span([])),
        ),
      );
      await pumpEventQueue();
      final button =
          web.document.getElementById('pin') as web.HTMLButtonElement;
      button.click();
      await pumpEventQueue();
      expect(history.entries.single.value, true);
      expect(button.getAttribute('aria-pressed'), 'true');
      expect(history.seek(0), true);
      await pumpEventQueue();
      expect(button.getAttribute('aria-pressed'), 'false');
      history.dispose();
    },
  );
}
