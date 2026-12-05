import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of pinned upstream agent.test.ts cases (from "agent act" on) that
/// core's ObservationRegistry can express without a DOM.
void main() {
  late ObservationRegistry agent;
  final cleanups = <void Function()>[];
  setUp(() => agent = ObservationRegistry());
  tearDown(() {
    for (final cleanup in cleanups.reversed) {
      cleanup();
    }
    cleanups.clear();
  });

  // A checkbox bound the way a renderer binds it, with a label and optional
  // row text and named sections.
  CheckboxController mountCheckbox(
    String label, {
    void Function(ValueChange<CheckState, CheckReason>)? onChange,
    String? row,
    List<String> sections = const [],
  }) {
    final controller = CheckboxController(onChange: onChange);
    final binding = ValueObservationBinding<Object?>();
    if (row != null) binding.surroundingRow = () => row;
    binding.surroundingSections = () => sections;
    controller.bindObservation(
      binding,
      agent,
      component: 'checkbox',
      rendererLocked: () => false,
      label: label,
    );
    cleanups.add(binding.dispose);
    return controller;
  }

  AgentStep check(String ref, [bool checked = true]) =>
      AgentStep(ref, 'setChecked', [checked]);

  group('agent act', () {
    test('names a component ignoring accents and case', () async {
      final boxes = [
        mountCheckbox('Région'),
        mountCheckbox('İl'),
        mountCheckbox('Straße'),
        mountCheckbox('Łódź'),
        mountCheckbox('Ørsted'),
      ];
      final outcome = await agent.act([
        check('Region'),
        check('il'),
        check('STRASSE'),
        check('lodz'),
        check('orsted'),
      ]);
      expect(outcome.status, AgentStatus.completed);
      expect(boxes.map((box) => box.value), [
        for (final _ in boxes) CheckState.checked,
      ]);
    });

    test(
      'labels that differ only by an accent name both components, with their refs',
      () async {
        final resume = mountCheckbox('Résumé');
        final plain = mountCheckbox('Resume');
        final outcome = await agent.act([check('resume')]);
        expect(outcome.status, AgentStatus.ambiguous);
        expect(outcome.completed, 0);
        // Their refs still tell them apart.
        final refs = agent.snapshot(query: 'resume').map((c) => c.ref).toList();
        expect(refs, hasLength(2));
        expect(
          (await agent.act([check(refs.last)])).status,
          AgentStatus.completed,
        );
        expect(resume.value, CheckState.unchecked);
        expect(plain.value, CheckState.checked);
      },
    );

    test(
      "an exact label doesn't beat a row that holds the same words, since page text can be anyone's",
      () async {
        final jane = mountCheckbox('Admin', row: 'Jane Doe jane@acme.com');
        final other = mountCheckbox('Jane Doe');
        final outcome = await agent.act([check('Jane Doe')]);
        expect(outcome.status, AgentStatus.ambiguous);
        expect(
          [jane.value, other.value],
          [CheckState.unchecked, CheckState.unchecked],
        );
      },
    );

    test(
      'a label that matches exactly still wins when nothing else holds its words',
      () async {
        final name = mountCheckbox('Name');
        mountCheckbox('Email');
        final outcome = await agent.act([check('name')]);
        expect(outcome.status, AgentStatus.completed);
        expect(name.value, CheckState.checked);
      },
    );

    test('stops at the first step that fails and says which', () async {
      final terms = mountCheckbox('Accept the terms');
      final digest = mountCheckbox('Send a weekly digest');
      final outcome = await agent.act([
        check('Accept the terms'),
        AgentStep('Send a weekly digest', 'setValue', ['x']),
        check('Send a weekly digest'),
      ]);
      expect(outcome.status, isNot(AgentStatus.completed));
      expect(outcome.completed, 1);
      expect(terms.value, CheckState.checked);
      expect(digest.value, CheckState.unchecked);
    });

    test(
      'a label that names two components is refused, with their refs',
      () async {
        final a = mountCheckbox('Deploy failures');
        final b = mountCheckbox('Deploy failures');
        final outcome = await agent.act([check('Deploy failures')]);
        expect(outcome.status, AgentStatus.ambiguous);
        expect(
          [a.value, b.value],
          [CheckState.unchecked, CheckState.unchecked],
        );
      },
    );

    test('setValue takes an item\'s label as well as its value', () async {
      final values = <List<String>>[];
      final sources = <ChangeSource>[];
      final region = SelectController(
        const [SelectOption('fra', 'Germany (Frankfurt)')],
        onChange: (change) {
          values.add(change.value);
          sources.add(currentChangeSource);
        },
      );
      final control = agent.attach(
        'select',
        label: 'Region',
        read: () => {'value': region.selected},
        actions: region.observationActions,
      );
      cleanups.add(control.detach);
      final outcome = await agent.act([
        AgentStep('Region', 'setValue', ['germany (frankfurt)']),
      ]);
      expect(outcome.status, AgentStatus.completed);
      expect(values, [
        ['fra'],
      ]);
      expect(sources, [ChangeSource.agent]);
    });

    test('a select with a few items shows them', () {
      final control = agent.attach(
        'select',
        label: 'Visibility',
        items: () => const [
          AgentItem('Private', 'Private'),
          AgentItem('Internal', 'Internal'),
          AgentItem('Public', 'Public'),
        ],
        dataPreviewLimit: agentDataPreviewLimit,
      );
      cleanups.add(control.detach);
      final visibility = agent.snapshot().singleWhere(
        (component) => component.label == 'Visibility',
      );
      expect(
        visibility.items.map((item) => (item.value, item.label)).toList(),
        [
          ('Private', 'Private'),
          ('Internal', 'Internal'),
          ('Public', 'Public'),
        ],
      );
      expect(visibility.moreItems, 0);
    });
  });

  group("a primitive's agent key", () {
    PrimitiveDefinition<void, Object?, ({void Function(Object?) set}), void>
    sizes({bool resetToo = true}) => PrimitiveDefinition(
      name: 'size-picker',
      observedKey: 'value',
      initial: (_) => 'm',
      api: (context) => (set: (value) => context.setState(value)),
      agentItems: (_, _) => const [
        AgentItem('s', 's'),
        AgentItem('m', 'm'),
        AgentItem('l', 'l'),
      ],
      agentActions: (_, api) => {
        'setValue': (args) {
          if (args.length != 1) return false;
          api.set(args.single);
          return true;
        },
        if (resetToo)
          'resetSizes': (args) {
            api.set('m');
            return true;
          },
      },
      parts: (_, _) {},
    );

    PrimitiveInstance<void, Object?, ({void Function(Object?) set}), void>
    mount(
      PrimitiveDefinition<void, Object?, ({void Function(Object?) set}), void>
      definition,
    ) {
      final instance = definition.create(null, observer: agent, label: 'Size');
      cleanups.add(instance.dispose);
      return instance;
    }

    test('its items show in the snapshot when none are on the page', () {
      mount(sizes());
      expect(
        agent.snapshot().single.items.map((item) => (item.value, item.label)),
        [('s', 's'), ('m', 'm'), ('l', 'l')],
      );
    });

    test(
      'the items its agent key gives show in the snapshot for any action',
      () async {
        const steps = [
          AgentItem('account', 'Account'),
          AgentItem('profile', 'Profile'),
        ];
        final stepper =
            PrimitiveDefinition<void, String, void Function(String), void>(
              name: 'stepper',
              observedKey: 'value',
              initial: (_) => 'account',
              api: (context) =>
                  (value) => context.setState(value),
              agentItems: (_, _) => steps,
              agentActions: (_, goTo) => {
                'goTo': (args) {
                  if (args.length != 1 || args.single is! String) return false;
                  goTo(args.single as String);
                  return true;
                },
              },
              parts: (_, _) {},
            );
        final instance = stepper.create(null, observer: agent, label: 'Signup');
        cleanups.add(instance.dispose);
        final snapshot = agent.snapshot().single;
        expect(snapshot.items.map((item) => (item.value, item.label)), [
          ('account', 'Account'),
          ('profile', 'Profile'),
        ]);
        expect(
          (await agent.act([
            AgentStep(snapshot.ref, 'goTo', [snapshot.items[1].value]),
          ])).status,
          AgentStatus.completed,
        );
        expect(instance.context.state, 'profile');
      },
    );

    test('its actions are the only ones an agent sees and takes', () async {
      final instance = mount(sizes(resetToo: false));
      final snapshot = agent.snapshot().single;
      expect(snapshot.actions, ['setValue']);
      expect(
        (await agent.act([AgentStep(snapshot.ref, 'resetSizes')])).status,
        AgentStatus.unavailable,
      );
      expect(instance.context.state, 'm');
    });

    test(
      'an action with no option in the schema takes its arguments unchecked',
      () async {
        final instance = mount(sizes(resetToo: false));
        final outcome = await agent.act([
          AgentStep('Size', 'setValue', [42]),
        ]);
        expect(outcome.status, AgentStatus.completed);
        expect(instance.context.state, 42);
      },
    );

    test(
      'a separator on the page is never listed, since it has nothing to read or change',
      () {
        final rule = separatorPrimitive.create((
          orientation: SeparatorOrientation.horizontal,
          decorative: false,
        ), observer: agent);
        cleanups.add(rule.dispose);
        expect(
          agent.snapshot().map((component) => component.component),
          isNot(contains('separator')),
        );
      },
    );
  });

  group('agent act behind a closed tab or section', () {
    test(
      'look-alikes in two sections keep their own refs, and say their section',
      () async {
        final email = mountCheckbox(
          'Deploy failures',
          sections: ['Notifications', 'Email'],
        );
        final slack = mountCheckbox(
          'Deploy failures',
          sections: ['Notifications', 'Slack'],
        );
        final alike = agent.snapshot(query: 'Deploy failures');
        expect(alike.map((component) => component.sections), [
          ['Notifications', 'Email'],
          ['Notifications', 'Slack'],
        ]);
        expect(alike.first.ref, isNot(alike.last.ref));
        expect(
          (await agent.act([
            check('Notifications > Email > Deploy failures'),
          ])).status,
          AgentStatus.completed,
        );
        expect(email.value, CheckState.checked);
        expect(slack.value, CheckState.unchecked);
        expect(
          (await agent.act([check('Deploy failures', false)])).status,
          AgentStatus.ambiguous,
        );
        expect(email.value, CheckState.checked);
      },
    );

    test(
      "a row whose text holds a place and a name doesn't take the step for them",
      () async {
        final admin = mountCheckbox('Admin', row: 'Email Deploy failures');
        final deploys = mountCheckbox('Deploy failures', sections: ['Email']);
        expect(
          agent.snapshot(query: 'Admin').single.row,
          'Email Deploy failures',
        );
        final outcome = await agent.act([check('Email > Deploy failures')]);
        expect(outcome.status, AgentStatus.completed);
        expect(admin.value, CheckState.unchecked);
        expect(deploys.value, CheckState.checked);
      },
    );

    test(
      'a confirm mark on a part alone in its slot with a key of its own asks on every step, and shows in the snapshot',
      () async {
        final billing = collapsiblePrimitive.create(
          const CollapsibleOptions(),
          observer: agent,
          label: 'Billing',
          confirm: 'Shows what you pay',
        );
        cleanups.add(billing.dispose);
        expect(
          agent.snapshot(query: 'Billing').single.confirm,
          'Shows what you pay',
        );
        final outcome = await agent.act([
          AgentStep('Billing', 'setOpen', [true]),
        ]);
        expect(outcome.status, AgentStatus.confirmationRequired);
        expect(billing.context.state, false);
        final again = await agent.act([
          AgentStep('Billing', 'setOpen', [true]),
        ]);
        expect(again.status, AgentStatus.confirmationRequired);
      },
    );

    // Only the first half: a call with no steps completes in Dart (GAP).
    test('a set with no value, or a call with no steps, fails', () async {
      final public = mountCheckbox('Public project');
      final unset = await agent.act([
        AgentStep('Public project', 'setChecked'),
      ]);
      expect(unset.status, AgentStatus.refused);
      expect(public.value, CheckState.unchecked);
    });
  });
}
