import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A step a person marked for approval runs only with it, and what runs then
/// is what they approved.
void main() {
  late ObservationRegistry registry;
  setUp(
    () => registry = ObservationRegistry(
      placePatience: const Duration(milliseconds: 40),
    ),
  );

  PrimitiveInstance<O, S, A, P> mount<O, S, A, P>(
    PrimitiveDefinition<O, S, A, P> definition,
    O options,
    String label, {
    String? confirm,
  }) {
    final instance = definition.create(
      options,
      observer: registry,
      label: label,
      confirm: confirm,
    );
    addTearDown(() {
      if (instance.context.mounted) instance.dispose();
    });
    return instance;
  }

  ValueObservationBinding<T> binding<T>() {
    final binding = ValueObservationBinding<T>();
    addTearDown(binding.dispose);
    return binding;
  }

  Future<AgentStatus> act(String ref, String action, [List<Object?>? args]) =>
      registry
          .act([AgentStep(ref, action, args ?? const [])])
          .then((result) => result.status);

  /// Runs a step with a person who approves it, and returns what they saw.
  Future<(AgentStatus, List<(String?, List<Object?>)>)> approved(
    AgentStep step,
  ) async {
    final seen = <(String?, List<Object?>)>[];
    final result = await registry.act(
      [step],
      allow: (control, step) {
        seen.add((control.confirm, step.arguments));
        return true;
      },
    );
    return (result.status, seen);
  }

  const needs = AgentStatus.confirmationRequired;

  group('marks on groups and items', () {
    test('a checkbox and its group ask for each other\'s marks', () async {
      final group = mount(
        checkboxGroupPrimitive,
        const SdkCheckboxGroupOptions.declarative(allValues: ['a', 'b']),
        'Access',
      );
      final a = mount(
        checkboxPrimitive,
        SdkCheckboxOptions.declarative(group: group.api, value: 'a'),
        'Read',
      );
      mount(
        checkboxPrimitive,
        SdkCheckboxOptions.declarative(group: group.api, value: 'b'),
        'Admin',
        confirm: 'Grants admin',
      );
      mount(
        checkboxPrimitive,
        SdkCheckboxOptions.declarative(group: group.api, parent: true),
        'All',
      );
      expect(await act('Admin', 'setChecked', [true]), needs);
      expect(await act('All', 'setChecked', [true]), needs);
      expect(
        await act('Access', 'setValue', [
          ['a', 'b'],
        ]),
        needs,
      );
      expect(group.api.value, isEmpty);
      // The one nobody marked needs nobody.
      expect(await act('Read', 'setChecked', [true]), AgentStatus.completed);
      expect(a.api.checked, CheckState.checked);
    });

    test('a member of a marked group asks for the group\'s mark', () async {
      final checks = mount(
        checkboxGroupPrimitive,
        const SdkCheckboxGroupOptions.declarative(),
        'Access',
        confirm: 'Changes access',
      );
      mount(
        checkboxPrimitive,
        SdkCheckboxOptions.declarative(group: checks.api, value: 'a'),
        'Read',
      );
      final toggles = mount(
        toggleGroupPrimitive,
        const ToggleGroupOptions.declarative(),
        'Mode',
        confirm: 'Changes the mode',
      );
      mount(
        togglePrimitive,
        ToggleOptions(group: toggles.api, value: 'on'),
        'On',
      );
      expect(await act('Read', 'setChecked', [true]), needs);
      expect(await act('On', 'setPressed', [true]), needs);
      expect([...checks.api.value, ...toggles.api.value], isEmpty);
      final (status, seen) = await approved(
        AgentStep('Read', 'setChecked', [true]),
      );
      expect(status, AgentStatus.completed);
      expect(seen.single.$1, 'Changes access');
    });

    test('a single choice asks for the mark of the one it releases', () async {
      final group = mount(
        toggleGroupPrimitive,
        const ToggleGroupOptions.declarative(defaultValue: ['locked']),
        'Mode',
      );
      mount(
        togglePrimitive,
        ToggleOptions(group: group.api, value: 'locked'),
        'Locked',
        confirm: 'Unlocks it',
      );
      mount(
        togglePrimitive,
        ToggleOptions(group: group.api, value: 'open'),
        'Open',
      );
      expect(await act('Open', 'setPressed', [true]), needs);
      expect(group.api.value, ['locked']);
    });

    test(
      'a listbox, a select and a tree read `confirm` in their data',
      () async {
        final select = SelectController(const [
          SelectOption('viewer', 'Viewer'),
          SelectOption('owner', 'Owner', confirm: 'Transfers it'),
        ]);
        final list = mount(
          listboxPrimitive,
          SdkListboxOptions(
            controller: ListboxController(const [
              SelectOption('viewer', 'Viewer'),
              SelectOption('owner', 'Owner', confirm: 'Transfers it'),
            ], multiple: true),
          ),
          'Roles',
        );
        binding<List<String>>().bind(
          registry,
          select,
          component: 'select',
          label: 'Role',
          key: 'value',
          action: 'setValue',
          read: () => select.selectedValues,
          write: select.setValues,
          locked: () => false,
          items: () => select.formOptions.map((option) => option.agentItem),
        );
        final tree = mount(
          treePrimitive,
          SdkTreeOptions(
            id: 'files',
            controller: TreeController([
              TreeItem(
                'all',
                'All',
                children: [
                  TreeItem('notes', 'Notes'),
                  TreeItem('keys', 'Keys', confirm: 'Shares the keys'),
                ],
              ),
            ], checkable: true),
          ),
          'Files',
        );
        expect(await act('Role', 'setValue', ['owner']), needs);
        expect(await act('Role', 'setValue', ['Owner']), needs);
        expect(await act('Roles', 'selectAll'), needs);
        // The row checks its children too.
        expect(
          await act('Files', 'setChecked', [
            ['all'],
          ]),
          needs,
        );
        expect(select.selectedValues, isEmpty);
        expect(list.api.controller.value, isEmpty);
        expect(tree.api.controller.checked, isEmpty);
        expect(
          await act('Role', 'setValue', ['viewer']),
          AgentStatus.completed,
        );
        expect(
          await act('Files', 'setChecked', [
            ['notes'],
          ]),
          AgentStatus.completed,
        );
      },
    );

    for (final headless in [true, false]) {
      test('a ${headless ? 'headless ' : ''}combobox asks for a choice that '
          'left its results', () async {
        const results = [
          SelectOption('owner', 'Owner', confirm: 'Removes the owner'),
          SelectOption('viewer', 'Viewer'),
          SelectOption('editor', 'Editor'),
        ];
        final combobox = ComboboxController(
          results,
          initial: ['owner', 'viewer'],
          multiple: true,
        );
        if (headless) {
          mount(
            comboboxPrimitive,
            SdkComboboxOptions(
              id: 'people',
              label: 'People',
              controller: combobox,
            ),
            'People',
          );
        } else {
          combobox.bindObservation(binding(), registry, label: 'People');
        }
        combobox.replaceOptions(const [SelectOption('guest', 'Guest')]);
        for (final (action, args) in [
          ('clear', const <Object?>[]),
          (
            'setValue',
            const [
              ['guest'],
            ],
          ),
        ]) {
          expect(await act('People', action, args), needs);
        }
        expect(combobox.selected, ['owner', 'viewer']);

        final (status, seen) = await approved(
          AgentStep('People', 'setValue', [
            ['viewer'],
          ]),
        );
        expect(
          (status, seen.single.$1),
          (AgentStatus.completed, 'Removes the owner'),
        );
        // It can still be picked again, by its label too.
        expect(
          await act('People', 'setValue', [
            ['Owner'],
          ]),
          needs,
        );
        expect(await act('People', 'clear'), AgentStatus.completed);
        expect(combobox.selected, isEmpty);
      });
    }

    test('a select keeps the mark of a choice that left its options', () {
      final select = SelectController(const [
        SelectOption('owner', 'Owner', confirm: 'Removes the owner'),
      ], initial: 'owner');
      select.replaceOptions(const [SelectOption('guest', 'Guest')]);
      select.updateValueLabels((value) => 'The $value');
      final kept = select.formOptions.last;
      expect((kept.label, kept.confirm), ('The owner', 'Removes the owner'));
    });

    test('a tree under another key asks for the row a set takes out', () async {
      final tree = TreeController([
        TreeItem('x', 'X'),
        TreeItem('keys', 'Keys', confirm: 'Drops the keys'),
      ], mode: TreeMode.multiple);
      tree.setSelected(['keys']);
      binding<List<String>>().bind(
        registry,
        tree,
        component: 'tree',
        label: 'Files',
        key: 'selected',
        action: 'setSelected',
        read: () => tree.selected,
        write: tree.setSelected,
        locked: () => false,
        items: tree.observationItems,
        extraActions: tree.observationActions,
        stepItems: tree.observationChanges,
      );
      for (final action in ['setValue', 'setSelected']) {
        for (final next in [
          <String>[],
          ['x'],
        ]) {
          expect(await act('Files', action, [next]), needs);
        }
      }
      expect(await act('Files', 'setValue', [null]), needs);
      expect(tree.selected, ['keys']);
      tree.setSelected([]);
      expect(
        await act('Files', 'setValue', [
          ['x'],
        ]),
        AgentStatus.completed,
      );
    });

    test('a tree asks for a marked branch that its children check', () async {
      for (final strategy in [
        TreeCheckStrategy.leaf,
        TreeCheckStrategy.branch,
      ]) {
        final tree = mount(
          treePrimitive,
          SdkTreeOptions(
            id: 'files-${strategy.name}',
            controller: TreeController(
              [
                TreeItem(
                  'keys',
                  'Keys',
                  confirm: 'Shares all keys',
                  children: [TreeItem('a', 'A'), TreeItem('b', 'B')],
                ),
                TreeItem('notes', 'Notes'),
              ],
              checkable: true,
              strategy: strategy,
            ),
          ),
          strategy.name,
        ).api.controller;
        Future<AgentStatus> check(List<String> values) =>
            act(strategy.name, 'setChecked', [values]);
        // A part of the branch leaves the branch itself unchecked.
        expect(await check(['a', 'notes']), AgentStatus.completed);
        expect(await check(['a', 'b']), needs);
        expect(tree.checkState('keys'), CheckState.mixed);
        final (status, seen) = await approved(
          AgentStep(strategy.name, 'setChecked', [
            ['a', 'b'],
          ]),
        );
        expect(
          (status, seen.single.$1),
          (AgentStatus.completed, 'Shares all keys'),
        );
        expect(await check([]), needs);
        expect(await check(['a']), needs);
        expect(tree.checkState('keys'), CheckState.checked);
      }
    });

    test('a checkbox group asks for a member that the page hides', () async {
      final group = mount(
        checkboxGroupPrimitive,
        const SdkCheckboxGroupOptions.declarative(defaultValue: ['mail']),
        'Access',
      ).api;
      for (final (value, label, confirm) in [
        ('read', 'Read', null),
        ('mail', 'Mail', null),
        ('root', 'Root', 'Changes a hidden setting'),
        ('beta', 'Beta', null),
      ]) {
        mount(
          checkboxPrimitive,
          SdkCheckboxOptions.declarative(group: group, value: value),
          label,
          confirm: confirm,
        );
      }
      group.renderedItems = () => const [
        (key: 'read', label: 'Read', disabled: false),
        (key: 'mail', label: 'Mail', disabled: false),
        (key: 'root', label: null, disabled: false),
        (key: 'beta', label: null, disabled: false),
      ];
      Future<AgentStatus> set(List<String> values) =>
          act('Access', 'setValue', [values]);
      // Nobody marked these, and the hidden one stays as it is.
      expect(await set(['read', 'beta']), AgentStatus.completed);
      expect(await set(['root']), needs);
      expect(await act('Access', 'setAll', [true]), needs);
      expect(group.value, ['read', 'beta']);

      final asked = <AgentComponent>[];
      final result = await registry.act(
        [
          AgentStep('Access', 'setAll', [true]),
        ],
        allow: (control, _) {
          asked.add(control);
          return true;
        },
      );
      expect(result.status, AgentStatus.completed);
      expect(asked.single.confirm, 'Changes a hidden setting');
      expect(asked.single.items.map((item) => item.value), ['read', 'mail']);
      expect(group.value, ['read', 'mail', 'root', 'beta']);
      expect(await set(['read', 'root']), AgentStatus.completed);
      for (final (action, value) in [
        ('setValue', const <String>[]),
        ('setAll', false),
      ]) {
        final result = await registry.act([
          AgentStep('Access', action, [value]),
        ]);
        expect(result.status, needs);
        expect(
          result.message,
          isNot(matches(RegExp('root', caseSensitive: false))),
        );
      }
      expect(group.value, ['read', 'root']);
    });

    test('a command and every page on the way ask for their marks', () async {
      final ran = <String>[];
      final command = CommandController(const [
        CommandItem('copy', 'Copy'),
        CommandItem('drop', 'Drop table', confirm: 'Drops it'),
        CommandItem(
          'admin',
          'Admin',
          confirm: 'Opens admin',
          children: [
            CommandItem('users', 'Users', children: [CommandItem('x', 'X')]),
          ],
        ),
      ], onAction: (item, [_]) => ran.add(item));
      command.bindObservation(binding(), registry, label: 'Actions');
      expect(await act('Actions', 'run', ['drop']), needs);
      expect(
        await act('Actions', 'setPages', [
          ['admin', 'users'],
        ]),
        needs,
      );
      expect(command.pages, isEmpty);
      expect(await act('Actions', 'run', ['copy']), AgentStatus.completed);
      expect(ran, ['copy']);
    });

    test('a menu entry asks with `confirm`, and not for its looks', () async {
      final ran = <String>[];
      final entries = [
        MenuEntry(
          'archive',
          'Archive',
          destructive: true,
          onSelect: (_) => ran.add('archive'),
        ),
        MenuEntry(
          'delete',
          'Delete',
          confirm: 'Deletes it',
          onSelect: (_) => ran.add('delete'),
        ),
      ];
      final typed = SdkMenuController(entries);
      typed.bindObservation(binding(), registry, label: 'Row');
      mount(
        menuPrimitive,
        SdkMenuOptions.declarative(id: 'file', items: entries),
        'File',
      );
      expect(await act('Row', 'press', ['Delete']), needs);
      expect(await act('File', 'select', ['delete']), needs);
      expect(ran, isEmpty);
      expect(await act('Row', 'press', ['archive']), AgentStatus.completed);
      expect(await act('File', 'select', ['archive']), AgentStatus.completed);
      expect(ran, ['archive', 'archive']);
      final (status, seen) = await approved(
        AgentStep('Row', 'press', ['Delete']),
      );
      expect(status, AgentStatus.completed);
      expect(seen.last.$1, 'Deletes it');
      expect(seen.last.$2, ['delete']);
    });

    test(
      'an entry asks for the marks of the submenu and group it is in',
      () async {
        final ran = <String>[];
        MenuEntry entry(String id, {String? confirm}) =>
            MenuEntry(id, id, confirm: confirm, onSelect: (_) => ran.add(id));
        final entries = [
          MenuEntry(
            'danger',
            'danger',
            kind: MenuEntryKind.submenu,
            confirm: 'Dangerous',
            children: [
              entry('del', confirm: 'Deletes it'),
              entry('drop'),
            ],
          ),
          MenuEntry(
            'admin',
            'admin',
            kind: MenuEntryKind.group,
            confirm: 'Admins only',
            children: [entry('grant')],
          ),
          const MenuRadioGroup(
            'plan',
            'plan',
            initialValue: 'team',
            children: [
              MenuEntry(
                'team',
                'team',
                kind: MenuEntryKind.radio,
                confirm: 'Leaves the team plan',
              ),
              MenuEntry('solo', 'solo', kind: MenuEntryKind.radio),
            ],
          ),
          entry('copy'),
        ];
        final typed = SdkMenuController(entries);
        typed.bindObservation(binding(), registry, label: 'Row');
        mount(
          menuPrimitive,
          SdkMenuOptions.declarative(id: 'file', items: entries),
          'File',
        );
        for (final id in ['del', 'drop', 'grant', 'solo']) {
          expect(await act('File', 'select', [id]), needs, reason: id);
        }
        for (final id in ['danger', 'grant', 'solo']) {
          expect(await act('Row', 'press', [id]), needs, reason: id);
        }
        expect(ran, isEmpty);
        expect(typed.agentConfirm('del'), 'Dangerous; Deletes it');
        expect(await act('File', 'select', ['copy']), AgentStatus.completed);
        expect(await act('Row', 'press', ['copy']), AgentStatus.completed);
        expect(ran, ['copy', 'copy']);
      },
    );

    test('a text field asks for the mark around it', () async {
      final input = InputController();
      String? mark = 'Changes the name';
      final binding = InputObservationBinding()
        ..surroundingConfirm = (() => mark)
        ..bind(registry, input, component: 'input', label: 'Name');
      addTearDown(binding.dispose);
      expect(registry.snapshot().single.confirm, mark);
      expect(await act('Name', 'setValue', ['x']), needs);
      expect(input.value, isEmpty);
      mark = null;
      expect(await act('Name', 'setValue', ['x']), AgentStatus.completed);
    });

    test('a headless tree keeps a disabled row that is checked', () async {
      final tree = TreeController(
        [
          TreeItem('a', 'A', disabled: true),
          TreeItem('b', 'B', confirm: 'Shares B'),
          TreeItem('c', 'C'),
          TreeItem('d', 'D', disabled: true),
        ],
        checkable: true,
        mode: TreeMode.none,
        checked: ['a'],
      );
      mount(
        treePrimitive,
        SdkTreeOptions(id: 'files', controller: tree),
        'Files',
      );
      Future<AgentStatus> check(List<String> rows) =>
          act('Files', 'setChecked', [rows]);
      expect(await check(['a', 'c']), AgentStatus.completed);
      expect(tree.checked, ['a', 'c']);
      expect(await check(['a', 'b']), needs);
      expect(await check(['c']), AgentStatus.refused);
      expect(await check(['a', 'd']), AgentStatus.refused);
      expect(tree.checked, ['a', 'c']);
    });

    test('a private group asks without saying what it holds', () async {
      registry.attach(
        'checkbox-group',
        label: 'Health',
        secret: true,
        canReplaceSecretSelection: () => true,
        read: () => {
          'value': ['a'],
        },
        items: () => const [
          AgentItem('a', 'A', confirm: 'Changes A'),
          AgentItem('b', 'B'),
        ],
        actions: () => {'setValue': (args) => true},
      );
      final (status, seen) = await approved(
        AgentStep(registry.snapshot().single.ref, 'setValue', [
          ['b'],
        ]),
      );
      expect(status, AgentStatus.completed);
      expect(seen.single.$1, 'Changes A');
    });

    test(
      'a single accordion asks for the section an open one closes',
      () async {
        final accordion = AccordionController(
          ['terms', 'help'],
          initial: ['terms'],
          multiple: false,
        );
        accordion.bindObservation(
          binding(),
          registry,
          label: 'Info',
          locked: () => false,
          choices: () => const [
            AgentItem('terms', 'Terms', confirm: 'Closes the terms'),
            AgentItem('help', 'Help'),
          ],
        );
        expect(await act('Info', 'open', ['help']), needs);
        expect(accordion.value, ['terms']);
      },
    );
  });

  group('what a person approves is what runs', () {
    ObservedControl control(
      String label, {
      String? Function()? confirm,
      String? Function()? resolveLabel,
      bool Function()? hidden,
      Iterable<AgentItem> Function()? items,
      required void Function(Object? value) run,
    }) => registry.attach(
      'listbox',
      label: label,
      resolveLabel: resolveLabel,
      resolveConfirm: confirm,
      hidden: hidden,
      items: items,
      read: () => {'value': ''},
      actions: () => {
        'setValue': (args) {
          run(args.single);
          return true;
        },
      },
    );

    test('allow gets the value of an item and the whole button text', () async {
      final ran = <Object?>[];
      control(
        'Plan',
        run: ran.add,
        items: () => const [AgentItem('p2', 'Pro'), AgentItem('p3', 'Max')],
      );
      registry.attach(
        'toolbar',
        label: 'Tools',
        read: () => const {},
        buttons: () => [
          AgentButton('Delete all files', press: () => ran.add('pressed')),
        ],
      );
      final (_, seen) = await approved(AgentStep('Plan', 'setValue', ['pro']));
      expect(seen.single.$2, ['p2']);
      expect(ran, ['p2']);
      final (_, pressed) = await approved(
        AgentStep('Tools', 'press', ['delete all files']),
      );
      expect(pressed.single.$2, ['Delete all files']);
    });

    test('a label several items share runs none of them', () async {
      final ran = <Object?>[];
      control(
        'Person',
        run: ran.add,
        items: () => const [AgentItem('1', 'Kim'), AgentItem('2', 'Kim')],
      );
      final result = await registry.act([
        AgentStep('Person', 'setValue', ['Kim']),
      ]);
      expect(result.status, AgentStatus.refused);
      expect(result.message, contains('Use the value of one: 1, 2'));
      expect(await act('Person', 'setValue', ['2']), AgentStatus.completed);
      expect(ran, ['2']);
    });

    test('a tree that sets `selected` takes labels like `setValue`', () async {
      List<TreeItem> rows([String first = 'One']) => [
        TreeItem('a', first),
        TreeItem('b', 'Same'),
        TreeItem('c', 'Same'),
        TreeItem('off', 'Off', disabled: true),
      ];
      final tree = TreeController(rows(), mode: TreeMode.multiple);
      binding<List<String>>().bind(
        registry,
        tree,
        component: 'tree',
        label: 'Files',
        key: 'selected',
        action: 'setSelected',
        read: () => tree.selected,
        write: tree.setSelected,
        locked: () => false,
        items: tree.observationItems,
        extraActions: tree.observationActions,
        stepItems: tree.observationChanges,
      );
      final (status, seen) = await approved(
        AgentStep('Files', 'setSelected', [
          ['One'],
        ]),
      );
      expect(status, AgentStatus.completed);
      expect(seen.single.$2, [
        ['a'],
      ]);
      expect(tree.selected, ['a']);
      final many = await registry.act([
        AgentStep('Files', 'setSelected', [
          ['Same'],
        ]),
      ]);
      expect(many.status, AgentStatus.refused);
      expect(many.message, contains('Use the value of one: b, c.'));
      expect(
        await act('Files', 'setSelected', [
          ['off'],
        ]),
        AgentStatus.refused,
      );
      final result = await registry.act(
        [
          AgentStep('Files', 'setSelected', [
            ['b'],
          ]),
        ],
        allow: (_, _) async {
          tree.replaceItems([...rows().take(1), TreeItem('b', 'Other')]);
          return true;
        },
      );
      expect(result.status, AgentStatus.refused);
      expect(tree.selected, ['a']);
    });

    test('a page that changed while a person decided stops the step', () async {
      for (final change in ['hidden', 'label', 'items']) {
        final ran = <Object?>[];
        var changed = false;
        final entry = control(
          'Row $change',
          resolveLabel: () =>
              changed && change == 'label' ? 'Other' : 'Row $change',
          hidden: () => changed && change == 'hidden',
          items: () => [
            AgentItem('a', changed && change == 'items' ? 'Other' : 'A'),
          ],
          run: ran.add,
        );
        final result = await registry.act([
          AgentStep(entry.ref, 'setValue', ['a']),
        ], allow: (_, _) async => changed = true);
        expect(result.status, isNot(AgentStatus.completed), reason: change);
        expect(ran, isEmpty, reason: change);
        entry.detach();
      }
    });

    test('a mark that appears while a person decides is asked too', () async {
      final ran = <Object?>[], asked = <String?>[];
      String? mark;
      control('Plan', confirm: () => mark, run: ran.add);
      Future<AgentStatus> step(bool Function() answer) async =>
          (await registry.act(
            [
              AgentStep('Plan', 'setValue', ['x']),
            ],
            allow: (control, _) async {
              asked.add(control.confirm);
              mark = 'Costs money';
              return answer();
            },
          )).status;
      expect(await step(() => asked.length == 1), AgentStatus.refused);
      expect(asked, [null, 'Costs money']);
      expect(ran, isEmpty);
      expect(await step(() => true), AgentStatus.completed);
      expect(ran, ['x']);
    });

    test('a press reaches only the button that was approved', () async {
      final pressed = <String>[];
      var toasts = ['first'];
      registry.attach(
        'toast',
        label: 'Notices',
        read: () => const {},
        buttons: () => [
          for (final toast in toasts)
            AgentButton('Undo', key: toast, press: () => pressed.add(toast)),
        ],
      );
      final step = AgentStep('Notices', 'press', ['Undo']);
      final replaced = await registry.act(
        [step],
        allow: (_, _) async {
          toasts = ['second'];
          return true;
        },
      );
      expect(replaced.status, isNot(AgentStatus.completed));
      expect(pressed, isEmpty);
      final joined = await registry.act(
        [step],
        allow: (_, _) async {
          toasts = ['third', 'second'];
          return true;
        },
      );
      expect(joined.status, AgentStatus.completed);
      expect(pressed, ['second']);
    });

    for (final change in ['nothing', 'record', 'late record', 'item']) {
      test('a closed list that loads its options stops when it shows another '
          'record: $change', () async {
        var name = 'Alice role', rename = false;
        var options = <SelectOption>[
          if (change == 'item') const SelectOption('admin', 'Admin'),
        ];
        final list = ComboboxController(options);
        addTearDown(list.dispose);
        var loads = 0;
        final instance = comboboxPrimitive.create(
          SdkComboboxOptions(id: 'role', controller: list),
          observer: registry,
        );
        addTearDown(instance.dispose);
        instance.resolveRenderedLabel = () => name;
        // The page renders the options only while the list is open.
        instance.renderedItemMarks = () => [
          if (list.isOpen) ...options.map((option) => option.agentItem),
        ];
        list.addListener(() {
          if (!list.isOpen || loads++ > 0) return;
          scheduleMicrotask(() {
            if (change != 'item') {
              options = const [SelectOption('admin', 'Admin')];
              list.replaceOptions(options);
            }
            if (rename) name = 'Bob role';
          });
        });
        final asked = <String?>[];
        final result = await registry.act(
          [
            AgentStep(registry.snapshot().single.ref, 'setValue', ['admin']),
          ],
          allow: (control, _) async {
            asked.add(control.label);
            await pumpEventQueue();
            if (change == 'record') name = 'Bob role';
            if (change == 'late record') rename = true;
            if (change == 'item') {
              options = const [SelectOption('admin', 'Owner')];
              list.replaceOptions(options);
            }
            return true;
          },
        );
        expect(asked, ['Alice role']);
        if (change == 'nothing') {
          expect(result.status, AgentStatus.completed);
          expect(list.selected, ['admin']);
        } else {
          expect(result.status, isNot(AgentStatus.completed));
          expect(result.message, contains('Read the page again'));
          expect(list.selected, isEmpty);
        }
        expect(loads > 0, change == 'nothing' || change == 'late record');
      });
    }
  });

  group('one at a time', () {
    test('an agent can\'t act while a stage or an undo waits', () async {
      var value = 'a';
      final entry = registry.attach(
        'input',
        label: 'Name',
        read: () => {'value': value},
        actions: () => {
          'setValue': (args) {
            value = args.single! as String;
            return true;
          },
        },
        restore: (_, _, previous) {
          value = previous! as String;
          return true;
        },
      );
      var confirms = 0;
      registry.attach(
        'button',
        label: 'Confirm',
        read: () => const {},
        actions: () => {
          'press': (_) {
            confirms++;
            return true;
          },
        },
      );
      final answer = Completer<bool>();
      final stage = stageChanges(registry, [
        StagedChange(entry.ref, 'b'),
      ], allow: (_, _) => answer.future);
      await pumpEventQueue();
      final press = act('Confirm', 'press');
      await pumpEventQueue();
      expect(confirms, 0);
      answer.complete(true);
      await stage;
      expect(await press, AgentStatus.completed);

      final undo = Completer<bool>();
      final history = SdkHistory(registry, allow: (_, _) => undo.future);
      addTearDown(history.dispose);
      entry.change('value', 'a', 'b', 'input');
      final undone = history.undoSourceAsync(history.entries.single.source);
      await pumpEventQueue();
      final again = act('Confirm', 'press');
      await pumpEventQueue();
      expect(confirms, 1);
      undo.complete(true);
      await undone;
      await again;
      expect((value, confirms), ('a', 2));
    });

    test('an allow callback can stage a preview and take it back', () async {
      var value = 'a';
      final entry = registry.attach(
        'input',
        label: 'Name',
        read: () => {'value': value},
        actions: () => {
          'setValue': (args) {
            value = args.single! as String;
            return true;
          },
        },
      );
      final page = Zone.current, seen = <String>[];
      for (final fromHandler in [false, true]) {
        late Future<StagedChanges> other;
        final result = await registry
            .act(
              [
                AgentStep(entry.ref, 'setValue', ['b']),
              ],
              allow: (_, step) async {
                await pumpEventQueue();
                final staged = await stageChanges(registry, [
                  StagedChange(entry.ref, 'preview'),
                ]);
                seen.add(value);
                // One that starts elsewhere still waits for the answer.
                other = page.run(
                  () => stageChanges(registry, [StagedChange(entry.ref, 'c')]),
                );
                await pumpEventQueue();
                seen.add(value);
                // A dialog's own handler runs in the zone of its renderer.
                expect(
                  await (fromHandler
                      ? page.run(staged.revert)
                      : staged.revert()),
                  isEmpty,
                );
                seen.add(value);
                return true;
              },
            )
            .timeout(const Duration(seconds: 5));
        expect(result.status, AgentStatus.completed);
        expect((await other).applied.single.previous, 'b');
        expect(value, 'c');
        value = 'a';
      }
      expect(seen, [
        for (var i = 0; i < 2; i++) ...['preview', 'preview', 'a'],
      ]);
    });

    for (final (waits, together) in [
      (true, false),
      (false, false),
      (true, true),
      (false, true),
    ]) {
      test('a press can run an undo that it '
          '${waits ? 'waits for' : 'leaves running'}, and a step in '
          '${together ? 'the same' : 'another'} call waits', () async {
        var value = 'b', presses = 0;
        final entry = registry.attach(
          'input',
          label: 'Name',
          read: () => {'value': value},
          restore: (_, _, previous) {
            value = previous! as String;
            return true;
          },
        );
        final answer = Completer<bool>();
        final history = SdkHistory(registry, allow: (_, _) => answer.future);
        addTearDown(history.dispose);
        entry.change('value', 'a', 'b', 'input');
        // A click handler runs in the zone of its renderer.
        final page = Zone.current;
        registry.attach(
          'button',
          label: 'Undo',
          read: () => const {},
          actions: () => {
            'press': (_) async {
              final undo = page.run(
                () => history.undoSourceAsync(history.entries.single.source),
              );
              if (waits) await undo;
              return true;
            },
          },
        );
        registry.attach(
          'button',
          label: 'Confirm',
          read: () => const {},
          actions: () => {'press': (_) => ++presses > 0},
        );
        final AgentStep first = AgentStep('Undo', 'press'),
            second = AgentStep('Confirm', 'press');
        final undone = registry.act([first, if (together) second]);
        final next = registry.act([if (!together) second]);
        await pumpEventQueue();
        final later = act('Confirm', 'press');
        await pumpEventQueue();
        expect(presses, 0);
        answer.complete(true);
        expect((await undone).status, AgentStatus.completed);
        expect((await next).status, AgentStatus.completed);
        expect(await later, AgentStatus.completed);
        expect((value, presses), ('a', 2));
      });
    }

    test('a cancelled call runs no step after an undo that waits', () async {
      var presses = 0;
      final entry = registry.attach(
        'input',
        label: 'Name',
        read: () => const {'value': 'b'},
        restore: (_, _, _) => true,
      );
      final answer = Completer<bool>(), cancel = Completer<void>();
      final history = SdkHistory(registry, allow: (_, _) => answer.future);
      addTearDown(history.dispose);
      entry.change('value', 'a', 'b', 'input');
      registry.attach(
        'button',
        label: 'Undo',
        read: () => const {},
        actions: () => {
          'press': (_) {
            history.undoSourceAsync(history.entries.single.source);
            return true;
          },
        },
      );
      registry.attach(
        'button',
        label: 'Confirm',
        read: () => const {},
        actions: () => {'press': (_) => ++presses > 0},
      );
      final call = registry.act([
        AgentStep('Undo', 'press'),
        AgentStep('Confirm', 'press'),
      ], cancel: cancel.future);
      await pumpEventQueue();
      cancel.complete();
      final result = await call.timeout(const Duration(seconds: 5));
      expect((result.status, result.completed), (AgentStatus.cancelled, 1));
      answer.complete(true);
      await pumpEventQueue();
      expect(presses, 0);
    });

    for (final undo in [true, false]) {
      test('${undo ? 'an undo' : 'a seek'} that nobody answers ends', () async {
        registry = ObservationRegistry(
          confirmationTimeout: const Duration(milliseconds: 50),
        );
        final values = {'first': 'b', 'second': 'b'};
        final entries = [
          for (final name in values.keys)
            registry.attach(
              'input',
              label: name,
              read: () => {'value': values[name]},
              restore: (_, _, previous) {
                values[name] = previous! as String;
                return true;
              },
            ),
        ];
        var asks = 0, presses = 0;
        final answer = Completer<bool>();
        final history = SdkHistory(
          registry,
          allow: (_, _) {
            asks++;
            return answer.future;
          },
        );
        addTearDown(history.dispose);
        for (final entry in entries) {
          entry.change('value', 'a', 'b', 'input');
        }
        registry.attach(
          'button',
          label: 'Next',
          read: () => const {},
          actions: () => {'press': (_) => ++presses > 0},
        );
        final work = undo
            ? history.undoSourceAsync(history.entries.first.source)
            : history.seekAsync(0);
        final next = act('Next', 'press');
        await pumpEventQueue();
        expect((asks, presses), (1, 0));
        final failed = await work.timeout(const Duration(seconds: 5));
        expect(failed, hasLength(undo ? 2 : 1));
        expect(await next, AgentStatus.completed);
        // A late yes restores nothing.
        answer.complete(true);
        await pumpEventQueue();
        expect((asks, presses, history.position), (1, 1, 2));
        expect(values.values, ['b', 'b']);
      });
    }
  });

  group('marks the page reads for a step', () {
    late SelectController select;
    late Map<String, String?> marks;
    late List<Set<String>> reads;
    late ValueObservationBinding<List<String>> plan;
    setUp(() {
      select = SelectController(const [
        SelectOption('a', 'Alpha'),
        SelectOption('b', 'Beta'),
        SelectOption('c', 'Gamma'),
      ]);
      marks = {'a': null, 'b': 'Costs more', 'c': null};
      reads = [];
      plan = binding<List<String>>()
        ..readItemMarks = (values) async {
          reads.add(values);
          return (
            items: [
              for (final value in values)
                if (marks.containsKey(value))
                  AgentItem(value, '', confirm: marks[value]),
            ],
            unread: values.difference(marks.keys.toSet()),
          );
        };
      plan.bind(
        registry,
        select,
        component: 'select',
        key: 'value',
        action: 'setValue',
        label: 'Plan',
        items: () => select.formOptions.map((option) => option.agentItem),
        read: () => select.selectedValues,
        write: select.setValues,
        locked: () => false,
        extraActions: select.observationActions,
      );
    });

    test('count for what it picks and takes out', () async {
      expect(await act('Plan', 'setValue', ['Beta']), needs);
      expect(await act('Plan', 'setValue', ['a']), AgentStatus.completed);
      select.setValues(['b']);
      expect(await act('Plan', 'clear'), needs);
      expect(await act('Plan', 'setValue', ['a']), needs);
      expect(select.selected, 'b');
      final (status, seen) = await approved(AgentStep('Plan', 'clear'));
      expect(status, AgentStatus.completed);
      expect(seen.single.$1, 'Costs more');
      // A step on no item reads none.
      reads.clear();
      expect(await act('Plan', 'setOpen', [true]), AgentStatus.completed);
      expect(reads, isEmpty);
    });

    test('need a person when they can not be read', () async {
      marks.remove('c');
      expect(await act('Plan', 'setValue', ['c']), needs);
      expect(await act('Plan', 'setValue', ['a']), AgentStatus.completed);
      final (status, seen) = await approved(
        AgentStep('Plan', 'setValue', ['c']),
      );
      expect(status, AgentStatus.completed);
      expect(seen.single.$1, 'Whether "Gamma" needs approval can\'t be read');
    });

    test('are asked again when one comes while a person decides', () async {
      final asked = <String?>[];
      final result = await registry.act(
        [
          AgentStep('Plan', 'setValue', ['a']),
        ],
        allow: (control, _) {
          asked.add(control.confirm);
          marks['a'] = 'New';
          return asked.length == 1;
        },
      );
      expect(result.status, AgentStatus.refused);
      expect(asked, [null, 'New']);
      expect(select.selected, null);
    });

    test('count for an undo', () async {
      final asked = <String?>[];
      final history = SdkHistory(
        registry,
        allow: (control, _) {
          asked.add(control.confirm);
          return true;
        },
      );
      addTearDown(history.dispose);
      withChangeSource(ChangeSource.agent, () => select.setValues(['b']));
      expect(await history.undoSourceAsync(ChangeSource.agent), isEmpty);
      expect(asked, ['Costs more']);
      expect(select.selected, null);
    });
  });

  test(
    'a private toggle group asks for every mark when it is replaced',
    () async {
      final group = ToggleGroupController(const [
        ToggleItem('a', 'Alpha'),
        ToggleItem('b', 'Beta', confirm: 'Shares it'),
      ], secret: true);
      group.bindObservation(binding(), registry, label: 'Mode');
      final mode = registry.snapshot().single.ref;
      // Which one it holds is never said, so either may be taken out.
      expect(
        await act(mode, 'setValue', [
          ['a'],
        ]),
        needs,
      );
      expect(group.value, isEmpty);
    },
  );
}
