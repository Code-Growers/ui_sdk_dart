@TestOn('browser')
library;

import 'dart:async';

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// `data-agent-confirm` counts on items the page doesn't show when the step
/// runs, and reading it changes nothing a person sees.
void main() {
  const needs = AgentStatus.confirmationRequired;
  const done = AgentStatus.completed;
  const mark = {'data-agent-confirm': 'Sure?'};
  const options = [SelectOption('keep', 'Keep'), SelectOption('drop', 'Drop')];
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  Future<AgentStatus> act(String ref, String action, [List<Object?>? args]) =>
      registry
          .act([AgentStep(ref, action, args ?? const [])])
          .then((result) => result.status);

  Future<void> show(ClientTester tester, Component child) async {
    tester.pumpComponent(SdkObservationScope(registry: registry, child: child));
    await pumpEventQueue();
  }

  web.HTMLElement el(String id) =>
      web.document.getElementById(id)! as web.HTMLElement;

  Component item(String value, [String? label]) =>
      span(attributes: value == 'drop' ? mark : null, [.text(label ?? value)]);

  /// A field with focus in a page that is scrolled down.
  Component typing(List<Component> children) => div([
    input(id: 'typing'),
    div(attributes: const {'style': 'height:3000px'}, []),
    ...children,
  ]);
  Future<void> undisturbed(Future<void> Function() run) async {
    el('typing').focus();
    web.window.scrollTo(100.toJS, 40);
    final at = web.window.scrollY;
    await run();
    await pumpEventQueue();
    expect(web.document.activeElement?.id, 'typing');
    expect(web.window.scrollY, at);
    web.window.scrollTo(0.toJS, 0);
  }

  testClient('a closed select reads the marks on what a step picks and takes '
      'out, and stays closed', (tester) async {
    final opened = <bool>[];
    final c = SelectController(
      options,
      onOpenChange: (change) => opened.add(change.value),
    );
    await show(
      tester,
      typing([
        SdkSelect(
          id: 'plan',
          label: 'Plan',
          placeholder: '',
          controller: c,
          optionBuilder: (option, _, _) => item(option.value, option.label),
        ),
      ]),
    );
    await undisturbed(() async {
      expect(await act('Plan', 'setValue', ['drop']), needs);
      expect(c.selected, null);
      expect(await act('Plan', 'setValue', ['keep']), done);
      c.setValues(['drop']);
      expect(await act('Plan', 'clear'), needs);
      expect(await act('Plan', 'setValue', ['keep']), needs);
    });
    expect(c.selected, 'drop');
    expect(opened, isEmpty);
    expect(web.document.querySelectorAll('[data-agent-confirm]').length, 0);

    final asked = <String?>[];
    final result = await registry.act(
      [AgentStep('Plan', 'clear')],
      allow: (control, _) {
        asked.add(control.confirm);
        return true;
      },
    );
    expect(result.status, done);
    expect(asked, ['Sure?']);
    expect(c.selected, null);
    expect(await act('Plan', 'clear'), done);
  });

  testClient('a combobox reads the mark on an option its search hides, and '
      'on one it holds', (tester) async {
    final c = ComboboxController(options, multiple: true);
    final text = AutocompleteController(options);
    await show(
      tester,
      typing([
        SdkCombobox(
          id: 'people',
          label: 'People',
          controller: c,
          optionBuilder: (option, _, _) => item(option.value, option.label),
        ),
        SdkAutocomplete(
          id: 'city',
          label: 'City',
          controller: text,
          optionBuilder: (option, _, _) => item(option.value, option.label),
        ),
      ]),
    );
    await undisturbed(() async {
      expect(
        await act('People', 'setValue', [
          ['drop'],
        ]),
        needs,
      );
      expect(
        await act('People', 'setValue', [
          ['keep'],
        ]),
        done,
      );
      c.setValue(['keep', 'drop']);
      expect(await act('People', 'clear'), needs);
      expect(
        await act('People', 'setValue', [
          ['keep'],
        ]),
        needs,
      );
      expect(await act('City', 'setValue', ['Paris']), done);
      expect(await act('City', 'setValue', ['Drop']), needs);
      expect(await act('City', 'clear'), done);
    });
    expect(c.selected, ['keep', 'drop']);
  });

  testClient('a closed menu reads the marks of an entry, the submenu it is in '
      'and the radio item it replaces', (tester) async {
    final chosen = <String>[];
    final opened = <bool>[];
    final c = SdkMenuController(
      const [
        MenuEntry('keep', 'Keep'),
        MenuEntry('drop', 'Drop'),
        MenuRadioGroup(
          'size',
          'Size',
          initialValue: 'big',
          children: [
            MenuEntry('small', 'Small', kind: MenuEntryKind.radio),
            MenuEntry('big', 'Big', kind: MenuEntryKind.radio),
          ],
        ),
      ],
      onAction: chosen.add,
      onOpenChange: (change) => opened.add(change.value),
    );
    await show(
      tester,
      typing([
        SdkMenu(
          id: 'more',
          label: 'More',
          controller: c,
          itemBuilder: (entry, _, checked) => entry.id == 'big'
              ? span(attributes: mark, [.text(entry.label)])
              : item(entry.id, entry.label),
        ),
      ]),
    );
    await undisturbed(() async {
      expect(await act('More', 'press', ['drop']), needs);
      expect(await act('More', 'press', ['Small']), needs);
    });
    expect(c.open, false);
    expect([...opened, ...chosen], isEmpty);
    expect(await act('More', 'press', ['keep']), done);
    expect(chosen, ['keep']);
  });

  testClient('a command palette reads the marks of a command and of a page '
      'on the way', (tester) async {
    final ran = <String>[];
    final c = CommandController(const [
      CommandItem('keep', 'Keep'),
      CommandItem('drop', 'Drop', children: [CommandItem('all', 'All')]),
      CommandItem('safe', 'Safe', children: [CommandItem('one', 'One')]),
    ], onAction: ran.add);
    await show(
      tester,
      SdkCommand(
        id: 'palette',
        label: 'Palette',
        controller: c,
        optionBuilder: (command, _, _) => item(command.value, command.label),
      ),
    );
    expect(await act('Palette', 'run', ['drop']), needs);
    expect(
      await act('Palette', 'setPages', [
        ['safe'],
      ]),
      done,
    );
    // The first page isn't on the page now.
    expect(
      await act('Palette', 'setPages', [
        ['drop'],
      ]),
      needs,
    );
    expect(c.pages, ['safe']);
    expect(await act('Palette', 'run', ['one']), done);
    expect(ran, ['one']);
  });

  testClient('a trigger menu reads the marks of a suggestion that opens in '
      'the same call', (tester) async {
    final c = TriggerMenuController(TokenInputController(), const [
      TriggerDefinition('@', items: options),
    ], plainText: true);
    await show(
      tester,
      SdkTriggerMenu(
        id: 'message',
        label: 'Message',
        controller: c,
        itemBuilder: (option, _) => item(option.value, option.label),
      ),
    );
    c.editText('@', 1, 1);
    expect(c.open, true);
    expect(await act('Message', 'choose', ['drop']), needs);
    expect(await act('Message', 'choose', ['keep']), done);
  });

  testClient('an argument of a headless trigger menu needs the mark its '
      'command had, and runs without one', (tester) async {
    const arguments = [
      TriggerArgument('who', items: [SelectOption('ann', 'Ann')]),
    ];
    final c = TriggerMenuController(TokenInputController(), const [
      TriggerDefinition(
        '/',
        items: [
          TriggerOption('keep', 'Keep', arguments: arguments),
          TriggerOption('drop', 'Drop', arguments: arguments),
        ],
      ),
    ], plainText: true);
    await show(
      tester,
      SdkPrimitive(
        definition: triggerMenuPrimitive,
        options: SdkTriggerMenuOptions(
          id: 'commands',
          controller: c,
          label: 'Commands',
        ),
        observationLabel: 'Commands',
        builder: (instance) => div([
          for (final option in instance.api.controller.items)
            div(
              id: instance.api.optionId(option.value),
              attributes: const {'role': 'option'},
              [item(option.value, option.label)],
            ),
        ]),
      ),
    );
    Future<void> start() async {
      c.editText('', 0, 0);
      c.editText('/', 1, 1);
      await pumpEventQueue();
      expect(c.command, null);
    }

    await start();
    expect(await act('Commands', 'choose', ['keep']), done);
    expect(c.command?.value, 'keep');
    expect(await act('Commands', 'choose', ['ann']), done);

    // A person chose the marked command here.
    await start();
    c.choose('drop');
    await pumpEventQueue();
    expect(c.command?.value, 'drop');
    final asked = await registry.act([
      AgentStep('Commands', 'choose', const ['ann']),
    ]);
    expect(asked.status, needs);
    expect(asked.message, contains('Sure?'));
    expect(asked.message, isNot(contains("can't be read")));

    // The mark leaves with its command.
    await start();
    c.choose('keep');
    await pumpEventQueue();
    expect(await act('Commands', 'choose', ['ann']), done);
  });

  testClient('a mark around a closed date input covers its steps', (
    tester,
  ) async {
    final c = DateInputController();
    await show(
      tester,
      div(attributes: mark, [
        SdkDateInput(id: 'due', label: 'Due', controller: c),
      ]),
    );
    expect(await act('Due', 'setValue', ['2030-01-02']), needs);
    expect(await act('Due', 'clear'), needs);
  });

  testClient('a tree reads the marks of collapsed rows and of rows outside '
      'the window', (tester) async {
    List<TreeItem> rows() => [
      TreeItem(
        'top',
        'Top',
        children: [
          TreeItem('keep', 'Keep'),
          TreeItem('drop', 'Drop', children: const []),
        ],
      ),
      for (var i = 0; i < 200; i++) TreeItem('row$i', 'Row $i'),
      TreeItem('last', 'Last', children: const []),
    ];
    final expanded = <Object?>[];
    final folded = TreeController(
      rows(),
      mode: TreeMode.multiple,
      checkable: true,
      onExpand: (change) => expanded.add(change.value),
    );
    final windowed = TreeController(rows(), mode: TreeMode.multiple);
    Component row(TreeItem node) => span(
      attributes: const {'drop', 'last'}.contains(node.value) ? mark : null,
      [.text(node.label)],
    );
    await show(
      tester,
      div([
        SdkTree(
          id: 'folded',
          label: 'Folded',
          controller: folded,
          rowBuilder: row,
        ),
        SdkTree(
          id: 'windowed',
          label: 'Windowed',
          controller: windowed,
          viewportExtent: 200,
          rowBuilder: row,
        ),
      ]),
    );
    for (final (action, argument) in [
      ('setSelected', ['drop']),
      ('setChecked', ['drop']),
      ('setChecked', ['top']),
      ('setExpanded', ['drop']),
      ('expand', 'drop'),
    ]) {
      expect(await act('Folded', action, [argument]), needs, reason: action);
    }
    expect(await act('Folded', 'expandAll'), needs);
    expect(expanded, isEmpty);
    folded.setSelected(['drop']);
    expect(await act('Folded', 'setSelected', [<String>[]]), needs);
    expect(
      await act('Folded', 'setChecked', [
        ['keep'],
      ]),
      done,
    );

    expect(web.document.getElementById('windowed-last'), isNull);
    expect(
      await act('Windowed', 'setSelected', [
        ['last'],
      ]),
      needs,
    );
    expect(
      await act('Windowed', 'setSelected', [
        ['row150'],
      ]),
      done,
    );
    expect(await act('Windowed', 'expand', ['last']), needs);
  });

  /// The parts of a list the app renders itself, only while it is open.
  Component parts<O, S, A, P>(
    PrimitiveDefinition<O, S, A, P> definition,
    O options,
    String label,
    bool Function(A api) open,
    String Function(A api, String value) id,
  ) => SdkPrimitive(
    definition: definition,
    options: options,
    observationLabel: label,
    builder: (instance) => div([
      if (open(instance.api))
        for (final value in const ['keep', 'drop'])
          div(
            id: id(instance.api, value),
            attributes: const {'role': 'option'},
            [item(value)],
          ),
    ]),
  );

  testClient('a headless list opens to read its marks and closes in place', (
    tester,
  ) async {
    final select = SelectController(options);
    final combobox = ComboboxController(options);
    final ran = <String>[];
    final menu = SdkMenuController(const [
      MenuEntry('keep', 'Keep'),
      MenuEntry('drop', 'Drop'),
      MenuEntry('unseen', 'Unseen'),
    ], onAction: ran.add);
    await show(
      tester,
      typing([
        parts(
          selectPrimitive,
          SdkSelectOptions(id: 'plan', label: 'Plan', controller: select),
          'Plan',
          (api) => api.controller.isOpen,
          (api, value) => api.optionId(value),
        ),
        parts(
          comboboxPrimitive,
          SdkComboboxOptions(id: 'who', label: 'Who', controller: combobox),
          'Who',
          (api) => api.controller.isOpen,
          (api, value) => api.optionId(value),
        ),
        parts(
          menuPrimitive,
          SdkMenuOptions(id: 'more', label: 'More', controller: menu),
          'More',
          (api) => api.controller.open,
          (api, value) => api.itemId(value),
        ),
      ]),
    );
    await undisturbed(() async {
      for (final (ref, value) in [
        ('Plan', () => select.selectedValues),
        ('Who', () => combobox.selected),
      ]) {
        expect(
          await act(ref, 'setValue', [
            ['drop'],
          ]),
          needs,
          reason: ref,
        );
        expect(value(), isEmpty);
        expect(
          await act(ref, 'setValue', [
            ['keep'],
          ]),
          done,
          reason: ref,
        );
      }
      select.setValues(['drop']);
      combobox.setValue(['drop']);
      expect(await act('Plan', 'clear'), needs);
      expect(await act('Who', 'clear'), needs);
      expect(await act('More', 'select', ['drop']), needs);
      // One the page never shows has no mark to read, so a person decides.
      expect(await act('More', 'select', ['unseen']), needs);
      expect(
        (select.isOpen, combobox.isOpen, menu.open),
        (false, false, false),
      );
    });
    expect(ran, isEmpty);
    expect(await act('More', 'select', ['keep']), done);
    await pumpEventQueue();
    expect(ran, ['keep']);
  });

  testClient('a typed primitive around a finished select reads its marks', (
    tester,
  ) async {
    final c = SelectController(options);
    final opened = <bool>[];
    await show(
      tester,
      SdkPrimitive(
        definition: selectPrimitive,
        options: SdkSelectOptions(id: 'plan', label: 'Plan', controller: c),
        observationLabel: 'Plan',
        builder: (_) =>
            SdkSelectPart(optionBuilder: (option, _, _) => item(option.value)),
      ),
    );
    c.addListener(() => opened.add(c.isOpen));
    expect(
      await act('Plan', 'setValue', [
        ['drop'],
      ]),
      needs,
    );
    expect(opened, isEmpty);
    expect(
      await act('Plan', 'setValue', [
        ['keep'],
      ]),
      done,
    );
  });

  testClient('a headless tree reads the marks of its collapsed rows', (
    tester,
  ) async {
    final c = TreeController([
      TreeItem(
        'top',
        'Top',
        children: [
          TreeItem('keep', 'Keep'),
          TreeItem('drop', 'Drop', children: const []),
        ],
      ),
    ], mode: TreeMode.multiple);
    await show(
      tester,
      typing([
        SdkPrimitive(
          definition: treePrimitive,
          options: SdkTreeOptions(id: 'files', controller: c, label: 'Files'),
          observationLabel: 'Files',
          builder: (instance) {
            Component row(TreeItem node) => li(
              id: instance.api.itemId(node.value),
              attributes: const {'role': 'treeitem'},
              [
                item(node.value),
                if (c.isExpanded(node.value))
                  ul([for (final child in node.children!) row(child)]),
              ],
            );
            return ul([for (final node in c.roots) row(node)]);
          },
        ),
      ]),
    );
    await undisturbed(() async {
      expect(
        await act('Files', 'setValue', [
          ['drop'],
        ]),
        needs,
      );
      expect(await act('Files', 'expandAll'), needs);
      expect(await act('Files', 'expand', ['drop']), needs);
      expect(c.expanded, isEmpty);
      expect(
        await act('Files', 'setValue', [
          ['keep'],
        ]),
        done,
      );
    });
    expect(c.expanded, isEmpty);
    expect(c.selected, ['keep']);
  });

  testClient('a mark on one toggle of a group counts when it is pressed and '
      'released', (tester) async {
    final c = ToggleGroupController(const [
      ToggleItem('keep', 'Keep'),
      ToggleItem('drop', 'Drop'),
      ToggleItem('data', 'Data', confirm: 'Shares data'),
    ], multiple: true);
    await show(
      tester,
      SdkToggleGroup(
        id: 'mode',
        label: 'Mode',
        controller: c,
        builder: (toggle, _) => item(toggle.value, toggle.label),
      ),
    );
    expect(await act('Mode', 'toggle', ['drop']), needs);
    expect(await act('Mode', 'toggle', ['data']), needs);
    expect(await act('Mode', 'toggle', ['keep']), done);
    c.setValue(['keep', 'drop']);
    expect(
      await act('Mode', 'setValue', [
        ['keep'],
      ]),
      needs,
    );
    expect(await act('Mode', 'toggle', ['drop']), needs);
    // A step that leaves it pressed changes nothing it marks.
    expect(
      await act('Mode', 'setValue', [
        ['drop'],
      ]),
      done,
    );
  });

  testClient('a headless autocomplete and toggle group read the marks on '
      'their items', (tester) async {
    late ToggleGroupApi group;
    Component toggle(String value, [Map<String, String>? marks]) =>
        SdkPrimitive(
          definition: togglePrimitive,
          options: ToggleOptions(group: group, value: value, label: value),
          builder: (_) => SdkDomPart(
            slot: 'root',
            tag: 'button',
            attributes: {'type': 'button', ...?marks},
            children: [.text(value)],
          ),
        );
    await show(
      tester,
      div([
        parts(
          autocompletePrimitive,
          SdkAutocompleteOptions(
            id: 'city',
            label: 'City',
            controller: AutocompleteController(options),
          ),
          'City',
          (api) => api.controller.isOpen,
          (api, value) => api.optionId(value),
        ),
        SdkPrimitive(
          definition: toggleGroupPrimitive,
          options: const ToggleGroupOptions.declarative(multiple: true),
          observationLabel: 'Mode',
          builder: (instance) {
            group = instance.api;
            return SdkDomPart(
              slot: 'group',
              tag: 'div',
              children: [
                toggle('keep'),
                toggle('drop', mark),
                div(attributes: mark, [toggle('inside')]),
              ],
            );
          },
        ),
      ]),
    );
    expect(await act('City', 'setValue', ['drop']), needs);
    expect(await act('City', 'setValue', ['keep']), done);
    expect(await act('Mode', 'toggle', ['drop']), needs);
    expect(await act('Mode', 'toggle', ['inside']), needs);
    expect(await act('Mode', 'toggle', ['keep']), done);
  });

  testClient('a toggle group asks for a toggle the page hides', (tester) async {
    late ToggleGroupApi group;
    final c = ToggleGroupController(const [
      ToggleItem('keep', 'Keep'),
      ToggleItem('drop', 'Drop'),
    ]);
    Component toggle(String value, {String? confirm}) => SdkPrimitive(
      definition: togglePrimitive,
      options: ToggleOptions(group: group, value: value, label: value),
      confirm: confirm,
      builder: (_) => const SdkDomPart(
        slot: 'root',
        tag: 'button',
        attributes: {'type': 'button'},
      ),
    );
    await show(
      tester,
      SdkPrimitive(
        definition: toggleGroupPrimitive,
        options: ToggleGroupOptions(controller: c),
        observationLabel: 'Mode',
        builder: (instance) {
          group = instance.api;
          return SdkDomPart(
            slot: 'group',
            tag: 'div',
            children: [
              toggle('keep'),
              div(
                attributes: const {'hidden': ''},
                [toggle('drop', confirm: 'Changes a hidden setting')],
              ),
            ],
          );
        },
      ),
    );
    c.setValue(['drop']);
    await pumpEventQueue();
    // Pressing the other one releases it.
    expect(
      await act('Mode', 'setValue', [
        ['keep'],
      ]),
      needs,
    );
    expect(await act('Mode', 'toggle', ['keep']), needs);
    expect(c.value, ['drop']);
    c.setValue([]);
    await pumpEventQueue();
    expect(await act('Mode', 'toggle', ['keep']), done);
  });

  testClient('closing a navigation menu asks for the mark of its open panel', (
    tester,
  ) async {
    final c = NavigationMenuController(const [
      NavigationItem('keep', 'Keep', links: [NavigationLink('a', 'A', '/a')]),
      NavigationItem('drop', 'Drop', links: [NavigationLink('b', 'B', '/b')]),
    ]);
    await show(
      tester,
      SdkNavigationMenu(id: 'nav', label: 'Nav', controller: c),
    );
    c.setValue('drop');
    await pumpEventQueue();
    final triggers = web.document.querySelectorAll('[data-navigation-trigger]');
    (triggers.item(1) as web.Element).setAttribute(
      'data-agent-confirm',
      'Sure?',
    );
    expect(await act('Nav', 'close'), needs);
    expect(await act('Nav', 'setValue', [null]), needs);
    c.setValue('keep');
    await pumpEventQueue();
    expect(await act('Nav', 'close'), done);
    expect(c.value, null);
  });

  testClient('a text field that a modal covers while a person decides '
      'keeps its text', (tester) async {
    final marked = InputController(), plain = InputController();
    final dialog = DialogController<void, void>();
    await show(
      tester,
      div([
        div(attributes: mark, [
          SdkInput(id: 'marked', label: 'Marked', controller: marked),
        ]),
        SdkInput(id: 'plain', label: 'Plain', controller: plain),
        SdkDomObservation(
          id: 'native',
          child: input(
            id: 'code',
            attributes: const {
              ...mark,
              'aria-label': 'Code',
              'data-agent-native': '',
            },
          ),
        ),
        div(attributes: mark, [
          SdkPrimitive(
            definition: inputPrimitive,
            options: const SdkInputOptions.declarative(),
            observationLabel: 'Note',
            builder: (_) => const SdkDomPart(slot: 'root', tag: 'input'),
          ),
        ]),
        for (final confirm in ['Sure?', null])
          SdkPrimitive(
            definition: inputPrimitive,
            options: const SdkInputOptions.declarative(),
            observationLabel: confirm == null ? 'Free' : 'Own',
            confirm: confirm,
            builder: (_) => const SdkDomPart(slot: 'root', tag: 'input'),
          ),
        Component.element(tag: 'dialog', id: 'bare', children: const []),
        SdkDialog<void, void>(
          id: 'other',
          title: 'Other',
          controller: dialog,
          content: (_) => .text('Something else'),
        ),
      ]),
    );
    Future<AgentStatus> covered(String ref) async {
      final result = await registry.act(
        [
          AgentStep(ref, 'setValue', const ['new']),
        ],
        allow: (_, _) async {
          unawaited(dialog.open());
          await pumpEventQueue();
          return true;
        },
      );
      dialog.close();
      await pumpEventQueue();
      return result.status;
    }

    expect(await covered('Marked'), AgentStatus.covered);
    expect(marked.value, '');
    expect(await covered('Plain'), AgentStatus.covered);
    expect(await covered('Code'), AgentStatus.covered);
    expect(await covered('Note'), AgentStatus.covered);
    expect(await covered('Own'), AgentStatus.covered);
    expect(await covered('Free'), AgentStatus.covered);

    // Also behind a modal that the browser alone opens.
    final bare = el('bare') as web.HTMLDialogElement;
    final behind = await registry.act(
      [
        AgentStep('Own', 'setValue', const ['new']),
      ],
      allow: (_, _) {
        bare.showModal();
        return true;
      },
    );
    bare.close();
    expect(behind.status, AgentStatus.covered);
  });
}
