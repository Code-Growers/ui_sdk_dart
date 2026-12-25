@TestOn('browser')
library;

import 'dart:async';

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show Component, StatefulBuilder;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

/// `data-agent-confirm` counts around a component, on one of its items and
/// around the place its portal was declared.
void main() {
  const needs = AgentStatus.confirmationRequired;
  const mark = {'data-agent-confirm': 'Sure?'};
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  Future<AgentStatus> act(String ref, String action, [List<Object?>? args]) =>
      registry
          .act([AgentStep(ref, action, args ?? const [])])
          .then((result) => result.status);

  Future<void> show(ClientTester tester, Component child) async {
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkDomObservation(id: 'page', child: child),
      ),
    );
    await pumpEventQueue();
  }

  web.HTMLElement el(String id) =>
      web.document.getElementById(id)! as web.HTMLElement;

  testClient('a mark around a component counts for every step on it, as it '
      'comes and goes', (tester) async {
    final select = SelectController(const [SelectOption('a', 'Alpha')]);
    final toggles = ToggleGroupController(const [ToggleItem('a', 'Alpha')]);
    final check = CheckboxController();
    var pressed = 0;
    await show(
      tester,
      div(id: 'region', attributes: mark, [
        SdkSelect(
          id: 'select',
          label: 'Plan',
          placeholder: '',
          controller: select,
        ),
        SdkToggleGroup(id: 'mode', label: 'Mode', controller: toggles),
        SdkCheckbox(controller: check, child: .text('Agree')),
        SdkButton(action: () => pressed++, builder: (_) => .text('Send')),
        button(
          attributes: const {'data-agent-native': ''},
          onClick: () => pressed++,
          [.text('Native')],
        ),
      ]),
    );
    final steps = [
      ('Plan', 'setValue', ['a']),
      (
        'Mode',
        'setValue',
        [
          ['a'],
        ],
      ),
      ('Agree', 'setChecked', [true]),
      ('Send', 'press', null),
      ('Native', 'press', null),
    ];
    for (final (ref, action, args) in steps) {
      expect(await act(ref, action, args), needs, reason: ref);
    }
    expect(
      (select.selected, check.value, pressed),
      (null, CheckState.unchecked, 0),
    );
    el('region').removeAttribute('data-agent-confirm');
    for (final (ref, action, args) in steps) {
      expect(await act(ref, action, args), AgentStatus.completed, reason: ref);
    }
    expect(pressed, 2);
  });

  testClient('a mark on one item counts for the steps that pick it', (
    tester,
  ) async {
    Component item(String value) => value == 'drop'
        ? span(attributes: mark, [.text(value)])
        : span([.text(value)]);
    const values = ['keep', 'drop'];
    final options = [for (final value in values) SelectOption(value, value)];
    final list = ListboxController(options);
    final radio = RadioController(values);
    final tabs = TabsController(values);
    final accordion = AccordionController(values);
    final tree = TreeController([
      for (final value in values) TreeItem(value, value),
    ]);
    var wiped = 0;
    await show(
      tester,
      div([
        SdkListbox(
          id: 'list',
          label: 'List',
          controller: list,
          itemBuilder: (option, _, _) => item(option.value),
        ),
        SdkRadioGroup(
          id: 'radio',
          label: 'Radio',
          controller: radio,
          itemBuilder: (value, _) => .text(value),
          layoutBuilder: (radio) => [
            radio('keep'),
            div(attributes: mark, [radio('drop')]),
          ],
        ),
        SdkTabs(
          id: 'tabs',
          label: 'Tabs',
          controller: tabs,
          tabLabel: (value) => value,
          tabBuilder: (value, _) => item(value),
          panel: (value) => .text('Panel $value'),
        ),
        SdkAccordion(
          id: 'accordion',
          observationLabel: 'Accordion',
          controller: accordion,
          triggerAttributes: (value) => value == 'drop' ? mark : const {},
          triggerBuilder: (value, _) => .text(value),
          panelBuilder: (_) => .text('Panel'),
        ),
        SdkTree(
          id: 'tree',
          label: 'Tree',
          controller: tree,
          rowBuilder: (row) => item(row.value),
        ),
        SdkToolbar(
          id: 'tools',
          label: 'Tools',
          controller: ToolbarController([
            const ToolbarItem.button('keep', 'keep'),
            ToolbarItem.button('drop', 'drop', onActivate: () => wiped++),
            ToolbarItem.button('gone', 'gone', onActivate: () => wiped++),
          ]),
          child: div([
            const SdkToolbarMember(item: ToolbarItem.button('keep', 'keep')),
            const SdkToolbarMember(
              item: ToolbarItem.button('drop', 'drop'),
              attributes: mark,
            ),
            const SdkToolbarMember(
              item: ToolbarItem.button('gone', 'gone'),
              attributes: {'data-agent-hidden': ''},
            ),
          ]),
        ),
      ]),
    );
    for (final value in values.reversed) {
      final expected = value == 'drop' ? needs : AgentStatus.completed;
      for (final (ref, action, args) in [
        (
          'List',
          'setValue',
          [
            [value],
          ],
        ),
        ('Radio', 'setValue', [value]),
        ('Tabs', 'setValue', [value]),
        ('Accordion', 'open', [value]),
        (
          'Tree',
          'setValue',
          [
            [value],
          ],
        ),
        ('Tools', 'press', [value]),
      ]) {
        expect(await act(ref, action, args), expected, reason: '$ref $value');
      }
    }
    expect(
      [radio.value, ...list.value, ...tree.selected],
      ['keep', 'keep', 'keep'],
    );
    expect(await act('Tools', 'press', ['gone']), isNot(AgentStatus.completed));
    expect(wiped, 0);
  });

  testClient('headless items carry their marks', (tester) async {
    const values = ['keep', 'drop'];
    Component group<O, S, A, P>(
      PrimitiveDefinition<O, S, A, P> definition,
      O options,
      String label,
      String slot,
      String role,
    ) => SdkPrimitive(
      definition: definition,
      options: options,
      observationLabel: label,
      builder: (_) => div([
        for (final value in values)
          SdkPrimitivePart(
            slot: slot,
            properties: {'value': value, 'label': value},
            builder: (_) => SdkDomPart(
              slot: slot,
              tag: 'div',
              id: '$label-$value',
              attributes: {'role': role, if (value == 'drop') ...mark},
              children: [.text(value)],
            ),
          ),
      ]),
    );
    await show(
      tester,
      div([
        group(
          listboxPrimitive,
          SdkListboxOptions(
            controller: ListboxController(const [
              SelectOption('keep', 'keep'),
              SelectOption('drop', 'drop'),
            ]),
          ),
          'List',
          'item',
          'option',
        ),
        group(
          tabsPrimitive,
          SdkTabsOptions(id: 'tabs', controller: TabsController(values)),
          'Tabs',
          'tab',
          'tab',
        ),
        group(
          radioGroupPrimitive,
          SdkRadioGroupOptions(controller: RadioController(values)),
          'Radio',
          'root',
          'radio',
        ),
        group(
          accordionPrimitive,
          AccordionOptions(controller: AccordionController(values)),
          'Accordion',
          'trigger',
          'button',
        ),
      ]),
    );
    for (final (value, expected) in [
      ('drop', needs),
      ('keep', AgentStatus.completed),
    ]) {
      expect(
        await act('List', 'setValue', [
          [value],
        ]),
        expected,
      );
      expect(await act('Tabs', 'setValue', [value]), expected);
      expect(await act('Radio', 'setValue', [value]), expected);
      expect(await act('Accordion', 'open', [value]), expected);
    }
  });

  testClient('native options and radios carry their own marks', (tester) async {
    await show(
      tester,
      form([
        select(
          id: 'plan',
          attributes: const {'data-agent-native': '', 'aria-label': 'Plan'},
          [
            option(value: 'free', [.text('Free')]),
            option(value: 'paid', attributes: mark, [.text('Paid')]),
            option(
              value: 'staff',
              attributes: const {'data-agent-hidden': ''},
              [.text('Staff')],
            ),
          ],
        ),
        for (final value in ['on', 'off'])
          label(attributes: value == 'on' ? mark : const {}, [
            input(
              id: value,
              type: InputType.radio,
              name: 'alarm',
              value: value,
              attributes: const {'data-agent-native': ''},
            ),
            .text('Alarm $value'),
          ]),
      ]),
    );
    final plan = el('plan') as web.HTMLSelectElement;
    (el('on') as web.HTMLInputElement).checked = true;
    expect(
      registry.query(within: 'Plan').single.items.map((item) => item.value),
      ['free', 'paid'],
    );
    expect(await act('Plan', 'setValue', ['paid']), needs);
    expect(
      await act('Plan', 'setValue', ['staff']),
      isNot(AgentStatus.completed),
    );
    expect(plan.value, 'free');
    // Checking this one takes the marked one out.
    expect(await act('Alarm off', 'setChecked', [true]), needs);
    expect((el('on') as web.HTMLInputElement).checked, isTrue);
    plan.value = 'staff';
    expect(registry.query(within: 'Plan').single.state['value'], '[redacted]');
  });

  testClient('a mark in the attributes a component takes covers it', (
    tester,
  ) async {
    final ran = <String>[];
    Component all(Map<String, String> marked) => div([
      SdkInput(
        id: 'name',
        controller: InputController(),
        label: 'Name',
        attributes: marked,
      ),
      SdkTokenInput(
        id: 'tokens',
        label: 'Tokens',
        controller: TokenInputController(),
        attributes: marked,
      ),
      SdkMenu(
        id: 'menu',
        label: 'Menu',
        controller: SdkMenuController([
          MenuEntry('run', 'Run', onSelect: (_) => ran.add('run')),
        ]),
        triggerAttributes: marked,
      ),
      SdkOtpInput(
        id: 'code',
        label: 'Code',
        controller: OtpController(),
        inputAttributes: marked,
      ),
      SdkCollapsible(
        id: 'more',
        triggerAttributes: marked,
        trigger: .text('More'),
        content: .text('Text'),
      ),
      SdkDialog<void, void>(
        id: 'dialog',
        title: 'Dialog',
        trigger: 'Open',
        controller: DialogController(),
        dialogAttributes: marked,
        content: (_) => .text('Text'),
      ),
    ]);
    const steps = [
      ('Name', 'setValue', ['x']),
      ('Tokens', 'insert', ['x']),
      ('Menu', 'press', ['run']),
      ('collapsible', 'setOpen', [true]),
      ('Dialog', 'setOpen', [true]),
    ];
    var marked = mark;
    late void Function(void Function()) update;
    await show(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return all(marked);
        },
      ),
    );
    final entries = registry.snapshot().where((e) => e.component != 'closed');
    expect(entries.map((entry) => entry.component), [
      'input',
      'token-input',
      'menu',
      'otp-input',
      'collapsible',
      'dialog',
    ]);
    expect(entries.map((entry) => entry.confirm).toSet(), {'Sure?'});
    for (final (ref, action, args) in steps) {
      expect(await act(ref, action, args), needs, reason: ref);
    }
    expect(ran, isEmpty);
    update(() => marked = const {});
    await pumpEventQueue();
    for (final (ref, action, args) in steps) {
      expect(await act(ref, action, args), AgentStatus.completed, reason: ref);
    }
    expect(ran, ['run']);
  });

  testClient('a mark around a text field covers it', (tester) async {
    final controllers = [InputController(), PasswordController()];
    await show(
      tester,
      div(id: 'region', attributes: mark, [
        SdkInput(
          id: 'notes',
          controller: controllers.first,
          label: 'Notes',
          multiline: true,
        ),
        SdkInput(id: 'secret', controller: controllers.last, label: 'Password'),
      ]),
    );
    expect(await act('Notes', 'setValue', ['x']), needs);
    expect(registry.snapshot().map((entry) => entry.confirm), [
      'Sure?',
      'Sure?',
    ]);
    el('region').removeAttribute('data-agent-confirm');
    expect(await act('Notes', 'setValue', ['x']), AgentStatus.completed);
  });

  testClient('a toast button asks with `confirm`', (tester) async {
    var pressed = 0;
    final toaster = Toaster();
    await show(
      tester,
      SdkToastRegion(id: 'toasts', label: 'Notices', toaster: toaster),
    );
    for (final confirm in ['Discards it', null]) {
      toaster.show(
        'Saved',
        persistent: true,
        action: ToastAction(
          confirm == null ? 'Keep' : 'Discard',
          run: () => pressed++,
          confirm: confirm,
        ),
      );
    }
    await pumpEventQueue();
    expect(await act('Notices', 'press', ['Discard']), needs);
    expect(pressed, 0);
    expect(await act('Notices', 'press', ['Keep']), AgentStatus.completed);
    expect(pressed, 1);
  });

  testClient('a portal keeps the mark around the place it is declared in', (
    tester,
  ) async {
    final check = CheckboxController();
    var pressed = 0;
    await show(
      tester,
      div([
        div(id: 'elsewhere', []),
        div(id: 'declared', attributes: mark, [
          SdkPortal(
            container: '#elsewhere',
            child: div([
              SdkCheckbox(controller: check, child: .text('Agree')),
              button(
                attributes: const {'data-agent-native': ''},
                onClick: () => pressed++,
                [.text('Native')],
              ),
            ]),
          ),
        ]),
      ]),
    );
    await pumpEventQueue();
    expect(el('elsewhere').textContent, contains('Agree'));
    expect(await act('Agree', 'setChecked', [true]), needs);
    expect(await act('Native', 'press'), needs);
    expect((check.value, pressed), (CheckState.unchecked, 0));
    el('declared').removeAttribute('data-agent-confirm');
    expect(await act('Native', 'press'), AgentStatus.completed);
  });

  testClient('a button that waits for an undo ends, and the next call runs', (
    tester,
  ) async {
    final select = SelectController(const [SelectOption('a', 'Alpha')]);
    final history = SdkHistory(registry, allow: (_, _) async => true);
    addTearDown(history.dispose);
    await show(
      tester,
      div([
        SdkSelect(
          id: 'select',
          label: 'Plan',
          placeholder: '',
          controller: select,
        ),
        SdkButton(
          action: () async {
            await history.undoSourceAsync(ChangeSource.agent);
          },
          builder: (_) => .text('Undo'),
        ),
      ]),
    );
    expect(await act('Plan', 'setValue', ['a']), AgentStatus.completed);
    final undone = await registry
        .act([AgentStep('Undo', 'press')], allow: (_, _) async => true)
        .timeout(const Duration(seconds: 5));
    expect(undone.status, AgentStatus.completed);
    expect(select.selected, isNull);
    expect(await act('Plan', 'setValue', ['a']), AgentStatus.completed);
  });

  testClient('a step waits for the undo that the button before it started', (
    tester,
  ) async {
    final name = InputController(initial: 'before');
    final answer = Completer<bool>();
    final history = SdkHistory(registry, allow: (_, _) => answer.future);
    addTearDown(history.dispose);
    var confirmed = 0;
    await show(
      tester,
      div([
        SdkInput(id: 'name', label: 'Name', controller: name),
        SdkButton(
          action: () {
            history.undoSourceAsync(ChangeSource.agent);
          },
          builder: (_) => .text('Undo'),
        ),
        SdkButton(action: () => confirmed++, builder: (_) => .text('Confirm')),
      ]),
    );
    expect(await act('Name', 'setValue', ['after']), AgentStatus.completed);
    final both = registry.act([
      AgentStep('Undo', 'press'),
      AgentStep('Confirm', 'press'),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect((name.value, confirmed), ('after', 0));
    answer.complete(true);
    final result = await both.timeout(const Duration(seconds: 5));
    expect(result.status, AgentStatus.completed);
    expect((name.value, confirmed), ('before', 1));
  });

  testClient('a tree row by its label and a checkbox the page hides ask for '
      'what they change', (tester) async {
    final tree = TreeController([
      TreeItem('a', 'One'),
      TreeItem('b', 'Same'),
      TreeItem('c', 'Same'),
    ], mode: TreeMode.multiple);
    late CheckboxGroupApi group;
    Component box(String value, {String? confirm}) => SdkPrimitive(
      definition: checkboxPrimitive,
      options: SdkCheckboxOptions.declarative(group: group, value: value),
      observationLabel: value,
      confirm: confirm,
      builder: (_) => const SdkDomPart(
        slot: 'root',
        tag: 'button',
        attributes: {'type': 'button'},
      ),
    );
    await show(
      tester,
      div([
        SdkTree(id: 'files', label: 'Files', controller: tree),
        SdkPrimitive(
          definition: checkboxGroupPrimitive,
          options: const SdkCheckboxGroupOptions.declarative(),
          observationLabel: 'Access',
          builder: (instance) {
            group = instance.api;
            return SdkDomPart(
              slot: 'group',
              tag: 'div',
              children: [
                box('read'),
                div(
                  attributes: const {'hidden': ''},
                  [box('root', confirm: 'Changes a hidden setting')],
                ),
              ],
            );
          },
        ),
      ]),
    );
    final asked = <(String?, Object?)>[];
    Future<AgentStatus> approve(
      String ref,
      String action,
      Object? value,
    ) async => (await registry.act(
      [
        AgentStep(ref, action, [value]),
      ],
      allow: (control, step) {
        asked.add((control.confirm, step.arguments.single));
        return true;
      },
    )).status;
    expect(
      await approve('Files', 'setSelected', ['Same']),
      AgentStatus.refused,
    );
    expect(
      await approve('Files', 'setSelected', ['One']),
      AgentStatus.completed,
    );
    expect(tree.selected, ['a']);

    expect(
      await act('Access', 'setValue', [
        ['read'],
      ]),
      AgentStatus.completed,
    );
    expect(
      await act('Access', 'setValue', [
        ['root'],
      ]),
      needs,
    );
    expect(await act('Access', 'setAll', [true]), needs);
    expect(group.value, ['read']);
    expect(await approve('Access', 'setAll', true), AgentStatus.completed);
    expect(group.value, ['read', 'root']);
    expect(asked.map((ask) => ask.$1), [null, 'Changes a hidden setting']);
    expect(asked.first.$2, ['a']);
  });
}
