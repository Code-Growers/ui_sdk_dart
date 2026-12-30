import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream agent.test.ts cases about what an agent's
/// page remembers and how a press reaches a popup's buttons. Dart has no DOM:
/// an [ObservationRegistry] is the page, observed primitives and bindings
/// are its components, and what a renderer would read from the DOM (a row's
/// text, a popup's buttons and text, a modal making the rest inert) comes
/// through the observation placement hooks or `attach`.
void main() {
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  PrimitiveInstance<O, S, A, P> mount<O, S, A, P>(
    PrimitiveDefinition<O, S, A, P> definition,
    O options,
    String label, {
    bool secret = false,
  }) {
    final instance = definition.create(
      options,
      observer: registry,
      label: label,
      secret: secret,
    );
    addTearDown(instance.dispose);
    return instance;
  }

  // A checkbox with its label, the way a renderer binds it.
  PrimitiveInstance<
    SdkCheckboxOptions,
    Object,
    CheckApi<CheckState>,
    CheckboxParts
  >
  mountCheckbox(
    String label, {
    CheckState defaultChecked = CheckState.unchecked,
    void Function(ValueChange<CheckState, CheckReason>)? onCheckedChange,
    String? Function()? row,
  }) {
    final instance = checkboxPrimitive.create(
      SdkCheckboxOptions.declarative(
        defaultChecked: defaultChecked,
        onCheckedChange: onCheckedChange,
      ),
      observer: registry,
      label: label,
    );
    if (row != null) instance.surroundingRow = row;
    addTearDown(() {
      if (instance.context.mounted) instance.dispose();
    });
    return instance;
  }

  AgentStep check(String ref, [bool checked = true]) =>
      AgentStep(ref, 'setChecked', [checked]);

  AgentComponent? find(String label) => registry
      .snapshot()
      .where((component) => component.label == label && !component.offPage)
      .firstOrNull;

  // A Button, the way a renderer binds one, and how often it was pressed.
  ({ButtonObservationBinding binding, List<int> presses}) mountButton(
    String text, {
    Object? element,
  }) {
    final presses = <int>[];
    final binding = ButtonObservationBinding();
    if (element != null) binding.ownButton = () => element;
    binding.bind(
      registry,
      label: text,
      available: () => true,
      press: () {
        presses.add(1);
        return true;
      },
      read: () => const {},
    );
    addTearDown(binding.dispose);
    return (binding: binding, presses: presses);
  }

  // A row's actions popover whose Remove button renders once it opens, the
  // way a renderer renders its content, and every open change it hears.
  ({
    PrimitiveInstance<SdkPopoverOptions, bool, PopoverApi, PopoverParts>
    instance,
    List<int> clicks,
    List<(bool, ChangeSource)> changes,
  })
  mountActions({String? confirm, bool disabled = false}) {
    final clicks = <int>[];
    final changes = <(bool, ChangeSource)>[];
    final instance = popoverPrimitive.create(
      SdkPopoverOptions.declarative(
        id: 'actions',
        onOpenChange: (change) =>
            changes.add((change.value, currentChangeSource)),
      ),
      observer: registry,
      label: 'Actions for Tom Becker',
    );
    instance.renderedButtons = () => [
      if (instance.api.isOpen)
        AgentButton(
          'Remove',
          press: () => clicks.add(1),
          disabled: disabled,
          confirm: confirm,
        ),
    ];
    addTearDown(instance.dispose);
    return (instance: instance, clicks: clicks, changes: changes);
  }

  // An open popover with buttons and text of its own.
  PrimitiveInstance<SdkPopoverOptions, bool, PopoverApi, PopoverParts>
  mountPopover(
    String label, {
    List<AgentButton> Function()? buttons,
    List<AgentText> Function()? text,
  }) {
    final instance = popoverPrimitive.create(
      const SdkPopoverOptions.declarative(id: 'popover', defaultOpen: true),
      observer: registry,
      label: label,
    );
    instance.renderedButtons = () => buttons?.call() ?? const [];
    if (text != null) instance.renderedText = text;
    addTearDown(instance.dispose);
    return instance;
  }

  // Orders on pages, under a modal that makes them inert while it's open.
  void mountOrders({required bool Function() inert}) {
    final saved = <String, bool>{};
    void Function() addSwitch(String id, String text) {
      final instance = checkboxPrimitive.create(
        SdkCheckboxOptions.declarative(
          defaultChecked: saved[id] == true
              ? CheckState.checked
              : CheckState.unchecked,
          onCheckedChange: (change) =>
              saved[id] = change.value == CheckState.checked,
        ),
        observer: registry,
        label: text,
      )..surroundingInert = inert;
      return instance.dispose;
    }

    var leave = addSwitch('order-1', 'Order 1');
    final pages = paginationPrimitive.create(
      SdkPaginationOptions.declarative(
        pageCount: 3,
        onPageChange: (change) {
          leave();
          leave = addSwitch('order-${change.value}', 'Order ${change.value}');
        },
      ),
      observer: registry,
      label: 'Pages',
    )..surroundingInert = inert;
    addTearDown(() {
      leave();
      pages.dispose();
    });
  }

  group('agent', () {
    test('a value its parent takes a moment later did take', () async {
      late final PrimitiveInstance<
        SdkCheckboxOptions,
        Object,
        CheckApi<CheckState>,
        CheckboxParts
      >
      instance;
      SdkCheckboxOptions options(CheckState checked) =>
          SdkCheckboxOptions.declarative(
            checked: checked,
            onCheckedChange: (change) => Timer(
              const Duration(milliseconds: 100),
              () => instance.updateOptions(options(change.value)),
            ),
          );
      instance = mount(
        checkboxPrimitive,
        options(CheckState.unchecked),
        'Accept the terms',
      );
      final outcome = await registry.act([check('Accept the terms')]);
      expect(outcome.ok, isTrue, reason: outcome.message);
      expect(instance.api.checked, CheckState.checked);
    });

    test(
      'a component that leaves the page stays in the snapshot as off the page, with the state it had',
      () async {
        final instance = mountCheckbox(
          'Send a weekly digest',
          defaultChecked: CheckState.checked,
        );
        final ref = registry.snapshot().single.ref;
        instance.dispose();
        final left = registry.snapshot().singleWhere((c) => c.ref == ref);
        expect(left.component, 'checkbox');
        expect(left.offPage, isTrue);
        expect(left.label, 'Send a weekly digest');
        expect(left.state, {'checked': true});
        expect(left.actions, isEmpty);
        final outcome = await registry.act([check(ref)]);
        expect(outcome.message, contains('No component'));
      },
    );

    test(
      "how a private field shows isn't redacted: a password's visible and a list's open",
      () async {
        mount(
          passwordInputPrimitive,
          const SdkInputOptions.declarative(defaultValue: 'hunter2'),
          'Password',
        );
        // A select inside data-agent-secret, as its trigger binds it.
        var open = false;
        registry.attach(
          'select',
          label: 'Plan',
          secret: true,
          read: () => {'value': null, 'open': open},
          actions: () => {
            'setOpen': (args) {
              if (args case [final bool next]) open = next;
              return true;
            },
          },
        );
        expect(find('Password')!.state, {
          'visible': false,
          'value': '[redacted]',
        });
        expect(find('Plan')!.state['open'], false);
        final outcome = await registry.act([
          AgentStep('Password', 'setVisible', [true]),
          AgentStep('Plan', 'setOpen', [true]),
        ]);
        expect(outcome.ok, isTrue, reason: outcome.message);
        expect(
          [
            for (final step in outcome.steps)
              [for (final change in step.changes) (change.key, change.value)],
          ],
          [
            [('visible', true)],
            [('open', true)],
          ],
        );
        expect(find('Password')!.state, {
          'visible': true,
          'value': '[redacted]',
        });
        expect(find('Plan')!.state['open'], true);
        expect(_dump(outcome), isNot(contains('hunter2')));
      },
    );

    test(
      'a combobox that renders its own items and shows none refuses a value, unless it allows custom values',
      () async {
        // A combobox whose items the app renders as its children, open with
        // none of them, bound the way a renderer binds it.
        _Field<T> combobox<T>(
          String label,
          T initial, {
          bool allowCustomValue = false,
        }) {
          final field = _Field<T>(initial);
          final binding = ValueObservationBinding<T>();
          binding.bind(
            registry,
            field,
            component: 'combobox',
            key: 'value',
            action: 'setValue',
            label: label,
            read: () => field.value,
            // No item takes its text, unless any text is a value.
            write: (value) => allowCustomValue && field.set(value),
            locked: () => false,
            renderedItems: () => const [],
            extraActions: () => {'setOpen': (_) => true},
          );
          addTearDown(binding.dispose);
          return field;
        }

        final region = combobox<String?>('Region', null);
        final refused = await registry.act([
          AgentStep('Region', 'setValue', ['Tokyo']),
        ]);
        expect(
          refused.message,
          matches(
            RegExp(r'^No item "Tokyo" in Region \(c\d+\)\. Its items: none\.$'),
          ),
        );
        expect(region.value, isNull);
        final stops = combobox<List<String>>('Stops', const []);
        final list = await registry.act([
          AgentStep('Stops', 'setValue', [
            ['tok'],
          ]),
        ]);
        expect(list.message, matches(RegExp(r'^No item "tok" in Stops ')));
        expect(stops.value, isEmpty);
        final city = combobox<String?>('City', null, allowCustomValue: true);
        final taken = await registry.act([
          AgentStep('City', 'setValue', ['Tokyo']),
        ]);
        expect(taken.ok, isTrue, reason: taken.message);
        expect(city.value, 'Tokyo');
      },
    );

    test(
      "opening a select names no item, so a disabled empty placeholder doesn't stop it",
      () async {
        // Dart's SelectOption refuses an empty value, so the select is bound
        // the way a renderer binds one, with its options as agent items.
        final field = _Field<String>('');
        var open = false;
        final binding = ValueObservationBinding<String>();
        binding.bind(
          registry,
          field,
          component: 'select',
          key: 'value',
          action: 'setValue',
          label: 'Region',
          read: () => field.value,
          normalizeValue: (value) => value == 'Tokyo' ? 'tyo' : value,
          write: field.set,
          locked: () => false,
          items: () => const [
            AgentItem('', 'Choose a region', disabled: true),
            AgentItem('tyo', 'Tokyo'),
          ],
          extraActions: () => {
            'open': (args) => args.isEmpty && (open = true),
            'toggle': (args) => args.isEmpty && ((open = !open) || true),
          },
        );
        addTearDown(binding.dispose);
        final chosen = await registry.act([
          AgentStep('Region', 'setValue', ['Tokyo']),
        ]);
        expect(chosen.ok, isTrue, reason: chosen.message);
        for (final action in ['open', 'toggle']) {
          final outcome = await registry.act([AgentStep('Region', action)]);
          expect([action, outcome.message], [action, null]);
          open = false;
        }
      },
    );

    test("a reading, like a progress bar's value, is in the snapshot", () {
      // A reading is a component with state and no actions.
      registry.attach(
        'progress',
        label: 'Upload',
        read: () => {'value': 2, 'max': 4},
      );
      final upload = find('Upload')!;
      expect(upload.state, {'value': 2, 'max': 4});
      expect(upload.actions, isEmpty);
    });

    test('a reading inside data-agent-secret is redacted', () {
      registry.attach(
        'progress',
        label: 'Credit score',
        secret: true,
        read: () => {'value': 3, 'max': 4},
      );
      expect(find('Credit score')!.state['value'], '[redacted]');
    });

    test(
      'of two components on one field, the step goes to the one that takes its action',
      () async {
        final message = mount(
          textareaPrimitive,
          const SdkInputOptions.declarative(),
          'Message',
        );
        // The mention menu reads and edits the same field's text.
        mount(
          triggerMenuPrimitive,
          SdkTriggerMenuOptions.declarative(
            id: 'mentions',
            triggers: const [TriggerDefinition('@')],
            editorAdapter: TextEditorAdapter(
              text: () => message.api.value,
              selection: () => null,
              subscribe: (_) => () {},
              replace: (_, _, _, _) => false,
            ),
          ),
          'Message',
        );
        final named = [
          for (final component in registry.snapshot())
            if (component.label == 'Message') component.component,
        ]..sort();
        expect(named, ['textarea', 'trigger-menu']);
        final outcome = await registry.act([
          AgentStep('Message', 'setValue', ['Hello']),
        ]);
        expect(outcome.ok, isTrue, reason: outcome.message);
        expect(message.api.value, 'Hello');
      },
    );

    test(
      "a long page's snapshot stops at 100, keeps what's open and ends with how many were left out",
      () {
        for (var index = 1; index <= 120; index++) {
          mountButton('Row $index');
        }
        registry.attach(
          'select',
          label: 'Status',
          read: () => {'value': null, 'open': true},
          items: () => const [
            AgentItem('Open', 'Open'),
            AgentItem('Closed', 'Closed'),
          ],
        );
        final screen = registry.snapshot();
        expect(screen, hasLength(101));
        expect(
          screen.any((c) => c.label == 'Status' && c.state['open'] == true),
          isTrue,
        );
        final more = screen.last;
        expect(more.ref, 'more');
        expect(more.component, 'more');
        expect(more.use, 'query');
        expect(more.actions, isEmpty);
        expect(more.more, greaterThanOrEqualTo(21));
      },
    );

    test(
      'presses the button a component is, and a button inside an open one',
      () async {
        final save = mountButton('Save');
        final component = registry.snapshot().single;
        expect(component.component, 'button');
        expect(component.label, 'Save');
        expect(component.actions, ['press']);
        await registry.act([AgentStep(component.ref, 'press')]);
        expect(save.presses, hasLength(1));
      },
    );
  });

  group('agent rows', () {
    test("an expect step checks a row's text and a checked state", () async {
      mountCheckbox('Select', row: () => 'Priya Shah Admin');
      final outcome = await registry.act([
        AgentStep('Priya Shah', 'expect', ['Admin']),
        AgentStep('Priya Shah', 'expect', [false]),
        AgentStep('Priya Shah', 'expect', ['Member']),
      ]);
      expect(outcome.completed, 2);
      expect(
        outcome.message,
        matches(
          RegExp(
            r'^Select \(c\d+\) is "Priya Shah Admin", not "Member"\. The '
            r'steps before this one stay done\.$',
          ),
        ),
      );
    });

    test(
      "a press with nothing but text from a button's row is refused, and names the button's ref",
      () async {
        final archive = mountButton('Archive');
        archive.binding.surroundingRow = () => 'Example guide';
        final ref = registry.snapshot().single.ref;
        final refused = await registry.act([
          AgentStep('Example guide', 'press'),
        ]);
        expect(refused.status, AgentStatus.refused);
        expect(
          refused.message,
          '"Example guide" is text on the row of $ref Archive (Example guide), '
          'not its name. To press it, use its ref, $ref.',
        );
        expect(archive.presses, isEmpty);
        for (final step in [
          AgentStep('Example guide', 'press', ['Archive']),
          AgentStep(ref, 'press'),
          AgentStep('archive', 'press'),
        ]) {
          expect((await registry.act([step])).ok, isTrue);
        }
        expect(archive.presses, hasLength(3));
      },
    );
  });

  group('agent refs', () {
    test(
      'twins with the same label that leave and come back keep their own refs, with no off-page copy left',
      () async {
        final a = mountCheckbox(
          'Notify me',
          defaultChecked: CheckState.checked,
        );
        final b = mountCheckbox('Notify me');
        final [refA, refB] = [for (final c in registry.snapshot()) c.ref];
        a.dispose();
        b.dispose();
        final a2 = mountCheckbox(
          'Notify me',
          defaultChecked: CheckState.checked,
        );
        final b2 = mountCheckbox('Notify me');
        final twins = [
          for (final c in registry.snapshot())
            if (c.label == 'Notify me') c,
        ];
        expect(
          [for (final c in twins) (c.ref, c.state['checked'])],
          [(refA, true), (refB, false)],
        );
        expect(twins.any((c) => c.offPage), isFalse);
        await registry.act([check(refB)]);
        expect(a2.api.checked, CheckState.checked);
        expect(b2.api.checked, CheckState.checked);
      },
    );

    test(
      'only the last 500 labels that left keep a ref for when they come back',
      () {
        ({String ref, void Function() unmount}) mountField(String label) {
          final instance = inputPrimitive.create(
            const SdkInputOptions.declarative(),
            observer: registry,
            label: label,
          );
          final ref = registry
              .snapshot()
              .firstWhere((c) => c.label == label && !c.offPage)
              .ref;
          return (ref: ref, unmount: instance.dispose);
        }

        final first = mountField('Note 0');
        first.unmount();
        var last = first;
        for (var index = 1; index <= 500; index++) {
          last = mountField('Note $index');
          last.unmount();
        }
        final again = mountField('Note 0');
        final lastAgain = mountField('Note 500');
        addTearDown(again.unmount);
        addTearDown(lastAgain.unmount);
        expect(again.ref, isNot(first.ref));
        expect(lastAgain.ref, last.ref);
      },
    );

    test(
      "a component keeps its ref when its row's text changed before it left",
      () {
        var text = 'Priya Shah Member';
        final instance = mountCheckbox('Select', row: () => text);
        final ref = registry.snapshot().single.ref;
        text = 'Priya Shah Admin';
        registry.snapshot();
        instance.dispose();
        mountCheckbox('Select', row: () => text);
        expect(
          [
            for (final c in registry.snapshot())
              if (!c.offPage) c.ref,
          ],
          [ref],
        );
      },
    );
  });

  group('agent press', () {
    test(
      "an open component whose label only holds the words doesn't beat the exact label",
      () async {
        final system = mountButton('System');
        final row = mount(
          collapsiblePrimitive,
          const CollapsibleOptions(defaultOpen: true),
          'Read live-system.png',
        );
        row.renderedButtons = () => [
          AgentButton('read live-system.png', press: () => row.api.press()),
        ];
        final outcome = await registry.act([AgentStep('System', 'press')]);
        expect(outcome.message, contains('"System" names 2 components'));
        expect(system.presses, isEmpty);
        expect(row.api.isOpen, isTrue);
      },
    );

    test(
      'a press with the text of a button in the dialog a Button opens is on the dialog',
      () async {
        final element = Object();
        final own = mountButton('Delete project', element: element);
        final clicked = <int>[];
        final confirm = mount(
          dialogPrimitive,
          const SdkDialogOptions.declarative(id: 'delete-dialog'),
          'Delete project',
        );
        confirm.trigger = () => element;
        confirm.renderedButtons = () => [
          if (confirm.api.isOpen)
            AgentButton('Delete forever', press: () => clicked.add(1)),
        ];
        final outcome = await registry.act([
          AgentStep('Delete project', 'press', ['Delete forever']),
        ]);
        expect(outcome.ok, isTrue, reason: outcome.message);
        expect(clicked, hasLength(1));
        expect(own.presses, isEmpty);
      },
    );

    test('press opens a closed popup to press a button inside it', () async {
      final actions = mountActions();
      final outcome = await registry.act([
        AgentStep('Tom Becker', 'press', ['remove']),
      ]);
      // The popover stays open here, since its button doesn't close it, and
      // the step says what it pressed.
      expect(outcome.ok, isTrue, reason: outcome.message);
      expect(
        outcome.steps.single.result,
        matches(RegExp(r'^Pressed "Remove", after opening c\d+\.$')),
      );
      expect(actions.clicks, hasLength(1));
    });

    test(
      'press takes a button whose words the text holds in order from its first, and refuses any other near miss',
      () async {
        final pressed = <String>[];
        mountPopover(
          'Actions for Noor Rahman',
          buttons: () => [
            for (final text in ['Edit', 'Mark paid', 'Archive'])
              AgentButton(text, press: () => pressed.add(text)),
          ],
        );
        Future<AgentResult> press(String text) => registry.act([
          AgentStep('Noor Rahman', 'press', [text]),
        ]);
        expect((await press('Mark as paid')).ok, isTrue);
        expect((await press('Mark it paid now')).ok, isTrue);
        expect(pressed, ['Mark paid', 'Mark paid']);
        for (final text in ['Paid mark', 'Do not mark paid', 'Archive order']) {
          expect((await press(text)).message, contains('No button "$text"'));
        }
        expect(pressed, hasLength(2));
      },
    );

    // Dart has one disabled flag for a button, which a renderer sets from
    // `disabled` or `aria-disabled` alike.
    Future<void> failsAndCloses() async {
      final actions = mountActions(disabled: true);
      final outcome = await registry.act([
        AgentStep('Tom Becker', 'press', ['Remove']),
      ]);
      expect(outcome.ok, isFalse);
      expect(outcome.message, contains('"Remove"'));
      expect(outcome.message, contains('disabled'));
      expect(actions.instance.api.isOpen, isFalse);
      expect(actions.clicks, isEmpty);
    }

    test(
      'a press on a disabled button fails, and closes the popup it opened',
      failsAndCloses,
    );

    test(
      'a press on an aria-disabled button fails, and closes the popup it opened',
      failsAndCloses,
    );

    test(
      'a press on a disabled button in a popup the person opened fails, and leaves it open',
      () async {
        final actions = mountActions(disabled: true);
        actions.instance.api.open();
        expect(actions.instance.api.isOpen, isTrue);
        final outcome = await registry.act([
          AgentStep('Tom Becker', 'press', ['Remove']),
        ]);
        expect(outcome.ok, isFalse);
        expect(actions.instance.api.isOpen, isTrue);
        expect(actions.clicks, isEmpty);
      },
    );

    test("a press allow refuses doesn't open the popup", () async {
      final asked = <AgentStep>[];
      final actions = mountActions();
      final outcome = await registry.act(
        [
          AgentStep('Tom Becker', 'press', ['Remove']),
        ],
        allow: (_, step) {
          asked.add(step);
          return false;
        },
      );
      expect(
        outcome.message,
        matches(RegExp(r'^The app refused press on c\d+\.$')),
      );
      expect(
        [for (final step in asked) '${step.action} ${step.arguments}'],
        ['press [Remove]'],
      );
      expect(actions.changes, isEmpty);
      expect(actions.instance.api.isOpen, isFalse);
    });

    test(
      'a press refused once its button shows closes the popup it opened',
      () async {
        final actions = mountActions(confirm: 'Removes Tom from the team');
        final outcome = await registry.act([
          AgentStep('Tom Becker', 'press', ['Remove']),
        ], allow: (control, _) => control.confirm == null);
        expect(
          outcome.message,
          'The person said no to "Removes Tom from the team".',
        );
        expect(actions.changes, [
          (true, ChangeSource.agent),
          (false, ChangeSource.agent),
        ]);
        expect(actions.instance.api.isOpen, isFalse);
        expect(actions.clicks, isEmpty);

        final alone = await registry.act([
          AgentStep('Tom Becker', 'press', ['Remove']),
        ]);
        expect(alone.message, startsWith('Needs a person'));
        expect(actions.instance.api.isOpen, isFalse);
      },
    );

    test(
      'a refused press returns once the dialog it opened has left the page',
      () async {
        // The dialog's content renders when it opens and leaves a frame after
        // it closes. While it's there, its title names the dialog.
        var bound = false;
        final instance = mount(
          dialogPrimitive,
          SdkDialogOptions.declarative(
            id: 'delete',
            onOpenChange: (change) {
              if (change.value) {
                bound = true;
              } else {
                Timer(const Duration(milliseconds: 16), () => bound = false);
              }
            },
          ),
          'Delete project',
        );
        instance.resolveRenderedLabel = null;
        instance.renderedButtons = () => [
          if (bound)
            const AgentButton('Delete forever', confirm: 'Deletes the project'),
        ];
        var approve = false;
        Future<AgentResult> remove() => registry.act([
          AgentStep('Delete project', 'press', ['Delete forever']),
        ], allow: (control, _) => control.confirm == null || approve);
        expect(
          (await remove()).message,
          'The person said no to "Deletes the project".',
        );
        expect(bound, isFalse);
        approve = true;
        expect((await remove()).ok, isTrue);
      },
    );

    test(
      "query and a refused step's message read a closed popup without opening it",
      () async {
        final actions = mountActions();
        final found = registry.query(within: 'Tom Becker');
        expect(found, hasLength(1));
        expect(found.single.items, isEmpty);
        final outcome = await registry.act([check('Tom Becker')]);
        expect(
          outcome.message,
          matches(
            RegExp(
              'press takes the text of a button inside it, and opens it first',
            ),
          ),
        );
        expect(actions.changes, isEmpty);
      },
    );

    test(
      'a click is a press, and so is a value that names a button on a component with only buttons',
      () async {
        final actions = mountActions();
        for (final action in ['click', 'setValue']) {
          final outcome = await registry.act([
            AgentStep('Tom Becker', action, ['Remove']),
          ]);
          expect(outcome.ok, isTrue, reason: outcome.message);
        }
        expect(actions.clicks, hasLength(2));
      },
    );

    test(
      "query on a list whose items show only while it's open leaves it closed and says how act reaches them",
      () {
        // A select whose options render only while it's open, as its
        // trigger binds it.
        final opens = <bool>[];
        // Nothing opens it here, so its options never render.
        final shown = <AgentItem>[];
        final region = registry.attach(
          'select',
          label: 'Region',
          read: () => {'value': null, 'open': shown.isNotEmpty},
          actions: () => {
            'setValue': (args) => false,
            'setOpen': (args) {
              opens.add(args.single == true);
              return true;
            },
          },
          renderedItems: () => shown,
        );
        final [found] = registry.query(within: region.ref);
        expect(found.items, isEmpty);
        expect(
          found.note,
          matches(RegExp("act's setValue takes an item's label")),
        );
        expect(opens, isEmpty);
      },
    );

    test(
      'a press that names a button and no component presses it in the popup that is open',
      () async {
        mountOrders(inert: () => true);
        final pressed = <String>[];
        mountPopover(
          'Edit order',
          buttons: () => [
            for (final text in ['Cancel', 'Apply'])
              AgentButton(text, press: () => pressed.add(text)),
          ],
        );
        final outcome = await registry.act([AgentStep('Apply', 'press')]);
        expect(outcome.ok, isTrue, reason: outcome.message);
        expect(outcome.steps.single.result, 'Pressed "Apply".');
        expect(pressed, ['Apply']);
        final missing = await registry.act([AgentStep('Discard', 'press')]);
        expect(missing.message, contains('No component "Discard"'));
      },
    );

    test(
      'an open popover says its own text beside its buttons, up to a limit',
      () {
        var paragraph = 'Ships in two days.';
        mountPopover(
          'Order details',
          buttons: () => const [AgentButton('Close')],
          text: () => [
            AgentText(paragraph),
            const AgentText('Gift wrap included'),
          ],
        );
        final shown = find('Order details')!;
        expect(shown.text, ['Ships in two days. Gift wrap included']);
        expect(shown.buttons, ['Close']);
        paragraph = 'word ' * 400;
        expect(find('Order details')!.text.first, hasLength(1501));
      },
    );

    test(
      "an open popover's text leaves out what a private field or region inside it says",
      () {
        // What's inside data-agent-secret, or a private field's own text,
        // comes marked secret from the renderer.
        mountPopover(
          'Reset password',
          text: () => const [
            AgentText('Choose a new password.'),
            AgentText('Recovery code 4821', secret: true),
            AgentText('hunter2 is too short', secret: true),
          ],
        );
        mount(
          passwordInputPrimitive,
          const SdkInputOptions.declarative(),
          'New password',
        );
        expect(find('Reset password')!.text, ['Choose a new password.']);
      },
    );

    test(
      'a name the page lacks under an open modal says what is open over it, with its buttons',
      () async {
        mountOrders(inert: () => true);
        mountPopover('Edit order', buttons: () => const [AgentButton('Apply')]);
        final outcome = await registry.act([check('Order 3')]);
        expect(
          outcome.message,
          matches(
            RegExp(
              r'Edit order \(c\d+\) is open over the rest of the page, with '
              r'the buttons Apply: finish it or close it before a step on what '
              r'it covers\.$',
            ),
          ),
        );
      },
    );
  });

  group('agent values', () {
    test(
      "on a long page, act's values keep the fields it touched or changed, then others up to 100, and how many more",
      () async {
        for (var index = 0; index < 150; index++) {
          mountCheckbox('Admin $index');
        }
        final outcome = await registry.act([check('Admin 149')]);
        final fields = {...outcome.values}..remove('more');
        expect(fields, hasLength(100));
        expect(outcome.values['more'], greaterThanOrEqualTo(50));
        expect(fields['${outcome.steps.first.ref} Admin 149'], true);
      },
    );

    test("values keep a field its framework hasn't let go of yet", () async {
      final news = mountCheckbox(
        'Newsletter',
        defaultChecked: CheckState.checked,
      );
      // A framework unbinds a component when it leaves and destroys it a
      // moment later.
      mountCheckbox('Accept the terms', onCheckedChange: (_) => news.dispose());
      final outcome = await registry.act([check('Accept the terms')]);
      expect(
        outcome.values.entries.any(
          (entry) =>
              RegExp(r'^c\d+ Newsletter$').hasMatch(entry.key) &&
              entry.value == true,
        ),
        isTrue,
      );
    });

    test(
      "a field that was never shown isn't in a call's values, on a failed call either",
      () async {
        mountCheckbox('Accept the terms');
        final hidden = [
          for (final attribute in ['hidden', 'aria-hidden'])
            inputPrimitive.create(
              const SdkInputOptions.declarative(defaultValue: 'zq7canary'),
              observer: registry,
              label: 'Promo code $attribute',
            )..surroundingHidden = () => true,
        ];
        final done = await registry.act([check('Accept the terms')]);
        expect(done.ok, isTrue);
        final failed = await registry.act([check('Nowhere')]);
        expect(failed.ok, isFalse);
        // Gone from the page, they aren't remembered either.
        for (final instance in hidden) {
          instance.dispose();
        }
        final after = await registry.act([check('Accept the terms')]);
        expect(
          [
            _dump(done),
            _dump(failed),
            _dump(after),
            for (final c in registry.snapshot()) '${c.label} ${c.state}',
          ].join(' '),
          isNot(matches(RegExp('zq7canary|Promo code'))),
        );
      },
    );
  });

  group('agent shown', () {
    test('shown hides it from the agent while it returns false', () {
      final sizes = PrimitiveDefinition<bool, bool, void, void>(
        name: 'sizes',
        observedKey: 'visible',
        initial: (visible) => visible,
        api: (_) {},
        parts: (_, _) {},
        agentShown: (visible) => visible,
      );
      mount(sizes, false, 'Sizes');
      expect(registry.snapshot().where((c) => !c.offPage), isEmpty);
    });

    test('a toast region is listed only while it holds a toast', () {
      final toaster = Toaster();
      mount(
        toastRegionPrimitive,
        SdkToastRegionOptions(toaster: toaster),
        'Notifications',
      );
      List<String> listed() => [
        for (final c in registry.snapshot()) c.component,
      ];
      expect(listed(), isNot(contains('toast')));
      toaster.show('Saved');
      expect(listed(), contains('toast'));
    });
  });

  group('agent commits', () {
    test(
      'only the component a step names commits, so a private one its callback mounts and changes commits nothing',
      () async {
        final limitCommits = <double?>[];
        PrimitiveInstance<
          SdkNumberInputOptions,
          double?,
          NumberInputApi,
          NumberInputParts
        >?
        limit;
        final commits = <List<double>>[];
        mount(
          sliderPrimitive,
          SdkSliderOptions.declarative(
            defaultValue: const [1],
            onValueCommit: (change) => commits.add(change.value),
            onValueChange: (change) {
              // A private field inside data-agent-secret.
              limit ??= mount(
                numberInputPrimitive,
                SdkNumberInputOptions.declarative(
                  defaultValue: 1,
                  onValueCommit: (value, _) {
                    limitCommits.add(value);
                    throw StateError('Limit 4242 was refused');
                  },
                ),
                'Limit',
                secret: true,
              );
              limit!.api.setValue(change.value.first * 10);
            },
          ),
          'Seats',
        );
        final outcome = await registry.act([
          AgentStep('Seats', 'setValue', [2]),
        ]);
        expect(_dump(outcome), isNot(contains('4242')));
        expect(outcome.ok, isTrue, reason: outcome.message);
        expect(limit!.api.value, 20);
        expect(limitCommits, isEmpty);
        expect(commits, hasLength(1));
      },
    );

    test(
      'a step that fails after it moved the value still commits where it landed',
      () async {
        final commits = <String>[];
        mount(
          sliderPrimitive,
          SdkSliderOptions.declarative(
            defaultValue: const [12],
            onValueCommit: (change) => commits.add(
              '${change.value} ${change.reason.name} '
              '${currentChangeSource.name} ${change.thumb}',
            ),
          ),
          'Seats',
        );
        final outcome = await registry.act([
          AgentStep('Seats', 'setValue', [2.5]),
        ]);
        expect(outcome.message, matches(RegExp(r'took 3, not 2\.5')));
        expect(commits, ['[3.0] imperative agent null']);
      },
    );
  });

  group('agent readings and numbers', () {
    for (final kind in ['progress', 'meter']) {
      test(
        "expect checks a $kind's reading, the value the snapshot shows",
        () async {
          // A reading is a component with state and no actions.
          registry.attach(kind, label: 'Storage', read: () => {'value': 60});
          final held = await registry.act([
            AgentStep('Storage', 'expect', [60]),
          ]);
          expect(held.ok, isTrue, reason: held.message);
          final other = await registry.act([
            AgentStep('Storage', 'expect', [40]),
          ]);
          expect(
            other.message,
            matches(RegExp(r'Storage \(c\d+\) is 60, not 40\.')),
          );
        },
      );
    }

    for (final value in [<String, Object?>{}, true, <Object?>[], double.nan]) {
      test('a single slider refuses $value and changes nothing', () async {
        final changes = <Object?>[];
        final volume = mount(
          sliderPrimitive,
          SdkSliderOptions.declarative(
            defaultValue: const [50],
            onValueChange: changes.add,
          ),
          'Volume',
        );
        final outcome = await registry.act([
          AgentStep('Volume', 'setValue', [value]),
        ]);
        expect(outcome.ok, isFalse);
        expect(
          outcome.message,
          matches(RegExp(r'^setValue on Volume \(c\d+\) takes a number\.$')),
        );
        expect(changes, isEmpty);
        expect(volume.context.state, [50]);
      });
    }
  });
}

/// A value its owner keeps, which a binding reads and writes.
class _Field<T> with ControllerNotifications {
  _Field(this.value);
  T value;
  bool set(T next) {
    value = next;
    notifyListeners();
    return true;
  }
}

/// Everything an outcome says, as text, for what it must never say.
String _dump(AgentResult outcome) => [
  outcome.message,
  for (final step in outcome.steps) ...[
    step.result,
    for (final change in step.changes) '${change.key} ${change.value}',
    ...step.gone,
  ],
  for (final MapEntry(:key, :value) in outcome.values.entries) '$key $value',
].join(' ');
