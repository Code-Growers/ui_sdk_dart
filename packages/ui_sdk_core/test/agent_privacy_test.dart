import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A region around a component, whose marks can come and go.
class _Region with ObservationPlacement {}

void main() {
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  Future<AgentResult> act(String ref, String action, [List<Object?>? args]) =>
      registry.act([AgentStep(ref, action, args ?? const [])]);
  String page() => [
    for (final entry in registry.snapshot())
      [entry.component, entry.label, entry.state, entry.closed].join(' '),
  ].join('\n');

  PrimitiveInstance<
    SdkCheckboxOptions,
    Object,
    CheckApi<CheckState>,
    CheckboxParts
  >
  box(CheckboxGroupApi group, String value, {bool parent = false}) {
    final box = checkboxPrimitive.create(
      SdkCheckboxOptions.declarative(
        group: group,
        value: value,
        parent: parent,
      ),
      observer: registry,
      label: 'Label $value',
    );
    addTearDown(box.dispose);
    return box;
  }

  group('members keep the privacy of their group', () {
    for (final mark in ['mark', 'controller']) {
      test('checkboxes, by its $mark', () async {
        final group = checkboxGroupPrimitive.create(
          SdkCheckboxGroupOptions(
            controller: CheckboxGroupController(
              const [CheckboxChoice('a', 'A'), CheckboxChoice('b', 'B')],
              initial: ['a'],
              secret: mark == 'controller',
            ),
          ),
          observer: registry,
          label: 'Health',
          secret: mark == 'mark',
        );
        addTearDown(group.dispose);
        final a = box(group.api, 'a');
        final [parent, member] = registry.snapshot();
        expect(parent.state['value'], '[redacted]');
        expect(parent.items, isEmpty);
        expect(member.label, isNull);
        expect(member.state, {'value': '[redacted]'});
        final result = await act(member.ref, 'setChecked', [false]);
        expect(result.status, isNot(AgentStatus.completed));
        expect(a.api.checked, CheckState.checked);
      });
    }

    test('checkboxes and toggles of a group that is off limits', () async {
      final checks = checkboxGroupPrimitive.create(
        const SdkCheckboxGroupOptions.declarative(defaultValue: ['a']),
        observer: registry,
        label: 'Checks',
        offLimits: true,
      );
      final toggles = toggleGroupPrimitive.create(
        const ToggleGroupOptions.declarative(defaultValue: ['a']),
        observer: registry,
        label: 'Toggles',
        offLimits: true,
      );
      addTearDown(checks.dispose);
      addTearDown(toggles.dispose);
      final check = box(checks.api, 'a');
      final toggle = togglePrimitive.create(
        ToggleOptions(group: toggles.api, value: 'a'),
        observer: registry,
        label: 'Label a',
      );
      addTearDown(toggle.dispose);
      expect(registry.snapshot(), isEmpty);
      final result = await act('Label a', 'setChecked', [false]);
      expect(result.status, AgentStatus.unavailable);
      await act('Label a', 'setPressed', [false]);
      expect(check.api.checked, CheckState.checked);
      expect(toggle.api.isPressed, isTrue);

      // Without the mark they are listed as before.
      checks.setObserver(registry, label: 'Checks');
      toggles.setObserver(registry, label: 'Toggles');
      expect(registry.snapshot().map((entry) => entry.label), [
        'Label a',
        'Label a',
        'Checks',
        'Toggles',
      ]);
    });

    test('a toggle group carries its privacy into a toolbar', () {
      expect(
        ToggleGroupController(const [
          ToggleItem('a', 'A'),
        ], secret: true).asToolbarGroup('Mode').secret,
        isTrue,
      );
      expect(
        ToggleGroupController(const [
          ToggleItem('a', 'A'),
        ]).asToolbarGroup('Mode').secret,
        isFalse,
      );
    });
  });

  group('a private group never says what it held', () {
    for (final owner in ['takes it', 'vetoes it', 'controls it']) {
      for (final kind in [
        'toggles',
        'checkboxes',
        'headless toggles',
        'headless checkboxes',
      ]) {
        test('$kind, when its owner $owner', () async {
          final binding = ValueObservationBinding<List<String>>();
          addTearDown(binding.dispose);
          final controlled = owner == 'controls it';
          void veto(ValueChange<List<String>, Object?> change) {
            if (owner == 'vetoes it') change.cancel();
          }

          if (kind.endsWith('toggles')) {
            final group = ToggleGroupController(
              const [ToggleItem('a', 'A'), ToggleItem('b', 'B')],
              secret: true,
              controlled: controlled,
              onChange: veto,
            );
            group.sync(['a']);
            if (kind == 'toggles') {
              group.bindObservation(binding, registry, label: 'Group');
            } else {
              final view = toggleGroupPrimitive.create(
                ToggleGroupOptions(controller: group),
                observer: registry,
                label: 'Group',
              );
              addTearDown(view.dispose);
            }
          } else {
            final group = CheckboxGroupController(
              const [CheckboxChoice('a', 'A'), CheckboxChoice('b', 'B')],
              initial: ['a'],
              secret: true,
              controlled: controlled,
              onChange: veto,
            );
            if (kind == 'checkboxes') {
              group.bindObservation(binding, registry, label: 'Group');
            } else {
              final view = checkboxGroupPrimitive.create(
                SdkCheckboxGroupOptions(controller: group),
                observer: registry,
                label: 'Group',
              );
              addTearDown(view.dispose);
            }
          }
          final answers = <String>{};
          for (final guess in ['a', 'b']) {
            final result = await act('Group', 'setValue', [
              [guess],
            ]);
            answers.add(
              '${result.status} ${result.message} '
              '${[for (final step in result.steps) step.changes.length]} '
              '${result.values}',
            );
          }
          expect(answers, hasLength(1));
          expect(answers.single, contains('completed'));
          final unknown = await act('Group', 'setValue', [
            ['c'],
          ]);
          expect(unknown.status, AgentStatus.refused);
        });
      }
    }

    test('one with a locked checkbox can not be replaced', () async {
      final view = checkboxGroupPrimitive.create(
        SdkCheckboxGroupOptions(
          controller: CheckboxGroupController(const [
            CheckboxChoice('a', 'A', disabled: true),
            CheckboxChoice('b', 'B'),
          ], secret: true),
        ),
        observer: registry,
        label: 'Group',
      );
      addTearDown(view.dispose);
      for (final guess in [
        ['b'],
        ['a', 'b'],
      ]) {
        final result = await act('Group', 'setValue', [guess]);
        expect(result.status, AgentStatus.refused);
      }
      expect(view.api.value, isEmpty);
    });
  });

  test('an agent leaves checkboxes it may not see as they are', () async {
    final view = checkboxGroupPrimitive.create(
      const SdkCheckboxGroupOptions.declarative(),
      observer: registry,
      label: 'Group',
    );
    addTearDown(view.dispose);
    final all = box(view.api, 'all', parent: true);
    for (final value in ['a', 'b', 'c', 'd']) {
      box(view.api, value).setObserver(
        registry,
        label: 'Label $value',
        offLimits: value == 'b',
        secret: value == 'd',
      );
    }
    // The page disables this one on its own.
    view.api.renderedDisabled = () => ['c'];
    var result = await act('Group', 'setAll', [true]);
    expect(result.status, AgentStatus.completed);
    expect(view.api.value, ['a']);
    result = await act('Group', 'setValue', [
      ['a', 'b'],
    ]);
    expect(result.status, AgentStatus.refused);
    expect(view.api.value, ['a']);
    await act('Label all', 'setChecked', [false]);
    await act('Label all', 'setChecked', [true]);
    expect(view.api.value, ['a']);
    // A person's press still reaches all of them.
    expect(all.api.press(), isTrue);
    expect(view.api.value, ['a', 'b', 'c', 'd']);
  });

  test('the buttons of a private component are not listed or pressed', () {
    final region = _Region();
    var private = true, pressed = 0;
    region.surroundingSecret = () => private;
    registry.attach(
      'dialog',
      label: 'Result',
      placement: region,
      resolveSecret: region.isInSecretScope,
      read: () => {'open': true},
      actions: () => {'setOpen': (args) => true, 'press': (args) => true},
      buttons: () => [AgentButton('Positive for X', press: () => pressed++)],
    );
    expect(registry.snapshot().single.buttons, isEmpty);
    return act('Result', 'press', ['Positive for X']).then((result) async {
      expect(result.status, isNot(AgentStatus.completed));
      expect('${result.message}', isNot(contains('Positive')));
      expect(pressed, 0);
      private = false;
      expect(registry.snapshot().single.buttons, isNotEmpty);
    });
  });

  group('a private set of places', () {
    late AccordionController accordion;
    late TabsController tabs;
    setUp(() {
      accordion = AccordionController(['a', 'b'], initial: ['a']);
      tabs = TabsController(['one', 'two'], initial: 'one');
      final sections = ValueObservationBinding<List<String>>()
        ..surroundingSecret = (() => true);
      final views = ValueObservationBinding<String?>()
        ..surroundingSecret = (() => true);
      addTearDown(sections.dispose);
      addTearDown(views.dispose);
      accordion.bindObservation(
        sections,
        registry,
        label: 'Findings',
        locked: () => false,
        choices: () => const [
          AgentItem('a', 'Asthma'),
          AgentItem('b', 'Burnout', disabled: true),
        ],
      );
      tabs.bindObservation(
        views,
        registry,
        label: 'Diagnoses',
        items: () => const [AgentItem('one', 'Flu'), AgentItem('two', 'Cold')],
      );
    });

    test('is not named among the closed places', () async {
      expect(page(), isNot(contains('Burnout')));
      expect(page(), isNot(contains('Cold')));
      expect(registry.snapshot().map((entry) => entry.ref), hasLength(2));
      final closed = await registry.queryClosed();
      expect(
        '${closed.components.map((entry) => entry.label)}',
        isNot(contains('Cold')),
      );
    });

    test('stays as it is while an agent looks for something', () async {
      final asked = <Object?>[];
      tabs.addListener(() => asked.add(tabs.selected));
      final result = await act('Nowhere', 'press');
      expect(result.status, isNot(AgentStatus.completed));
      expect('${result.message}', isNot(contains('Cold')));
      expect(asked, isEmpty);
      await act('Cold', 'press');
      await act('Diagnoses', 'press', ['Cold']);
      expect(tabs.selected, 'one');
    });

    test('refuses a disabled item without its name', () async {
      final disabled = await act('Findings', 'open', ['b']);
      final unknown = await act('Findings', 'open', ['z']);
      expect(disabled.status, AgentStatus.refused);
      expect(unknown.status, disabled.status);
      expect(disabled.message, unknown.message);
    });
  });

  group('what an agent may not see any more is not kept', () {
    late InputController input;
    late InputObservationBinding binding;
    late bool secret, offLimits;
    setUp(() {
      secret = offLimits = false;
      input = InputController(initial: 'before');
      binding = InputObservationBinding()
        ..surroundingSecret = (() => secret)
        ..surroundingOffLimits = (() => offLimits)
        ..bind(registry, input, component: 'input', label: 'Name');
      addTearDown(binding.dispose);
      expect(page(), contains('before'));
    });

    test('a field that leaves keeps its value while nobody marks it', () {
      binding.dispose();
      expect(registry.snapshot().single.offPage, isTrue);
      expect(page(), contains('before'));
    });

    test('typed after the mark', () {
      secret = true;
      input.setValue('private');
      secret = false;
      binding.dispose();
      expect(page(), isNot(contains('private')));
    });

    test('a mark that came before it left', () {
      secret = true;
      binding.dispose();
      expect(page(), isNot(contains('before')));
    });

    test('off limits, also in the values of a call', () async {
      expect(registry.snapshot(), hasLength(1));
      registry.attach(
        'button',
        label: 'Hide',
        actions: () => {
          'press': (args) {
            input.setValue('private');
            return offLimits = true;
          },
        },
      );
      final result = await act('Hide', 'press');
      expect(result.status, AgentStatus.completed);
      expect('${result.values}', isNot(contains('private')));
      expect('${result.values}', isNot(contains('before')));
      offLimits = false;
      binding.dispose();
      expect(page(), isNot(contains('private')));
    });

    for (final mark in ['secret', 'off limits']) {
      test('a primitive marked $mark while it is mounted', () {
        final field = inputPrimitive.create(
          const SdkInputOptions.declarative(defaultValue: 'clear text'),
          observer: registry,
          label: 'Field',
        );
        addTearDown(field.dispose);
        expect(page(), contains('clear text'));
        field.setObserver(
          registry,
          label: 'Field',
          secret: mark == 'secret',
          offLimits: mark == 'off limits',
        );
        expect(page(), isNot(contains('clear text')));
        field.dispose();
        expect(page(), isNot(contains('clear text')));
      });
    }

    for (final looked in [true, false]) {
      final when = looked ? 'an agent looked' : 'nobody looked';
      late List<ObservedChange> events;
      setUp(() => events = []);
      void look() {
        if (looked) registry.snapshot();
      }

      void expectKept(ObservedChange Function() change) {
        look();
        registry.subscribe(events.add);
        final first = change();
        expect(first.previous, '[redacted]');
        expect(first.redacted, isTrue);
      }

      for (final mark in ['secret', 'off limits']) {
        test('the first change after $mark goes, when $when', () {
          final field = InputController(initial: 'private');
          final number = NumberInputController(initial: 41);
          var marked = true;
          final binding = InputObservationBinding();
          addTearDown(binding.dispose);
          final around = mark == 'secret';
          binding
            ..surroundingSecret = (() => around && marked)
            ..surroundingOffLimits = (() => !around && marked)
            ..bind(registry, field, component: 'input', label: 'Around');
          final value = ValueObservationBinding<double?>()
            ..surroundingSecret = (() => around && marked)
            ..surroundingOffLimits = (() => !around && marked);
          void bindNumber(String label) => value.bind(
            registry,
            number,
            component: 'number-input',
            key: 'value',
            read: () => number.value,
            write: (_) => false,
            locked: () => false,
            label: label,
          );
          addTearDown(value.dispose);
          bindNumber('Number');
          look();
          marked = false;
          // A new label attaches the control again.
          bindNumber('Amount');
          registry.subscribe(events.add);
          field.setValue('public');
          number.setValue(42);
          expect(events.map((event) => event.previous), [
            '[redacted]',
            '[redacted]',
          ]);
          expect(events.map((event) => event.value), ['public', 42]);
          field.setValue('later');
          expect(events.last.previous, 'public');
          expect(events.last.redacted, isFalse);
        });
      }

      test('an input bound as secret, when $when', () {
        final field = InputController(initial: 'private');
        final binding = InputObservationBinding()
          ..bind(registry, field, component: 'input', secret: true);
        addTearDown(binding.dispose);
        expectKept(() {
          binding.bind(registry, field, component: 'input');
          field.setValue('public');
          return events.single;
        });
        field.setValue('later');
        expect(events.last.previous, 'public');
      });

      test('a primitive that was off limits, when $when', () {
        final field = inputPrimitive.create(
          const SdkInputOptions.declarative(value: 'private'),
          observer: registry,
          label: 'Field',
          offLimits: true,
        );
        addTearDown(field.dispose);
        expectKept(() {
          field.setObserver(registry, label: 'Field');
          field.updateOptions(
            const SdkInputOptions.declarative(value: 'public'),
          );
          return events.single;
        });
      });
    }

    test('the app hears what changes off limits, and an agent does not', () {
      final app = <ObservedChange>[];
      final agent = <ObservedChange>[];
      registry.observe(app.add);
      registry.subscribe(agent.add);
      offLimits = true;
      input.setValue('private');
      expect(app.single.previous, 'before');
      expect(app.single.value, 'private');
      expect(app.single.redacted, isFalse);
      expect(agent, isEmpty);
    });

    test('a value held while private stays so as the mark goes', () {
      final field = inputPrimitive.create(
        const SdkInputOptions.declarative(value: 'private'),
        observer: registry,
        label: 'Field',
        secret: true,
      );
      addTearDown(field.dispose);
      final events = <ObservedChange>[];
      registry.subscribe(events.add);
      field.setObserver(registry, label: 'Field');
      field.updateOptions(const SdkInputOptions.declarative(value: 'public'));
      expect(events.single.previous, '[redacted]');
      expect(events.single.value, 'public');
      expect(events.single.redacted, isTrue);
      field.updateOptions(const SdkInputOptions.declarative(value: 'later'));
      expect(events.last.previous, 'public');
      expect(events.last.redacted, isFalse);
    });
  });

  test('a password stays private in every field that holds it', () async {
    final password = PasswordController(initial: 'hunter2', visible: true);
    final plain = inputPrimitive.create(
      SdkInputOptions(controller: password),
      observer: registry,
      label: 'Password',
    );
    addTearDown(plain.dispose);
    expect(page(), isNot(contains('hunter2')));

    // A renderer notes it while the field hides what is typed.
    final input = InputController(initial: 'hunter3');
    final binding = InputObservationBinding()
      ..bind(registry, input, component: 'input', label: 'Other');
    addTearDown(binding.dispose);
    expect(page(), contains('hunter3'));
    input.notePassword();
    expect(page(), isNot(contains('hunter3')));
  });

  for (final kind in ['tabs', 'radio-group']) {
    test('$kind leave out items an agent may not see', () async {
      final marks = {'two': 'Drops two'};
      late String? Function() read;
      late bool Function(String) set;
      final api = switch (kind) {
        'tabs' => () {
          final view = tabsPrimitive.create(
            const SdkTabsOptions.declarative(defaultValue: 'one'),
            observer: registry,
            label: 'Choice',
          );
          addTearDown(view.dispose);
          for (final value in ['one', 'two', 'three']) {
            view.mountPart('tab').update(const {}, {'value': value}, const {});
          }
          view.api.bindItemPrivacy(
            marks.containsKey,
            confirm: (value) => marks[value],
          );
          read = () => view.api.value;
          set = view.api.setValue;
          return view;
        }(),
        _ => () {
          final view = radioGroupPrimitive.create(
            const SdkRadioGroupOptions.declarative(defaultValue: 'one'),
            observer: registry,
            label: 'Choice',
          );
          addTearDown(view.dispose);
          for (final value in ['one', 'two', 'three']) {
            view.mountPart('root').update(const {}, {'value': value}, const {});
          }
          view.api.bindItemPrivacy(
            marks.containsKey,
            confirm: (value) => marks[value],
          );
          read = () => view.api.value;
          set = view.api.setValue;
          return view;
        }(),
      };
      expect(api, isNotNull);
      await Future<void>.delayed(Duration.zero);
      expect(registry.snapshot().first.items.map((item) => item.value), [
        'one',
        'three',
      ]);
      var result = await act('Choice', 'setValue', ['two']);
      expect(result.status, AgentStatus.refused);
      expect(read(), 'one');
      result = await act('Choice', 'setValue', ['three']);
      expect(result.status, AgentStatus.completed);
      // Taking out one it doesn't list still needs a person.
      expect(set('two'), isTrue);
      result = await act('Choice', 'setValue', ['one']);
      expect(result.status, AgentStatus.confirmationRequired);
      expect(read(), 'two');
    });

    test("$kind let the app undo a person's change to such an item", () async {
      const items = ['one', 'two'];
      final (:read, :set, :dispose) = switch (kind) {
        'tabs' => () {
          final view = tabsPrimitive.create(
            const SdkTabsOptions.declarative(defaultValue: 'one'),
            observer: registry,
            label: 'Choice',
          );
          for (final value in items) {
            view.mountPart('tab').update(const {}, {'value': value}, const {});
          }
          view.api.bindItemPrivacy((value) => value == 'two');
          return (
            read: () => view.api.value,
            set: view.api.setValue,
            dispose: view.dispose,
          );
        }(),
        _ => () {
          final view = radioGroupPrimitive.create(
            const SdkRadioGroupOptions.declarative(defaultValue: 'one'),
            observer: registry,
            label: 'Choice',
          );
          for (final value in items) {
            view.mountPart('root').update(const {}, {'value': value}, const {});
          }
          view.api.bindItemPrivacy((value) => value == 'two');
          return (
            read: () => view.api.value,
            set: view.api.setValue,
            dispose: view.dispose,
          );
        }(),
      };
      addTearDown(dispose);
      await Future<void>.delayed(Duration.zero);
      expect(set('two'), isTrue);
      final history = SdkHistory(registry);
      addTearDown(history.dispose);
      expect(withChangeSource(ChangeSource.mouse, () => set('one')), isTrue);
      expect(
        withChangeSource(ChangeSource.agent, () => history.seek(0)),
        isFalse,
      );
      expect(read(), 'one');
      expect(history.seek(0), isTrue);
      expect(read(), 'two');
    });
  }

  test("a checkbox group lets the app undo a hidden item's change", () async {
    final view = checkboxGroupPrimitive.create(
      const SdkCheckboxGroupOptions.declarative(),
      observer: registry,
      label: 'Choice',
    );
    addTearDown(view.dispose);
    for (final value in ['one', 'two']) {
      final box = checkboxPrimitive.create(
        SdkCheckboxOptions.declarative(group: view.api, value: value),
        offLimits: value == 'two',
      );
      addTearDown(box.dispose);
    }
    await Future<void>.delayed(Duration.zero);
    final history = SdkHistory(registry);
    addTearDown(history.dispose);
    expect(
      withChangeSource(ChangeSource.mouse, () => view.api.setValue(['two'])),
      isTrue,
    );
    expect(
      withChangeSource(ChangeSource.agent, () => history.seek(0)),
      isFalse,
    );
    expect(view.api.value, ['two']);
    expect(history.seek(0), isTrue);
    expect(view.api.value, isEmpty);
  });
}
