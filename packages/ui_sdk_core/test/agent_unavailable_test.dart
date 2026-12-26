import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// What a person can't use now takes nothing from an agent either, and says
/// why. The app's own code still changes it.
void main() {
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  PrimitiveInstance<O, S, A, P> mount<O, S, A, P>(
    PrimitiveDefinition<O, S, A, P> definition,
    O options, [
    String label = 'It',
  ]) {
    final instance = definition.create(
      options,
      observer: registry,
      label: label,
    );
    addTearDown(instance.dispose);
    return instance;
  }

  Future<AgentResult> act(
    String action, [
    List<Object?> args = const [],
    String ref = 'It',
  ]) => registry.act([AgentStep(ref, action, args)]);

  Future<void> refuses(
    String action,
    List<Object?> args,
    String why, {
    AgentStatus status = AgentStatus.unavailable,
  }) async {
    final result = await act(action, args);
    expect(result.status, status, reason: result.message);
    expect(result.message, contains(why));
  }

  const set = 'the field set around it is disabled';
  const items = [SelectOption('a', 'A'), SelectOption('b', 'B')];

  group('a disabled field set locks', () {
    test('a calendar, and the app still sets it', () async {
      final controller = CalendarController(initialMonth: DateTime(2026, 3));
      final it = mount(
        calendarPrimitive,
        SdkCalendarOptions(controller: controller),
      );
      it.context.setFormDisabled(true);
      expect(registry.snapshot().single.actions, isEmpty);
      await refuses('setValue', ['2026-03-04'], set);
      expect(controller.value, isEmpty);
      expect(controller.press(DateTime(2026, 3, 5)), isTrue);
      it.context.setFormDisabled(false);
      expect((await act('setValue', ['2026-03-04'])).ok, isTrue);
    });

    test('a tree, also for a person', () async {
      final it = mount(
        treePrimitive,
        SdkTreeOptions.declarative(
          id: 'files',
          checkable: true,
          items: [
            TreeItem('src', 'src', children: [TreeItem('a', 'a')]),
          ],
        ),
      );
      it.context.setFormDisabled(true);
      await refuses('setExpanded', [
        ['src'],
      ], set);
      final item = it.parts.item.resolve('src');
      expect(item.disabled, isTrue);
      item.press();
      it.parts.checkbox.resolve('src').press();
      expect(it.api.controller.expanded, isEmpty);
      expect(it.api.controller.checked, isEmpty);
    });

    test('a menu without a trigger of its own, and a menubar', () async {
      final chosen = <String>[];
      final menu = mount(
        menuPrimitive,
        SdkMenuOptions.declarative(
          id: 'edit',
          items: const [MenuEntry('copy', 'Copy')],
          onAction: chosen.add,
        ),
      );
      menu.context.setFormDisabled(true);
      await refuses('select', ['copy'], set, status: AgentStatus.refused);
      await refuses('setOpen', [true], set, status: AgentStatus.refused);
      expect(chosen, isEmpty);
      expect(menu.api.setOpen(true), isTrue);

      final bar = mount(
        menubarPrimitive,
        SdkMenubarOptions.declarative(
          id: 'bar',
          label: 'Bar',
          entries: [
            MenubarEntry(
              'file',
              'File',
              SdkMenuController(const [MenuEntry('new', 'New')]),
            ),
          ],
        ),
        'Bar',
      );
      bar.context.setFormDisabled(true);
      expect(
        registry.snapshot().firstWhere((c) => c.label == 'Bar').actions,
        isEmpty,
      );
    });

    test('a select and a combobox, and the app still sets them', () async {
      final select = mount(
        selectPrimitive,
        const SdkSelectOptions.declarative(id: 's', items: items),
        'Select',
      );
      final combobox = mount(
        comboboxPrimitive,
        const SdkComboboxOptions.declarative(id: 'c', items: items),
        'Combobox',
      );
      final history = SdkHistory(registry);
      addTearDown(history.dispose);
      for (final (label, context, setValue, state) in [
        (
          'Select',
          select.context,
          select.api.setValue,
          () => select.context.state,
        ),
        (
          'Combobox',
          combobox.context,
          combobox.api.setValue,
          () => combobox.context.state,
        ),
      ]) {
        withChangeSource(ChangeSource.mouse, () => setValue(['a']));
        context.setFormDisabled(true);
        final result = await act('setValue', ['b'], label);
        expect(result.status, AgentStatus.unavailable);
        expect(state(), ['a']);
        withChangeSource(ChangeSource.agent, () {
          expect(history.seek(0), isFalse);
          expect(state(), ['a'], reason: "an agent can't undo it");
        });
        // The app takes back a person's change, and sets its own.
        expect(history.undoSource(ChangeSource.mouse), isEmpty);
        expect(state(), isEmpty);
        expect(setValue(['b']), isTrue);
        expect(state(), ['b']);
      }
    });

    test('a date picker, whose app still opens it', () async {
      final it = mount(
        datePickerPrimitive,
        const SdkDatePickerOptions.declarative(id: 'due'),
      );
      it.context.setFormDisabled(true);
      await refuses('setOpen', [true], set);
      expect(it.api.setOpen(true), isTrue);
    });
  });

  test(
    "the app's own handler still changes them when an agent's step runs it",
    () async {
      final select = mount(
        selectPrimitive,
        const SdkSelectOptions.declarative(id: 's', items: items),
        'Select',
      );
      final combobox = mount(
        comboboxPrimitive,
        const SdkComboboxOptions.declarative(id: 'c', items: items),
        'Combobox',
      );
      final autocomplete = mount(
        autocompletePrimitive,
        const SdkAutocompleteOptions.declarative(id: 'a', items: items),
        'Autocomplete',
      );
      final color = mount(
        colorPickerPrimitive,
        const SdkColorPickerOptions.declarative(id: 'p'),
        'Color',
      );
      final date = mount(
        dateInputPrimitive,
        const SdkDateInputOptions.declarative(id: 'd'),
        'Date',
      );
      final picker = mount(
        datePickerPrimitive,
        const SdkDatePickerOptions.declarative(id: 'due'),
        'Picker',
      );
      final crop = ImageCropperController(width: 40, height: 40);
      final cropper = mount(
        imageCropperPrimitive,
        SdkImageCropperOptions(id: 'i', controller: crop),
        'Cropper',
      );
      final token = mount(
        tokenInputPrimitive,
        const SdkTokenInputOptions.declarative(id: 't'),
        'Token',
      );
      for (final context in [
        select.context,
        combobox.context,
        autocomplete.context,
        color.context,
        date.context,
        picker.context,
        cropper.context,
        token.context,
      ]) {
        context.setFormDisabled(true);
      }
      final toggles = ToggleGroupController(const [ToggleItem('b', 'Bold')]);
      final tools = toggles.asToolbarGroup('Format');
      ToolbarController([
        ToolbarGroup(tools.label, tools.children, disabled: true),
      ]);
      final group = mount(
        toggleGroupPrimitive,
        ToggleGroupOptions(controller: toggles),
        'Toggles',
      );

      final full = crop.crop!;
      final done = <String, bool>{};
      mount(
        buttonPrimitive,
        SdkButtonOptions(
          action: () {
            done['select'] = select.api.setValue(['a']);
            done['combobox'] = combobox.api.setValue(['a']);
            done['autocomplete'] = autocomplete.api.setValue('a');
            done['color'] = color.api.setValue('#ff0000');
            done['date'] = date.api.setValue('2026-03-04');
            done['picker'] = picker.api.setOpen(true);
            done['crop'] = cropper.api.setCrop((
              x: 0,
              y: 0,
              width: 5,
              height: 5,
              rotation: 0,
              flipX: false,
              flipY: false,
            ));
            done['crop reset'] = cropper.api.reset();
            done['toggles'] = group.api.setValue(['b']);
            done['toggle off'] = group.api.toggle('b');
            done['toggle on'] = toggles.press('b');
          },
        ),
        'Use defaults',
      );
      for (final (label, action, value) in [
        ('Select', 'setValue', ['b']),
        ('Combobox', 'setValue', ['b']),
        ('Autocomplete', 'setValue', 'b'),
        ('Color', 'setValue', '#00ff00'),
        ('Date', 'setValue', '2026-03-05'),
        ('Picker', 'setOpen', true),
        ('Cropper', 'reset', null),
        ('Token', 'setValue', 'x'),
        ('Toggles', 'setValue', ['b']),
      ]) {
        final result = await act(action, [?value], label);
        expect(result.status, AgentStatus.unavailable, reason: label);
      }
      expect((await act('press', const [], 'Use defaults')).ok, isTrue);
      expect(done, hasLength(11));
      expect([
        for (final MapEntry(:key, :value) in done.entries)
          if (!value) key,
      ], isEmpty);
      expect(select.context.state, ['a']);
      expect(combobox.context.state, ['a']);
      expect(date.context.state, '2026-03-04');
      expect(crop.crop, full);
      expect(toggles.value, ['b']);
    },
  );

  group('a popup goes by its trigger', () {
    const why = 'its trigger is disabled';

    test('dialog', () async {
      final it = mount(
        dialogPrimitive,
        const SdkDialogOptions.declarative(id: 'settings'),
      );
      it.parts.trigger.resolve(
        const DialogTriggerProps(id: 't', disabled: true),
      );
      await refuses('setOpen', [true], why);
      expect(it.api.isOpen, isFalse);
      unawaited(it.api.open());
      expect(it.api.isOpen, isTrue, reason: 'the app opens it');
      expect((await act('setOpen', [false])).ok, isTrue);
      it.parts.trigger.resolve(const DialogTriggerProps(id: 't'));
      expect((await act('setOpen', [true])).ok, isTrue);
    });

    test('popover', () async {
      final it = mount(
        popoverPrimitive,
        const SdkPopoverOptions.declarative(id: 'more'),
      );
      it.parts.trigger.resolve(const PopoverTriggerProps('t', disabled: true));
      await refuses('setOpen', [true], why);
      it.parts.trigger.resolve(const PopoverTriggerProps('t'));
      expect((await act('setOpen', [true])).ok, isTrue);
    });

    test('menu, whose entries wait too', () async {
      final chosen = <String>[];
      final it = mount(
        menuPrimitive,
        SdkMenuOptions.declarative(
          id: 'edit',
          items: const [MenuEntry('copy', 'Copy')],
          onAction: chosen.add,
        ),
      );
      it.parts.trigger.resolve(const MenuTriggerProps('t', disabled: true));
      await refuses('setOpen', [true], why, status: AgentStatus.refused);
      await refuses('select', ['copy'], why, status: AgentStatus.refused);
      expect(chosen, isEmpty);
      it.parts.trigger.resolve(const MenuTriggerProps('t'));
      expect((await act('select', ['copy'])).ok, isTrue);
      expect(chosen, ['copy']);
    });

    test('each mounted part on its own, by what it shows last', () async {
      final it = mount(
        dialogPrimitive,
        const SdkDialogOptions.declarative(id: 'settings'),
      );
      // A builder reads its trigger as the part builds.
      void build(MountedPrimitivePart part, bool disabled, [Object? payload]) {
        part.update(const {}, const {}, const {});
        it.parts.trigger.resolve(
          DialogTriggerProps(payload: payload, disabled: disabled),
        );
      }

      final a = it.mountPart('trigger'), b = it.mountPart('trigger');
      build(a, false);
      build(b, true);
      await pumpEventQueue();
      expect((await act('setOpen', [true])).ok, isTrue, reason: 'a opens it');
      it.api.close();
      // Each build can bring a new payload object.
      build(a, false, Object());
      build(a, true, Object());
      await pumpEventQueue();
      await refuses('setOpen', [true], why);
      build(b, false, Object());
      await pumpEventQueue();
      expect((await act('setOpen', [true])).ok, isTrue);
      it.api.close();
      b.dispose();
      await pumpEventQueue();
      await refuses('setOpen', [true], why);
      a.dispose();
      await pumpEventQueue();
      expect((await act('setOpen', [true])).ok, isTrue, reason: 'no trigger');
    });

    test('a part whose state is read before it mounts', () async {
      final it = mount(
        dialogPrimitive,
        const SdkDialogOptions.declarative(id: 'settings'),
      );
      it.parts.trigger.resolve(const DialogTriggerProps(disabled: true));
      it.mountPart('trigger').update(const {}, const {}, const {});
      await pumpEventQueue();
      await refuses('setOpen', [true], why);
    });

    test('a detached trigger that registers with the controller', () async {
      final controller = DialogController<void, void>();
      final binding = ValueObservationBinding<bool>();
      addTearDown(binding.dispose);
      var enabled = false;
      controller.registerTrigger(Object(), enabled: () => enabled);
      controller.bindObservation(
        binding,
        registry,
        label: 'It',
        disabled: () => false,
      );
      await refuses('setOpen', [true], why);
      enabled = true;
      expect((await act('setOpen', [true])).ok, isTrue);
    });
  });

  test('a control says that it is disabled or read-only itself', () async {
    const why = "It's disabled or read-only.";
    Future<void> check<O, S, A, P>(
      PrimitiveDefinition<O, S, A, P> definition,
      O options,
      String action,
      Object value,
    ) async {
      registry = ObservationRegistry();
      mount(definition, options);
      await refuses(action, [value], why);
    }

    await check(
      carouselPrimitive,
      const SdkCarouselOptions.declarative(id: 'c', disabled: true),
      'setPage',
      1,
    );
    await check(
      otpInputPrimitive,
      const SdkOtpInputOptions.declarative(readOnly: true),
      'setValue',
      '1',
    );
    await check(
      tokenInputPrimitive,
      const SdkTokenInputOptions.declarative(id: 't', readOnly: true),
      'setValue',
      'x',
    );
    await check(
      popoverPrimitive,
      const SdkPopoverOptions.declarative(id: 'p', disabled: true),
      'setOpen',
      true,
    );
  });

  test('an agent dismisses a toast that a person can dismiss', () async {
    final toaster = Toaster();
    final it = mount(
      toastRegionPrimitive,
      SdkToastRegionOptions(toaster: toaster, maxVisible: 2),
    );
    it.api.attach();
    toaster
      ..show('Waiting', id: 'waiting', persistent: true)
      ..show('Fixed', id: 'fixed', dismissible: false, persistent: true)
      ..show('Free', id: 'free', persistent: true);
    await refuses(
      'dismiss',
      ['fixed'],
      "can't dismiss the toast fixed",
      status: AgentStatus.refused,
    );
    final hidden = [
      for (final id in ['waiting', 'free'])
        if (!it.api.region.visible.any((toast) => toast.id == id)) id,
    ].single;
    await refuses(
      'dismiss',
      [hidden],
      'shows no toast $hidden',
      status: AgentStatus.refused,
    );
    final shown = hidden == 'free' ? 'waiting' : 'free';
    expect((await act('dismiss', [shown])).ok, isTrue);
    expect(toaster.entry('fixed'), isNotNull);
    toaster.dismiss('fixed');
    expect(toaster.entry('fixed'), isNull);
  });

  test('suggestions wait while nobody can write in their editor', () async {
    final editor = TokenInputController();
    var locked = true;
    final release = editor.bindLocked(() => locked);
    final chosen = <String>[];
    final it = mount(
      triggerMenuPrimitive,
      SdkTriggerMenuOptions.declarative(
        id: 'mention',
        editor: editor,
        triggers: const [TriggerDefinition('@', items: items)],
        onSelect: (selection) => chosen.add(selection.item.value),
      ),
    );
    editor.insert([const TokenText('@')]);
    await pumpEventQueue();
    expect(it.api.controller.open, isTrue);
    expect((await act('choose', ['A'])).ok, isFalse);
    expect(it.api.controller.choose('a'), isFalse, reason: 'nor a person');
    expect(chosen, isEmpty);
    locked = false;
    expect((await act('choose', ['A'])).ok, isTrue);
    expect(chosen, ['a']);
    release();
  });

  test('a toggle group is locked by a disabled group of its toolbar', () {
    final toggles = ToggleGroupController(const [ToggleItem('b', 'Bold')]);
    final group = toggles.asToolbarGroup('Format');
    final toolbar = ToolbarController([
      ToolbarGroup(group.label, group.children, disabled: true),
    ]);
    expect(ToolbarController.disables(toggles), isTrue);
    toolbar.replaceParts([group]);
    expect(ToolbarController.disables(toggles), isFalse);
    final it = mount(
      toolbarPrimitive,
      SdkToolbarOptions(controller: toolbar, disabled: true),
    );
    expect(ToolbarController.disables(toggles), isTrue);
    it.dispose();
    expect(ToolbarController.disables(toggles), isFalse);
  });

  test('only mounted toolbars lock a toggle group', () {
    final toggles = ToggleGroupController(const [ToggleItem('b', 'Bold')]);
    final group = toggles.asToolbarGroup('Format');
    // The app replaced this one, which still holds the toggles.
    final old = ToolbarController([group]);
    expect(ToolbarController.disables(toggles), isFalse);
    final toolbar = ToolbarController([group], disabled: true);
    expect(old.items, isNotEmpty);
    expect(ToolbarController.disables(toggles), isTrue, reason: 'none shows');
    final it = mount(toolbarPrimitive, SdkToolbarOptions(controller: toolbar));
    expect(ToolbarController.disables(toggles), isTrue);
    it.updateOptions(SdkToolbarOptions(controller: old));
    expect(ToolbarController.disables(toggles), isFalse);
    it.updateOptions(SdkToolbarOptions(controller: toolbar));
    expect(ToolbarController.disables(toggles), isTrue);
  });

  test("an app's error text stays with the developer", () async {
    registry.attach(
      'button',
      label: 'Save',
      actions: () => {'press': (_) => throw StateError('card 4111')},
    );
    final printed = <String>[], errors = <(Object, StackTrace)>[];
    final result = await runZoned(
      () =>
          AgentToolRegistration(
            registry,
            onError: (error, stack) => errors.add((error, stack)),
          ).call('act', {
            'steps': [
              {'ref': 'Save', 'action': 'press'},
            ],
          }),
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => printed.add(line),
      ),
    );
    expect('$result', isNot(contains('4111')));
    expect('$result', contains('The app failed'));
    expect(printed.join(), contains('card 4111'));
    expect(errors.single.$1.toString(), contains('card 4111'));
    expect(errors.single.$2.toString(), isNotEmpty);
  });

  test("an error of the app's error callback stays with it too", () async {
    registry.attach(
      'button',
      label: 'Save',
      actions: () => {'press': (_) => throw StateError('card 4111')},
    );
    final uncaught = <Object>[];
    Object? result;
    await runZonedGuarded(
      () async {
        result =
            await AgentToolDispatcher(
              registry,
              onError: (error, _) => throw StateError('no log for $error'),
            ).call('act', {
              'steps': [
                {'ref': 'Save', 'action': 'press'},
              ],
            });
      },
      (error, _) => uncaught.add(error),
      zoneSpecification: ZoneSpecification(print: (_, _, _, _) {}),
    );
    expect('$result', contains('The app failed'));
    expect('$result', isNot(contains('4111')));
    expect(uncaught.single.toString(), contains('no log'));
  });

  test('an agent undoes only what it can change now', () {
    var checked = true;
    String? why = 'the field set around it is disabled';
    final history = SdkHistory(registry);
    addTearDown(history.dispose);
    final control = registry.attach(
      'checkbox',
      label: 'Admin',
      read: () => {'checked': checked},
      unavailable: () => why,
      actions: () => {'setChecked': (args) => true},
      restore: (_, _, value) {
        checked = value! as bool;
        return true;
      },
    );
    addTearDown(control.detach);
    withChangeSource(
      ChangeSource.agent,
      () => control.change('checked', false, true, 'press'),
    );
    expect(
      withChangeSource(ChangeSource.agent, () => history.seek(0)),
      isFalse,
    );
    expect(checked, isTrue);
    expect(history.seek(0), isTrue, reason: 'the app can');
    expect(checked, isFalse);
  });

  group("an agent's undo needs what its own step needs", () {
    void agentCannot(SdkHistory history, Object? Function() read) {
      final now = read();
      withChangeSource(ChangeSource.agent, () {
        expect(history.seek(0), isFalse);
        expect(history.undoSource(ChangeSource.agent), hasLength(1));
      });
      expect(read(), now);
    }

    SdkHistory track() {
      final history = SdkHistory(registry);
      addTearDown(history.dispose);
      registry.snapshot();
      return history;
    }

    test('an enabled tree, and the app undoes a disabled one', () async {
      SdkTreeOptions options({bool disabled = false}) =>
          SdkTreeOptions.declarative(
            id: 'files',
            disabled: disabled,
            items: [TreeItem('a', 'a'), TreeItem('b', 'b')],
          );
      final it = mount(treePrimitive, options());
      final history = track();
      expect((await act('setValue', ['a'])).ok, isTrue);
      it.updateOptions(options(disabled: true));
      expect((await act('setValue', ['b'])).ok, isFalse);
      agentCannot(history, () => it.context.state);
      expect(history.seek(0), isTrue);
      expect(it.context.state, isEmpty);
    });

    test('an item that is enabled', () async {
      SdkSelectOptions options({bool disabled = false}) =>
          SdkSelectOptions.declarative(
            id: 'letters',
            defaultValue: const ['a'],
            items: [
              SelectOption('a', 'A', disabled: disabled),
              const SelectOption('b', 'B'),
            ],
          );
      final it = mount(selectPrimitive, options());
      final history = track();
      expect((await act('setValue', ['b'])).ok, isTrue);
      it.updateOptions(options(disabled: true));
      expect((await act('setValue', ['a'])).ok, isFalse);
      agentCannot(history, () => it.context.state);
    });

    test('disabled items that keep their state', () async {
      Future<void> check<O, A, P>(
        PrimitiveDefinition<O, List<String>, A, P> definition,
        O Function(bool off) options,
        List<String> next, [
        String? slot,
      ]) async {
        registry = ObservationRegistry();
        final it = mount(definition, options(false));
        final part = slot == null ? null : it.mountPart(slot);
        void build(bool off) =>
            part?.update(const {}, {'value': 'a', 'disabled': off}, const {});
        build(false);
        final history = track();
        expect((await act('setValue', [next])).ok, isTrue);
        final before = history.entries.single.previous;
        it.updateOptions(options(true));
        build(true);
        expect((await act('setValue', [before])).ok, isFalse);
        agentCannot(history, () => it.context.state);
        expect(history.undoSource(ChangeSource.agent), isEmpty);
      }

      await check(
        treePrimitive,
        (off) => SdkTreeOptions.declarative(
          id: 'files',
          items: [TreeItem('a', 'a', disabled: off)],
        ),
        ['a'],
      );
      await check(
        accordionPrimitive,
        (_) => const AccordionOptions.declarative(),
        ['a'],
        'item',
      );
      final day = DateTime.utc(2030);
      await check(
        datePickerPrimitive,
        (off) => SdkDatePickerOptions.declarative(
          id: 'day',
          defaultValue: [day],
          unavailable: (date) => off && date == day,
        ),
        ['2030-01-02'],
      );
    });

    test('no modal over a text field', () async {
      var covered = false;
      final it = mount(inputPrimitive, const SdkInputOptions.declarative());
      it.surroundingInert = () => covered;
      final history = track();
      expect((await act('setValue', ['x'])).ok, isTrue);
      covered = true;
      expect((await act('setValue', ['y'])).ok, isFalse);
      agentCannot(history, () => it.context.state);
      covered = false;
      expect(
        withChangeSource(
          ChangeSource.agent,
          () => history.undoSource(ChangeSource.agent),
        ),
        isEmpty,
      );
    });

    test('a dialog that asks can close first', () async {
      var covered = false;
      final it = mount(inputPrimitive, const SdkInputOptions.declarative());
      it.surroundingInert = () => covered;
      final history = SdkHistory(
        registry,
        allow: (_, _) {
          covered = true;
          Timer(const Duration(milliseconds: 30), () => covered = false);
          return true;
        },
      );
      addTearDown(history.dispose);
      registry.snapshot();
      expect((await act('setValue', ['x'])).ok, isTrue);
      expect(
        await withChangeSource(
          ChangeSource.agent,
          () => history.undoSourceAsync(ChangeSource.agent),
        ),
        isEmpty,
      );
      expect(it.context.state, isEmpty);
    });
  });

  test('a change is undone while the mark on its control follows it', () async {
    final it = mount(checkboxPrimitive, const SdkCheckboxOptions.declarative());
    final history = SdkHistory(registry);
    addTearDown(history.dispose);
    registry.snapshot();
    for (final source in [ChangeSource.mouse, ChangeSource.agent]) {
      withChangeSource(source, () => it.api.setChecked(CheckState.checked));
      it.setObserver(registry, label: 'It', confirm: 'Turn it off?');
      registry.snapshot();
      expect(history.undoSource(source), isEmpty);
      expect(it.context.state, isFalse);
      it.setObserver(registry, label: 'It');
      registry.snapshot();
    }
  });

  test('a look is one pass for all the rows a renderer reads', () {
    final passes = <Object?>[];
    for (var i = 0; i < 3; i++) {
      registry.attach(
        'button',
        label: 'Open',
        resolveRow: () {
          passes.add(ObservationRegistry.pass);
          return 'Row $i';
        },
      );
    }
    registry.snapshot();
    expect(passes, hasLength(greaterThan(2)));
    expect(passes.toSet(), hasLength(1));
    expect(passes.first, isNotNull);
    expect(ObservationRegistry.pass, isNull);
  });
}
