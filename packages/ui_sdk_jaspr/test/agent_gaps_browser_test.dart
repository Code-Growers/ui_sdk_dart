@TestOn('browser')
library;

// Ports of upstream agent tests about what is on the page: agent.test.ts,
// agent-security.test.ts and agent-marks.test.ts.
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show Component, ValueKey;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

import 'remount.dart';

// Two checkboxes named `label`, the second inside a wrapper with `attributes`.
Component twoChecks(
  ObservationRegistry registry,
  String label,
  CheckboxController shown,
  CheckboxController wrapped,
  Map<String, String> attributes,
) => SdkObservationScope(
  registry: registry,
  child: div([
    SdkCheckbox(controller: shown, child: .text(label)),
    div(id: 'wrapper', attributes: attributes, [
      SdkCheckbox(controller: wrapped, child: .text(label)),
    ]),
  ]),
);

void main() {
  testClient(
    "a component whose elements are all hidden, like one in a closed dialog, isn't on the page",
    (tester) async {
      final registry = ObservationRegistry();
      final shown = CheckboxController(), closed = CheckboxController();
      tester.pumpComponent(
        twoChecks(registry, 'Status', shown, closed, {'hidden': ''}),
      );
      await pumpEventQueue();
      expect(
        registry.snapshot().where((entry) => entry.label == 'Status'),
        hasLength(1),
      );
      final outcome = await registry.act([
        AgentStep('Status', 'setChecked', [true]),
      ]);
      expect(outcome.status, AgentStatus.completed);
      expect(shown.value, CheckState.checked);
      expect(closed.value, CheckState.unchecked);
    },
  );

  testClient(
    "a component in a popup that's animating out, like a menu after a choice, isn't on the page",
    (tester) async {
      final registry = ObservationRegistry();
      final shown = CheckboxController(), leaving = CheckboxController();
      tester.pumpComponent(
        twoChecks(registry, 'Release notes', shown, leaving, {
          'data-ending-style': '',
        }),
      );
      await pumpEventQueue();
      expect(
        registry.snapshot().where((entry) => entry.label == 'Release notes'),
        hasLength(1),
      );
      final outcome = await registry.act([
        AgentStep('Release notes', 'setChecked', [true]),
      ]);
      expect(outcome.status, AgentStatus.completed);
      expect(shown.value, CheckState.checked);
    },
  );

  testClient("a component inside aria-hidden isn't on the page", (
    tester,
  ) async {
    final registry = ObservationRegistry();
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div([
          SdkCheckbox(controller: CheckboxController(), child: .text('Shown')),
          div(
            attributes: {'aria-hidden': 'true'},
            [
              SdkCheckbox(
                controller: CheckboxController(),
                child: .text('Decorative'),
              ),
            ],
          ),
        ]),
      ),
    );
    await pumpEventQueue();
    expect(
      registry
          .snapshot()
          .where((entry) => !entry.offPage)
          .map((entry) => entry.label),
      ['Shown'],
    );
  });

  testClient("a component hidden with visibility: hidden isn't on the page", (
    tester,
  ) async {
    final registry = ObservationRegistry();
    var pressed = 0;
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div(styles: Styles(raw: {'visibility': 'hidden'}), [
          SdkButton(action: () => pressed++, builder: (_) => .text('Save')),
        ]),
      ),
    );
    await pumpEventQueue();
    expect(registry.snapshot().where((entry) => !entry.offPage), isEmpty);
    final outcome = await registry.act([AgentStep('Save', 'press')]);
    expect(outcome.status, isNot(AgentStatus.completed));
    expect(pressed, 0);
  });

  testClient(
    'takes nothing from an agent inside an inert region, like a person',
    (tester) async {
      final registry = ObservationRegistry();
      var asked = 0;
      final terms = CheckboxController();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div(
            attributes: {'inert': ''},
            [SdkCheckbox(controller: terms, child: .text('Accept the terms'))],
          ),
        ),
      );
      await pumpEventQueue();
      final entry = registry.snapshot().single;
      for (final args in [
        [true],
        [false],
      ]) {
        final outcome = await registry.act(
          [AgentStep(entry.ref, 'setChecked', args)],
          allow: (_, _) {
            asked++;
            return true;
          },
        );
        expect(outcome.status, isNot(AgentStatus.completed));
      }
      await registry.act(
        [AgentStep('Nothing by this name', 'press')],
        allow: (_, _) {
          asked++;
          return true;
        },
      );
      expect(asked, 0);
      expect(terms.value, CheckState.unchecked);
    },
  );

  testClient("a hidden input is left out too, and isn't kept after it leaves", (
    tester,
  ) async {
    final registry = ObservationRegistry();
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkDomObservation(
          id: 'native',
          child: div([
            input(
              type: InputType.hidden,
              id: 'token',
              attributes: {'data-agent-native': '', 'aria-label': 'Token'},
              value: 'abc',
            ),
            input(
              id: 'name',
              attributes: {'data-agent-native': '', 'aria-label': 'Name'},
            ),
          ]),
        ),
      ),
    );
    await pumpEventQueue();
    await pumpEventQueue();
    expect(registry.snapshot().map((entry) => entry.label), ['Name']);
    web.document.getElementById('token')!.remove();
    await pumpEventQueue();
    expect(registry.snapshot().map((entry) => entry.label), ['Name']);
  });

  testClient('a password field is secret whatever the case of its type', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkDomObservation(
          id: 'native',
          child: input(
            id: 'pin',
            attributes: {
              'data-agent-native': '',
              'aria-label': 'PIN',
              'type': 'PassWord',
            },
            value: '1234',
          ),
        ),
      ),
    );
    await pumpEventQueue();
    await pumpEventQueue();
    final entry = registry.snapshot().single;
    expect(entry.label, 'PIN');
    expect(entry.state, {'value': '[redacted]'});
  });

  group('agent-sheet-label', () {
    Future<AgentComponent> openSheet(
      ClientTester tester, {
      required String label,
      bool inputInPopup = false,
    }) async {
      final registry = ObservationRegistry();
      final c = ComboboxController(const [
        SelectOption('apple', 'Apple'),
        SelectOption('mango', 'Mango'),
      ]);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkCombobox(
            id: 'fruit',
            label: label,
            controller: c,
            inputInPopup: inputInPopup,
            presentation: PopupPresentation.sheet,
          ),
        ),
      );
      await pumpEventQueue();
      c.show();
      await pumpEventQueue();
      await pumpEventQueue();
      expect(c.isOpen, true);
      return registry.snapshot(component: 'combobox').single;
    }

    // An autocomplete is a combobox whose field is its own editor.
    testClient("an autocomplete open as a sheet keeps its field's name", (
      tester,
    ) async {
      expect((await openSheet(tester, label: 'Fruit')).label, 'Fruit');
    });

    testClient(
      "a combobox open as a sheet keeps its trigger's name over its search field",
      (tester) async {
        final entry = await openSheet(
          tester,
          label: 'Country',
          inputInPopup: true,
        );
        expect(entry.label, 'Country');
      },
    );
  });

  testClient(
    'a multiple select whose items show only while open takes them by label',
    (tester) async {
      final registry = ObservationRegistry();
      final tags = SelectController(const [
        SelectOption('bug', 'Bug'),
        SelectOption('docs', 'Docs'),
      ], multiple: true);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkSelect(
            id: 'tags',
            label: 'Tags',
            placeholder: 'Choose',
            controller: tags,
          ),
        ),
      );
      await pumpEventQueue();
      // Closed, the select renders no options.
      expect(web.document.querySelector('[role=option]'), isNull);
      final outcome = await registry.act([
        AgentStep('Tags', 'setValue', [
          ['Bug', 'Docs'],
        ]),
      ]);
      expect(outcome.message, isNull);
      expect(outcome.status, AgentStatus.completed);
      expect(tags.selectedValues, ['bug', 'docs']);
    },
  );

  testClient('setValue refuses a disabled option that is hidden', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final region = SelectController(const [
      SelectOption('fra', 'Frankfurt', disabled: true),
      SelectOption('tyo', 'Tokyo'),
    ]);
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkSelect(
          id: 'region',
          label: 'Region',
          placeholder: 'Choose',
          controller: region,
        ),
      ),
    );
    await pumpEventQueue();
    // Closed, its options are hidden: none renders.
    expect(web.document.querySelector('[role=option]'), isNull);
    for (final value in ['fra', 'Frankfurt']) {
      final outcome = await registry.act([
        AgentStep('Region', 'setValue', [value]),
      ]);
      expect(outcome.status, isNot(AgentStatus.completed));
    }
    expect(region.selected, isNull);
  });

  // Authored tabs, whose items an agent reads by their rendered text: Dart
  // lists, selects and trees take their items' labels from data.
  Future<(ObservationRegistry, String? Function())> mountTabs(
    ClientTester tester,
    String label,
    Map<String, Component> tabs,
  ) async {
    final registry = ObservationRegistry();
    String? selected;
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkPrimitive(
          definition: tabsPrimitive,
          options: SdkTabsOptions.declarative(
            onValueChange: (change) => selected = change.value,
          ),
          observationLabel: label,
          builder: (instance) => SdkDomPart(
            slot: 'root',
            tag: 'div',
            children: [
              SdkDomPart(
                slot: 'list',
                tag: 'div',
                attributes: const {'role': 'tablist'},
                children: [
                  for (final MapEntry(key: value, value: content)
                      in tabs.entries)
                    SdkPrimitivePart(
                      key: ValueKey(value),
                      slot: 'tab',
                      properties: {'value': value},
                      builder: (_) {
                        final view = instance.parts.tab.resolve(value);
                        return button(
                          id: view.id,
                          attributes: {
                            'role': 'tab',
                            'aria-selected': '${view.selected}',
                          },
                          events: {'click': (event) => view.press(event)},
                          [content],
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await pumpEventQueue();
    await pumpEventQueue();
    return (registry, () => selected);
  }

  testClient(
    "an item's label puts a space between its blocks, as it reads on the page",
    (tester) async {
      final (registry, selected) = await mountTabs(tester, 'Plan', {
        'starter': Component.fragment([
          div([.text('Starter')]),
          div([.text(r'$12')]),
        ]),
        'team': Component.fragment([
          span([.text('Team')]),
          div([
            b([.text(r'$2')]),
            .text('4'),
          ]),
          span([.text('per seat')]),
        ]),
        'business': Component.fragment([
          span([.text('Busi')]),
          span([.text('ness')]),
        ]),
      });
      expect(
        registry
            .snapshot()
            .singleWhere((entry) => entry.label == 'Plan')
            .items
            .map((item) => (item.value, item.label)),
        [
          ('starter', r'Starter $12'),
          ('team', r'Team $24 per seat'),
          ('business', 'Business'),
        ],
      );
      final outcome = await registry.act([
        AgentStep('Plan', 'setValue', [r'Team $24 per seat']),
      ]);
      expect(outcome.message, isNull);
      expect(selected(), 'team');
    },
  );

  testClient(
    "item labels read as text: spaces collapsed, and without a nested item's text",
    (tester) async {
      final (registry, _) = await mountTabs(tester, 'Views', {
        'active': Component.fragment([
          .text('\n  active\n  '),
          span([.text('12')]),
          .text('\n'),
        ]),
        'activity': Component.fragment([
          .text('\n  activity\n  '),
          span([.text('2')]),
          .text('\n'),
        ]),
      });
      expect(
        registry
            .snapshot()
            .singleWhere((entry) => entry.label == 'Views')
            .items
            .map((item) => item.label),
        ['active 12', 'activity 2'],
      );
    },
  );

  testClient(
    "an item's label leaves out text a screen reader skips, like its check mark",
    (tester) async {
      final (registry, _) = await mountTabs(tester, 'People', {
        for (final name in ['Ada Lovelace', 'Alan Turing'])
          name: Component.fragment([
            span(attributes: const {'aria-hidden': 'true'}, [.text('✓')]),
            .text(name),
          ]),
      });
      expect(
        registry
            .snapshot()
            .singleWhere((entry) => entry.label == 'People')
            .items
            .map((item) => item.label),
        ['Ada Lovelace', 'Alan Turing'],
      );
    },
  );

  testClient('what a closing panel still holds counts as gone', (tester) async {
    final registry = ObservationRegistry();
    final leaving = CheckboxController();
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div(
          attributes: const {'data-ending-style': ''},
          [SdkCheckbox(controller: leaving, child: .text('Leaving'))],
        ),
      ),
    );
    await pumpEventQueue();
    final outcome = await registry.act([
      AgentStep('Leaving', 'setChecked', [true]),
    ]);
    expect(outcome.status, isNot(AgentStatus.completed));
    expect(outcome.message, contains('"Leaving"'));
    expect(leaving.value, CheckState.unchecked);
  });

  testClient(
    "a table's header row adds no row text, so a header button is found by its label",
    (tester) async {
      final registry = ObservationRegistry();
      final pressed = <String>[];
      Component press(String text) => SdkButton(
        action: () => pressed.add(text),
        builder: (_) => .text(text),
      );
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: table([
            thead([
              tr([
                th([press('Email')]),
                th([press('Status')]),
              ]),
            ]),
            tbody([
              tr([
                th([.text('Row')]),
                td([press('Edit')]),
              ]),
            ]),
          ]),
        ),
      );
      await pumpEventQueue();
      expect(
        {
          for (final entry in registry.snapshot().where((e) => !e.offPage))
            entry.label: entry.row,
        },
        {'Email': null, 'Status': null, 'Edit': 'Row'},
      );
      final outcome = await registry.act([AgentStep('Email', 'press')]);
      expect(outcome.status, AgentStatus.completed);
      expect(pressed, ['Email']);
    },
  );

  testClient("an empty date field's segment dashes aren't its placeholder", (
    tester,
  ) async {
    final registry = ObservationRegistry();
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkDateInput(
          id: 'due',
          label: 'Due',
          controller: DateInputController(),
        ),
      ),
    );
    await pumpEventQueue();
    final due = registry.snapshot().singleWhere(
      (entry) => entry.label == 'Due',
    );
    expect(due.placeholder, isNull);
  });

  testClient(
    "a number input takes its field's name, not the name of a step button before it",
    (tester) async {
      final registry = ObservationRegistry();
      final people = NumberInputController(initial: 2);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkNumberInput(
            id: 'people',
            label: 'People',
            decrementLabel: 'One fewer person',
            controller: people,
          ),
        ),
      );
      await pumpEventQueue();
      expect(
        registry
            .snapshot()
            .where((entry) => !entry.offPage)
            .map((entry) => entry.label),
        ['People'],
      );
      final outcome = await registry.act([
        AgentStep('People', 'setValue', [4]),
      ]);
      expect(outcome.message, isNull);
      expect(people.value, 4);
    },
  );

  testClient(
    "a date picker is named by its input's label, not by the month its calendar shows",
    (tester) async {
      final registry = ObservationRegistry();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkDatePicker(
            id: 'due',
            label: 'Due date',
            controller: DatePickerController(),
          ),
        ),
      );
      await pumpEventQueue();
      expect(
        registry
            .snapshot()
            .where((entry) => entry.component == 'date-picker')
            .single
            .label,
        'Due date',
      );
    },
  );

  testClient(
    "a select keeps its trigger's name when its popup's search field mounts",
    (tester) async {
      final registry = ObservationRegistry();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkCombobox(
            id: 'fruit',
            label: 'Fruit',
            inputInPopup: true,
            controller: ComboboxController(const [
              SelectOption('apple', 'Apple'),
              SelectOption('pear', 'Pear'),
            ]),
          ),
        ),
      );
      await pumpEventQueue();
      (web.document.getElementById('fruit-trigger')! as web.HTMLElement)
          .click();
      await pumpEventQueue();
      await pumpEventQueue();
      expect(web.document.querySelector('input'), isNotNull);
      expect(registry.snapshot(component: 'combobox').single.label, 'Fruit');
    },
  );

  testClient('a button rendered as a link lists press and takes it', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    var clicks = 0;
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkButton(
          tag: 'a',
          attributes: const {'href': '#docs'},
          action: () => clicks++,
          builder: (_) => .text('Get started'),
        ),
      ),
    );
    await pumpEventQueue();
    final entry = registry.snapshot().single;
    expect(entry.component, 'button');
    expect(entry.label, 'Get started');
    expect(entry.actions, ['press']);
    final outcome = await registry.act([AgentStep('Get started', 'press')]);
    expect(outcome.status, AgentStatus.completed);
    expect(clicks, 1);
  });

  testClient(
    'an input in a group with a clear button is one input, and clears by its label',
    (tester) async {
      final registry = ObservationRegistry();
      final website = InputController(initial: 'example.com');
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            label(htmlFor: 'website', [.text('Website')]),
            SdkInputGroup(
              clearLabel: 'Clear website',
              input: SdkInput(
                id: 'website',
                label: 'Website',
                controller: website,
              ),
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      final shown = registry.snapshot().where((entry) => !entry.offPage);
      expect(shown.map((entry) => (entry.component, entry.label)), [
        ('input', 'Website'),
      ]);
      final outcome = await registry.act([AgentStep('Website', 'clear')]);
      expect(outcome.message, isNull);
      expect(website.value, '');
    },
  );

  testClient(
    'setValue refuses a disabled option that renders only while its select is open',
    (tester) async {
      final registry = ObservationRegistry();
      for (final multiple in [false, true]) {
        final region = SelectController(const [
          SelectOption('fra', 'Frankfurt', disabled: true),
          SelectOption('tyo', 'Tokyo'),
        ], multiple: multiple);
        tester.remount(
          SdkObservationScope(
            registry: registry,
            child: SdkSelect(
              key: ValueKey(multiple),
              id: 'region',
              label: 'Region',
              placeholder: 'Choose',
              controller: region,
            ),
          ),
        );
        await pumpEventQueue();
        final outcome = await registry.act([
          AgentStep('Region', 'setValue', [
            multiple ? ['fra'] : 'Frankfurt',
          ]),
        ]);
        expect(outcome.status, isNot(AgentStatus.completed));
        expect(region.selectedValues, isEmpty);
      }
    },
  );

  testClient(
    "a list whose items show only while it's open is opened for a label only once allow lets the step",
    (tester) async {
      final registry = ObservationRegistry();
      final region = SelectController(const [
        SelectOption('de', 'Germany'),
        SelectOption('fr', 'France'),
      ]);
      var opened = 0;
      region.addListener(() {
        if (region.isOpen) opened++;
      });
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkSelect(
            id: 'region',
            label: 'Region',
            placeholder: 'Choose',
            controller: region,
          ),
        ),
      );
      await pumpEventQueue();
      final refusal = await registry.act([
        AgentStep('Region', 'setValue', ['Germany']),
      ], allow: (_, _) => false);
      expect(refusal.status, isNot(AgentStatus.completed));
      expect(opened, 0);
      expect(region.selected, isNull);
      final outcome = await registry.act([
        AgentStep('Region', 'setValue', ['Germany']),
      ], allow: (_, _) => true);
      expect(outcome.status, AgentStatus.completed);
      expect(region.selected, 'de');
    },
  );
}
