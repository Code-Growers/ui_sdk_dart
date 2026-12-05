import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream agent.test.ts cases that core APIs express:
/// observed primitives in an [ObservationRegistry] stand in for bound DOM.
void main() {
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  PrimitiveInstance<O, S, A, P> mount<O, S, A, P>(
    PrimitiveDefinition<O, S, A, P> definition,
    O options,
    String label,
  ) {
    final instance = definition.create(
      options,
      observer: registry,
      label: label,
    );
    addTearDown(instance.dispose);
    return instance;
  }

  Future<AgentStatus> act(
    String ref,
    String action, [
    List<Object?>? args,
  ]) async =>
      (await registry.act([AgentStep(ref, action, args ?? const [])])).status;

  // The binding both renderers give a Select view; the typed select primitive
  // exposes no agent items yet (see the parity report).
  SelectController observeSelect(
    String label,
    List<SelectOption> options, {
    bool multiple = false,
    void Function(List<String>)? onChange,
    void Function()? onOpen,
  }) {
    final c = SelectController(
      options,
      multiple: multiple,
      onChange: onChange == null ? null : (change) => onChange(change.value),
      onOpenChange: onOpen == null ? null : (_) => onOpen(),
    );
    final binding = ValueObservationBinding<List<String>>();
    binding.bind(
      registry,
      c,
      items: () => c.formOptions.map((option) => option.agentItem),
      component: 'select',
      dataPreviewLimit: agentDataPreviewLimit,
      extraActions: c.observationActions,
      key: 'value',
      action: 'setValue',
      read: () => c.selectedValues,
      write: c.setValues,
      locked: () => c.disabled || c.readOnly,
      label: label,
    );
    addTearDown(() {
      binding.dispose();
      c.dispose();
    });
    return c;
  }

  ComboboxController observeCombobox(
    String label,
    List<SelectOption> options, {
    bool multiple = false,
  }) {
    final c = ComboboxController(options, multiple: multiple);
    final binding = ValueObservationBinding<Object?>();
    c.bindObservation(binding, registry, label: label);
    addTearDown(() {
      binding.dispose();
      c.dispose();
    });
    return c;
  }

  const regions = [
    SelectOption('fra', 'Frankfurt'),
    SelectOption('sin', 'Singapore'),
  ];

  group('agent', () {
    test(
      'lists the components on the page with their label, state and actions',
      () {
        mount(
          checkboxPrimitive,
          const SdkCheckboxOptions.declarative(),
          'Accept the terms',
        );
        // Made and never observed, like a render a framework threw away.
        final spare = checkboxPrimitive.create(
          const SdkCheckboxOptions.declarative(),
        );
        addTearDown(spare.dispose);
        final screen = registry.snapshot();
        expect(screen, hasLength(1));
        expect(screen.single.component, 'checkbox');
        expect(screen.single.label, 'Accept the terms');
        expect(screen.single.state, {'checked': false});
        expect(screen.single.actions, contains('setChecked'));
        expect(screen.single.actions, isNot(contains('focus')));
      },
    );

    test(
      'a step changes the component, reports the source agent and returns what changed',
      () async {
        final sources = <ChangeSource>[];
        final changes = <ObservedChange>[];
        registry.observe(changes.add);
        mount(
          checkboxPrimitive,
          SdkCheckboxOptions.declarative(
            onCheckedChange: (_) => sources.add(currentChangeSource),
          ),
          'Accept the terms',
        );
        final ref = registry.snapshot().single.ref;
        final result = await registry.act([
          AgentStep(ref, 'setChecked', [true]),
        ]);
        expect(result.status, AgentStatus.completed);
        expect(result.completed, 1);
        expect(sources, [ChangeSource.agent]);
        expect(changes, hasLength(1));
        final change = changes.single;
        expect(
          (change.ref, change.component, change.label, change.key),
          (ref, 'checkbox', 'Accept the terms', 'checked'),
        );
        expect(change.value, true);
        expect(change.source, ChangeSource.agent);
      },
    );

    test(
      'the app can refuse a step in its change callback, since it knows the agent asked',
      () async {
        mount(
          checkboxPrimitive,
          SdkCheckboxOptions.declarative(
            onCheckedChange: (change) {
              if (currentChangeSource == ChangeSource.agent) change.cancel();
            },
          ),
          'Accept the terms',
        );
        final saved = mount(
          checkboxPrimitive,
          const SdkCheckboxOptions.declarative(),
          'Saved',
        );
        final result = await registry.act([
          AgentStep('Accept the terms', 'setChecked', [true]),
          AgentStep('Saved', 'setChecked', [true]),
        ]);
        expect(result.status, AgentStatus.refused);
        expect(result.completed, 0);
        expect(saved.context.state, false);
      },
    );

    test(
      "a step whose value the option's kind doesn't take fails and changes nothing",
      () async {
        final instance = checkboxPrimitive.create(
          const SdkCheckboxOptions.declarative(),
          observer: registry,
          label: 'Accept the terms',
        );
        addTearDown(instance.dispose);
        final before = instance.context.state;
        final outcome = await registry.act([
          AgentStep('Accept the terms', 'setChecked', ['not-a-boolean']),
        ]);
        expect(outcome.status, AgentStatus.invalidArgument);
        expect(
          outcome.message,
          contains('takes true, false or "indeterminate", not "not-a-boolean"'),
        );
        expect(instance.context.state, before);
      },
    );

    test(
      "acts run one at a time, so one can't answer the confirm another waits on",
      () async {
        final answer = Completer<bool>();
        final first = checkboxPrimitive.create(
          const SdkCheckboxOptions.declarative(),
          observer: registry,
          label: 'Accept the terms',
        );
        final second = checkboxPrimitive.create(
          const SdkCheckboxOptions.declarative(),
          observer: registry,
          label: 'Send a weekly digest',
        );
        addTearDown(first.dispose);
        addTearDown(second.dispose);
        final waiting = registry.act([
          AgentStep('Accept the terms', 'setChecked', [true]),
        ], allow: (_, __) => answer.future);
        final next = registry.act([
          AgentStep('Send a weekly digest', 'setChecked', [true]),
        ], allow: (_, __) => true);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(second.context.state, isFalse);
        answer.complete(true);
        expect((await waiting).status, AgentStatus.completed);
        expect((await next).status, AgentStatus.completed);
        expect([first.context.state, second.context.state], [true, true]);
      },
    );

    test(
      'a step on what an open modal covers is refused, with what is open',
      () async {
        var checked = false;
        registry.attach(
          'checkbox',
          label: 'Accept the terms',
          inert: () => true,
          read: () => {'checked': checked},
          actions: () => {
            'setChecked': (args) {
              checked = args.single == true;
              return true;
            },
          },
        );
        final outcome = await registry.act([
          AgentStep('Accept the terms', 'setChecked', [true]),
        ]);
        expect(outcome.status, AgentStatus.covered);
        expect(
          outcome.message,
          matches(
            RegExp(
              r'^Accept the terms \(c\d+\) is behind what is open\. '
              r'Finish that or close it first\.$',
            ),
          ),
        );
        expect(checked, isFalse);
      },
    );

    test('a number option given text takes the number', () async {
      final instance = paginationPrimitive.create(
        const SdkPaginationOptions.declarative(total: 100, pageSize: 10),
        observer: registry,
        label: 'Results',
      );
      addTearDown(instance.dispose);
      await registry.act([
        AgentStep('Results', 'setPage', ['3']),
      ]);
      expect(instance.api.page, 3);
    });

    test(
      'a set whose component unmounts in its change callback takes',
      () async {
        late PrimitiveInstance<Object?, Object?, Object?, Object?> instance;
        instance = checkboxPrimitive.create(
          SdkCheckboxOptions.declarative(
            onCheckedChange: (_) => scheduleMicrotask(() => instance.dispose()),
          ),
          observer: registry,
          label: 'Water the plants',
        );
        expect(
          await act('Water the plants', 'setChecked', [true]),
          AgentStatus.completed,
        );
        await Future<void>.delayed(Duration.zero);
        expect(registry.snapshot().where((c) => !c.offPage), isEmpty);
      },
    );

    test('allow refuses an action before it runs', () async {
      final calls = <(String, String, String?, String, List<Object?>)>[];
      final changes = <bool>[];
      mount(
        checkboxPrimitive,
        SdkCheckboxOptions.declarative(
          onCheckedChange: (change) =>
              changes.add(change.value == CheckState.checked),
        ),
        'Accept the terms',
      );
      final ref = registry.snapshot().single.ref;
      final result = await registry.act(
        [
          AgentStep(ref, 'setChecked', [true]),
        ],
        allow: (control, step) {
          calls.add((
            control.ref,
            control.component,
            control.label,
            step.action,
            step.arguments,
          ));
          return false;
        },
      );
      expect(result.status, AgentStatus.refused);
      expect(calls, hasLength(1));
      final (callRef, kind, label, action, args) = calls.single;
      expect(
        [callRef, kind, label, action],
        [ref, 'checkbox', 'Accept the terms', 'setChecked'],
      );
      expect(args, [true]);
      expect(changes, isEmpty);
    });

    test(
      'a disabled component takes no actions, and a call says what it takes',
      () async {
        mount(
          checkboxPrimitive,
          const SdkCheckboxOptions.declarative(disabled: true),
          'Accept the terms',
        );
        final component = registry.snapshot().single;
        expect(component.actions, isEmpty);
        expect(
          await act(component.ref, 'setChecked', [true]),
          AgentStatus.unavailable,
        );
      },
    );

    test('a component inside a disabled fieldset takes no actions', () async {
      final instance = mount(
        selectPrimitive,
        const SdkSelectOptions.declarative(
          id: 'visibility',
          items: [
            SelectOption('Private', 'Private'),
            SelectOption('Public', 'Public'),
          ],
        ),
        'Visibility',
      );
      instance.context.setFormDisabled(true);
      final component = registry.snapshot().single;
      expect(component.label, 'Visibility');
      expect(component.actions, isEmpty);
      expect(
        await act('Visibility', 'setValue', ['Public']),
        AgentStatus.unavailable,
      );
    });

    for (final (tag, definition) in [
      ('input', inputPrimitive),
      ('textarea', textareaPrimitive),
    ]) {
      test('a $tag inside a disabled fieldset takes no actions', () async {
        final instance = mount(
          definition,
          const SdkInputOptions.declarative(),
          'Note',
        );
        instance.context.setFormDisabled(true);
        final component = registry.snapshot().single;
        expect(component.label, 'Note');
        expect(component.actions, isEmpty);
        expect(
          await act('Note', 'setValue', ['Changed']),
          AgentStatus.unavailable,
        );
        expect(instance.api.value, isNot('Changed'));
      });

      test(
        'a read-only $tag takes no actions, and a required one says so',
        () async {
          final instance = mount(
            definition,
            const SdkInputOptions.declarative(
              defaultValue: 'Kept',
              readOnly: true,
              required: true,
            ),
            'Note',
          );
          expect(registry.snapshot().single.actions, isEmpty);
          expect(
            await act('Note', 'setValue', ['Changed']),
            AgentStatus.unavailable,
          );
          expect(instance.api.value, 'Kept');
        },
      );
    }

    test(
      'a date picker whose input a disabled fieldset disables takes no actions',
      () async {
        final instance = mount(
          datePickerPrimitive,
          SdkDatePickerOptions.declarative(
            id: 'due',
            defaultMonth: DateTime(2026, 11),
          ),
          'Due',
        );
        instance.context.setFormDisabled(true);
        final component = registry.snapshot().single;
        expect(component.component, 'date-picker');
        expect(component.actions, isEmpty);
        expect(
          await act('Due', 'setValue', ['2030-01-02']),
          AgentStatus.unavailable,
        );
      },
    );

    test(
      'a number input at its max still takes actions, though its increment button is disabled',
      () {
        mount(
          numberInputPrimitive,
          const SdkNumberInputOptions.declarative(defaultValue: 10, max: 10),
          'Seats',
        );
        expect(registry.snapshot().single.actions, contains('setValue'));
      },
    );

    test("a password field isn't kept once it leaves the page", () {
      final instance = inputPrimitive.create(
        const SdkInputOptions.declarative(defaultValue: 'hunter2'),
        observer: registry,
        label: 'Password',
        secret: true,
      );
      List<AgentComponent> password() =>
          registry.snapshot().where((c) => c.label == 'Password').toList();
      expect(password(), hasLength(1));
      instance.dispose();
      expect(password(), isEmpty);
    });

    test(
      "an expect step checks a value or its item's label, changes nothing, and stops the call when it differs",
      () async {
        final changes = <List<String>>[];
        final region = observeSelect('Region', regions, onChange: changes.add);
        final result = await registry.act([
          AgentStep('Region', 'setValue', ['Singapore']),
          AgentStep.expect('Region', 'Singapore'),
          AgentStep.expect('Region', ['sin']),
          AgentStep.expect('Region', 'Frankfurt'),
          AgentStep('Region', 'setValue', ['Frankfurt']),
        ]);
        expect(result.status, AgentStatus.refused);
        expect(result.completed, 3);
        expect(region.selectedValues, ['sin']);
        expect(changes, hasLength(1));
      },
    );

    test(
      "setValue refuses an item a select doesn't have, and lists its items",
      () async {
        final changes = <List<String>>[];
        mount(
          selectPrimitive,
          SdkSelectOptions.declarative(
            id: 'region',
            items: regions,
            onValueChange: (change) => changes.add(change.value),
          ),
          'Region',
        );
        expect(await act('Region', 'setValue', ['Tokyo']), AgentStatus.refused);
        expect(changes, isEmpty);
      },
    );

    test(
      "setValue by a label sets that item's own value, not a disabled item's number that reads like it",
      () async {
        final instance = mount(
          selectPrimitive,
          const SdkSelectOptions.declarative(
            id: 'seats',
            items: [
              SelectOption('1', 'One seat'),
              SelectOption('02', 'Two seats'),
              SelectOption('2', 'Two seats, sold out', disabled: true),
            ],
            defaultValue: ['1'],
          ),
          'Seats',
        );
        expect(
          await act('Seats', 'setValue', ['Two seats']),
          AgentStatus.completed,
        );
        expect(instance.context.state, ['02']);
      },
    );

    test(
      'setValue by a label refuses a disabled item of a select with its own keys',
      () async {
        final instance = mount(
          selectPrimitive,
          const SdkSelectOptions.declarative(
            id: 'plan',
            items: [
              SelectOption('plan-1', 'Free'),
              SelectOption('plan-2', 'Pro'),
              SelectOption('plan-3', 'Team', disabled: true),
            ],
            defaultValue: ['plan-1'],
          ),
          'Plan',
        );
        expect(await act('Plan', 'setValue', ['Team']), AgentStatus.refused);
        expect(instance.context.state, ['plan-1']);
        expect(await act('Plan', 'setValue', ['Pro']), AgentStatus.completed);
        expect(instance.context.state, ['plan-2']);
      },
    );

    test(
      "a combobox refuses a value that isn't in its list, unless it allows custom values",
      () async {
        final region = mount(
          comboboxPrimitive,
          const SdkComboboxOptions.declarative(id: 'region', items: regions),
          'Region',
        );
        expect(await act('Region', 'setValue', ['Tokyo']), AgentStatus.refused);
        expect(region.api.controller.selected, isEmpty);

        final city = mount(
          comboboxPrimitive,
          const SdkComboboxOptions.declarative(
            id: 'city',
            items: regions,
            allowCustomValue: true,
          ),
          'City',
        );
        expect(await act('City', 'setValue', ['Tokyo']), AgentStatus.completed);
        expect(city.api.controller.selected, ['Tokyo']);
      },
    );

    test(
      'a combobox or select whose data has no items refuses any value',
      () async {
        final region = mount(
          comboboxPrimitive,
          const SdkComboboxOptions.declarative(id: 'region', items: []),
          'Region',
        );
        final stops = mount(
          comboboxPrimitive,
          const SdkComboboxOptions.declarative(
            id: 'stops',
            items: [],
            multiple: true,
          ),
          'Stops',
        );
        final plan = mount(
          selectPrimitive,
          const SdkSelectOptions.declarative(id: 'plan', items: []),
          'Plan',
        );
        for (final (ref, value) in [
          ('Region', 'Tokyo'),
          ('Stops', ['tok']),
          ('Plan', 'Pro'),
        ]) {
          expect(await act(ref, 'setValue', [value]), AgentStatus.refused);
        }
        expect(region.api.controller.selected, isEmpty);
        expect(stops.api.controller.selected, isEmpty);
        expect(plan.context.state, isEmpty);
      },
    );

    test(
      "setValue takes labels in a list of values, like a multiple combobox's",
      () async {
        final controller = observeCombobox('Watchers', const [
          SelectOption('theo', 'Theo Laurent'),
          SelectOption('ana', 'Ana Ruiz'),
        ], multiple: true);
        expect(
          await act('Watchers', 'setValue', [
            ['Theo Laurent', 'ana'],
          ]),
          AgentStatus.completed,
        );
        expect(controller.selected, ['theo', 'ana']);
      },
    );

    test(
      "setValue takes one value or label for a list, like a multiple combobox's",
      () async {
        final controller = observeCombobox('Watchers', const [
          SelectOption('theo', 'Theo Laurent'),
          SelectOption('ana', 'Ana Ruiz'),
        ], multiple: true);
        for (final (text, value) in [
          ('ana', ['ana']),
          ('Theo Laurent', ['theo']),
        ]) {
          expect(
            await act('Watchers', 'setValue', [text]),
            AgentStatus.completed,
          );
          expect(controller.selected, value);
        }
      },
    );

    test(
      "setValue refuses a disabled item, by its label or its value, as a person can't choose it",
      () async {
        final changes = <List<String>>[];
        mount(
          selectPrimitive,
          SdkSelectOptions.declarative(
            id: 'region',
            items: const [
              SelectOption('fra', 'Frankfurt', disabled: true),
              SelectOption('sin', 'Singapore'),
            ],
            onValueChange: (change) => changes.add(change.value),
          ),
          'Region',
        );
        for (final target in ['Frankfurt', 'fra']) {
          expect(
            await act('Region', 'setValue', [target]),
            AgentStatus.refused,
          );
        }
        expect(changes, isEmpty);
        expect(
          await act('Region', 'setValue', ['Singapore']),
          AgentStatus.completed,
        );
      },
    );

    test(
      'an item enabled after a failed step can be chosen, since disabled items are read anew each step',
      () async {
        SdkSelectOptions options(bool disabled) => SdkSelectOptions.declarative(
          id: 'region',
          items: [
            SelectOption('fra', 'Frankfurt', disabled: disabled),
            const SelectOption('tyo', 'Tokyo'),
          ],
        );
        final instance = mount(selectPrimitive, options(true), 'Region');
        expect(
          await act('Region', 'setValue', ['Nowhere']),
          AgentStatus.refused,
        );
        expect(
          await act('Region', 'setValue', ['Frankfurt']),
          AgentStatus.refused,
        );
        instance.updateOptions(options(false));
        expect(
          await act('Region', 'setValue', ['Frankfurt']),
          AgentStatus.completed,
        );
        expect(instance.context.state, ['fra']);
      },
    );

    test(
      'setValue takes text that matches a disabled suggestion in an autocomplete, as a person can type it',
      () async {
        final instance = mount(
          autocompletePrimitive,
          const SdkAutocompleteOptions.declarative(
            id: 'city',
            items: [
              SelectOption('Berlin', 'Berlin'),
              SelectOption('Cherry', 'Cherry', disabled: true),
            ],
          ),
          'City',
        );
        expect(
          await act('City', 'setValue', ['Cherry']),
          AgentStatus.completed,
        );
        expect(instance.context.state, 'Cherry');
      },
    );

    test(
      'a private field a callback keeps as it is passes a right guess and a wrong one alike',
      () async {
        final instance = inputPrimitive.create(
          SdkInputOptions.declarative(
            defaultValue: '4821',
            onValueChange: (change) => change.cancel(),
          ),
          observer: registry,
          label: 'PIN',
          secret: true,
        );
        addTearDown(instance.dispose);
        final right = await registry.act([
          AgentStep('PIN', 'setValue', ['4821']),
        ]);
        final wrong = await registry.act([
          AgentStep('PIN', 'setValue', ['0000']),
        ]);
        expect(
          (wrong.status, wrong.completed),
          (right.status, right.completed),
        );
        expect(instance.api.value, '4821');
      },
    );

    test('a number field with only a max says so', () async {
      final instance = mount(
        numberInputPrimitive,
        const SdkNumberInputOptions.declarative(defaultValue: 10, max: 10),
        'Seats',
      );
      expect(await act('Seats', 'setValue', [11]), AgentStatus.refused);
      expect(instance.context.state, 10);
    });

    test(
      'a file input takes no text, so a set fails and its value stays as it was',
      () async {
        final changes = <Object?>[];
        final instance = mount(
          fileInputPrimitive,
          SdkFileInputOptions<Object?>.declarative(
            id: 'photo',
            onValueChange: changes.add,
          ),
          'Photo',
        );
        expect(
          await act('Photo', 'setValue', ['photo.png']),
          isNot(AgentStatus.completed),
        );
        expect(instance.api.controller.value, isEmpty);
        expect(changes, isEmpty);
      },
    );

    test(
      'a date picker takes a date without opening its calendar to look for an item',
      () async {
        var opened = 0;
        final instance = mount(
          datePickerPrimitive,
          SdkDatePickerOptions.declarative(
            id: 'start',
            onOpenChange: (change) {
              if (change.value) opened++;
            },
          ),
          'Start date',
        );
        expect(
          await act('Start date', 'setValue', ['2026-12-01']),
          AgentStatus.completed,
        );
        expect(instance.context.state, ['2026-12-01']);
        expect(opened, 0);
      },
    );

    test("a closed select's items come from its data, without opening it", () {
      var opened = 0;
      observeSelect('Region', const [
        SelectOption('fra', 'Frankfurt', group: 'Europe'),
        SelectOption('Tokyo', 'Tokyo'),
      ], onOpen: () => opened++);
      final ref = registry.snapshot().single.ref;
      List<(String, String)> items(String text) => [
        for (final item in registry.query(within: ref, text: text).single.items)
          (item.value, item.label),
      ];
      expect(items(''), [('fra', 'Frankfurt'), ('Tokyo', 'Tokyo')]);
      expect(items('frank'), [('fra', 'Frankfurt')]);
      expect(opened, 0);
    });
  });

  group('agent query', () {
    void mountSelect(String label, List<String> items) => observeSelect(label, [
      for (final item in items) SelectOption(item, item),
    ]);

    test(
      'finds components by the words of their label, and lists with matching items under them',
      () {
        for (final text in ['Save draft', 'Saved replies']) {
          final button = ButtonObservationBinding();
          addTearDown(button.dispose);
          button.bind(
            registry,
            label: text,
            available: () => true,
            press: () => true,
            read: () => const {},
          );
        }
        mountSelect('Timezone', [
          'Europe/Paris',
          'Asia/Tokyo',
          'America/Toronto',
        ]);
        expect(registry.query(text: 'save').map((c) => c.label), [
          'Save draft',
        ]);
        final timezone = registry.query(text: 'to').single;
        expect(timezone.label, 'Timezone');
        expect(timezone.items.map((item) => item.label), [
          'Asia/Tokyo',
          'America/Toronto',
        ]);
      },
    );

    test(
      'kind keeps one kind of component, and a query needs something to look for',
      () {
        final button = ButtonObservationBinding();
        addTearDown(button.dispose);
        button.bind(
          registry,
          label: 'Save',
          available: () => true,
          press: () => true,
          read: () => const {},
        );
        mountSelect('Region', ['Tokyo']);
        final selects = registry.query(component: 'select');
        expect(selects.map((c) => c.label), ['Region']);
        expect(selects.every((c) => c.component == 'select'), isTrue);
      },
    );

    test("a long list's items stop at 50 and say how many more there were", () {
      mountSelect('Country', [for (var i = 1; i <= 70; i++) 'Country $i']);
      final country = registry.query(within: 'Country').single;
      expect(country.items, hasLength(50));
      expect(country.moreItems, 20);
    });

    test('from skips items, so a long list reads past its first 50', () {
      mountSelect('Country', [for (var i = 1; i <= 70; i++) 'Country $i']);
      final next = registry.query(within: 'Country', from: 10).single;
      expect(next.items.first.label, 'Country 11');
      expect(next.items, hasLength(50));
      expect(next.moreItems, 10);
      final last = registry.query(within: 'Country', from: 50).single;
      expect(last.items.map((item) => item.label), [
        for (var i = 51; i <= 70; i++) 'Country $i',
      ]);
      expect(last.moreItems, 0);
      final matched = registry
          .query(within: 'Country', text: 'Country 6', from: 1)
          .single;
      expect(matched.items.map((item) => item.label), [
        for (var i = 60; i <= 69; i++) 'Country $i',
      ]);
    });

    test('from needs within and a count of items to skip', () {
      mountSelect('Country', ['France']);
      expect(
        () => registry.query(text: 'Country', from: 50),
        throwsArgumentError,
      );
      expect(
        () => registry.query(within: 'Country', from: -1),
        throwsArgumentError,
      );
    });

    test(
      'a list with more items than a snapshot lists says how many it has',
      () {
        mountSelect('Timezone', [for (var i = 1; i <= 10; i++) 'Zone $i']);
        mountSelect('Country', [for (var i = 1; i <= 12; i++) 'Country $i']);
        AgentComponent named(String label) =>
            registry.snapshot().firstWhere((c) => c.label == label);
        expect(named('Timezone').items, hasLength(10));
        expect(named('Timezone').moreItems, 0);
        expect(named('Country').items, isEmpty);
        expect(named('Country').moreItems, 12);
        final country = registry.query(within: 'Country').single;
        expect(country.items, hasLength(12));
        expect(country.moreItems, 0);
      },
    );
  });

  test(
    'names a component by whole words of its label, so part of a word matches nothing',
    () async {
      final registry = ObservationRegistry();
      PrimitiveContext<SdkCheckboxOptions, Object> box(String label) {
        final instance = checkboxPrimitive.create(
          const SdkCheckboxOptions.declarative(),
          observer: registry,
          label: label,
        );
        addTearDown(instance.dispose);
        return instance.context;
      }

      box('Username');
      final missed = await registry.act([
        AgentStep('Name', 'setChecked', [true]),
      ]);
      expect(missed.status, AgentStatus.unavailable);
      final display = box('Display name');
      final found = await registry.act([
        AgentStep('name', 'setChecked', [true]),
      ]);
      expect(found.status, AgentStatus.completed);
      expect(display.state, true);
    },
  );
}
