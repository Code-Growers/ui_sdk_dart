import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

typedef Switch =
    PrimitiveInstance<SdkSwitchOptions, Object, CheckApi<bool>, SwitchParts>;

/// What an agent's step can't do though the app's own code can, and what a
/// step, an undo or a stage does when the page changes under it.
void main() {
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  Future<AgentResult> act(
    String action, [
    List<Object?> args = const [],
    String ref = 'It',
  ]) => registry.act([AgentStep(ref, action, args)], allow: (_, _) => true);

  PrimitiveInstance<O, S, A, P> mount<O, S, A, P>(
    PrimitiveDefinition<O, S, A, P> definition,
    O options, {
    Object? Function()? record,
    String label = 'It',
  }) {
    final instance = definition.create(options);
    if (record != null) instance.surroundingRecord = record;
    instance.setObserver(registry, label: label);
    return instance;
  }

  void select(
    SelectController c,
    ValueObservationBinding<List<String>> binding,
    String label,
  ) => binding.bind(
    registry,
    c,
    component: 'select',
    key: 'value',
    action: 'setValue',
    label: label,
    items: () => c.formOptions.map((option) => option.agentItem),
    read: () => c.selectedValues,
    write: c.setValues,
    locked: () => false,
  );

  group('closing a dialog', () {
    /// A dialog the renderers observe, like SdkDialog.
    void observe(
      DialogController<Object?, Object?> c, [
      String label = 'It',
      bool Function()? triggerInReach,
    ]) => c.bindObservation(
      ValueObservationBinding<bool>(),
      registry,
      label: label,
      disabled: () => false,
      triggerInReach: triggerInReach,
    );

    Future<void> stays(
      DialogController<Object?, Object?> c,
      String why, [
      String ref = 'It',
    ]) async {
      var asked = 0;
      final result = await registry.act(
        [
          AgentStep(ref, 'setOpen', [false]),
        ],
        allow: (_, _) {
          asked++;
          return true;
        },
      );
      expect(result.status, AgentStatus.refused);
      expect(result.message, contains(why));
      expect((c.isOpen, asked), (true, 0));
    }

    test('is refused when a person cannot dismiss it, and the app still '
        'closes it', () async {
      final c = SdkDialogController(dismissible: false, initialOpen: true);
      observe(c);
      await stays(c, "a person can't dismiss it");
      expect(c.close(), isTrue);

      final headless = SdkDialogController(
        dismissible: false,
        initialOpen: true,
      );
      final it = mount(
        dialogPrimitive,
        SdkDialogOptions(id: 'd', controller: headless),
        label: 'Headless',
      );
      await stays(headless, "a person can't dismiss it", 'Headless');
      expect(it.api.close(), isTrue);
    });

    test('is refused while its action runs', () async {
      final c = SdkDialogController(initialOpen: true);
      observe(c);
      final done = Completer<void>();
      final closing = c.pressClose(action: () => done.future);
      await stays(c, 'its action is running');
      done.complete();
      expect(await closing, isTrue);
      c.open();
      expect((await act('setOpen', [false])).ok, isTrue);
      expect(c.isOpen, isFalse);
    });

    test('is refused while what is open inside it has to stay', () async {
      final outer = SdkDialogController(initialOpen: true);
      final inner = SdkDialogController(dismissible: false, initialOpen: true)
        ..bindParent(outer);
      observe(outer);
      observe(inner, 'Inside');
      await stays(outer, "a person can't dismiss it");
      expect(inner.isOpen, isTrue);
      inner.close();
      expect((await act('setOpen', [false])).ok, isTrue);
    });

    test('works when a trigger in reach closes it', () async {
      final c = SdkDialogController(dismissible: false, initialOpen: true)
        ..syncTriggerPresentation(modal: false);
      var enabled = false;
      c.registerTrigger('trigger', enabled: () => enabled);
      observe(c);
      await stays(c, "a person can't dismiss it");
      enabled = true;
      expect((await act('setOpen', [false])).ok, isTrue);

      final popover = SdkPopoverController(
        dismissible: false,
        initialOpen: true,
      );
      var inReach = false;
      observe(popover, 'Popover', () => inReach);
      await stays(popover, "a person can't dismiss it", 'Popover');
      inReach = true;
      expect((await act('setOpen', [false], 'Popover')).ok, isTrue);
    });

    test('is checked again after the question', () async {
      final c = SdkDialogController(initialOpen: true);
      final binding = ValueObservationBinding<bool>()
        ..surroundingConfirm = () => 'Close?';
      c.bindObservation(binding, registry, label: 'It', disabled: () => false);
      final done = Completer<void>();
      final result = await registry.act(
        [
          AgentStep('It', 'setOpen', [false]),
        ],
        allow: (_, _) {
          unawaited(c.pressClose(action: () => done.future));
          return true;
        },
      );
      expect((result.status, c.isOpen), (AgentStatus.refused, true));
      done.complete();
    });
  });

  group('a cancelled call', () {
    test('runs no step that waited for the marks of its items', () async {
      final c = SelectController(const [SelectOption('a', 'A')]);
      final reading = Completer<void>(), cancel = Completer<void>();
      final binding = ValueObservationBinding<List<String>>()
        ..readItemMarks = (values) async {
          cancel.complete();
          await reading.future;
          return (items: const <AgentItem>[], unread: const <String>{});
        };
      select(c, binding, 'It');
      final run = registry.act([
        AgentStep('It', 'setValue', ['a']),
      ], cancel: cancel.future);
      await pumpEventQueue();
      reading.complete();
      final result = await run;
      expect((result.status, result.completed), (AgentStatus.cancelled, 0));
      expect(c.selected, isNull);
    });

    test('runs no step behind a place that was still opening', () async {
      var open = false, on = false;
      final cancel = Completer<void>();
      registry.attach(
        'collapsible',
        label: 'More',
        read: () => {'open': open},
        places: () => open
            ? null
            : AgentPlaces.disclosure(
                isOpen: () => open,
                setOpen: (next) {
                  if (open = next) {
                    cancel.complete();
                    registry.attach(
                      'switch',
                      label: 'It',
                      read: () => {'checked': on},
                      actions: () => {
                        'setChecked': (args) => on = args.single as bool,
                      },
                    );
                  }
                  return true;
                },
              ),
        actions: () => const {},
      );
      final result = await registry.act([
        AgentStep('It', 'setChecked', [true]),
      ], cancel: cancel.future);
      expect((result.status, result.completed), (AgentStatus.cancelled, 0));
      expect(on, isFalse);
    });

    test('presses nothing in a popup that was still opening', () async {
      var open = false, pressed = 0;
      final cancel = Completer<void>();
      registry.attach(
        'popover',
        label: 'It',
        read: () => {'open': open},
        buttons: () => [if (open) AgentButton('Send', press: () => pressed++)],
        actions: () => {
          'setOpen': (args) {
            open = args.single as bool;
            if (open) cancel.complete();
            return true;
          },
        },
      );
      final result = await registry.act([
        AgentStep('It', 'press', ['Send']),
      ], cancel: cancel.future);
      expect(result.status, AgentStatus.cancelled);
      expect((open, pressed), (false, 0));
    });

    test('reports a step that already ran as done', () async {
      final cancel = Completer<void>();
      final c = SwitchController(onChange: (_) => cancel.complete());
      c.bindObservation(
        ValueObservationBinding<Object?>(),
        registry,
        label: 'It',
        component: 'switch',
        rendererLocked: () => false,
      );
      final result = await registry.act([
        AgentStep('It', 'setChecked', [true]),
        AgentStep('It', 'setChecked', [false]),
      ], cancel: cancel.future);
      expect((result.status, result.completed), (AgentStatus.cancelled, 1));
      expect(c.value, isTrue);
    });
  });

  group('an undo', () {
    late SdkHistory history;
    setUp(() => history = SdkHistory(registry));
    tearDown(() => history.dispose());

    SelectController names() => SelectController(const [
      SelectOption('a', 'A'),
      SelectOption('b', 'B'),
      SelectOption('c', 'C'),
    ])..setValues(['b']);

    test('leaves a control that took the name of another alone', () async {
      final first = names(), second = names();
      final binding = ValueObservationBinding<List<String>>();
      select(first, binding, 'It');
      await act('setValue', ['a']);
      final ref = registry.snapshot().single.ref;
      binding.dispose();
      await pumpEventQueue();
      second.setValues(['a']);
      select(second, binding, 'It');
      expect(registry.snapshot().single.ref, ref);
      expect(history.undoSource(ChangeSource.agent), hasLength(1));
      expect(second.selected, 'a');

      // The first comes back, under a name of its own.
      final back = ValueObservationBinding<List<String>>();
      select(first, back, 'It');
      expect(history.undoSource(ChangeSource.agent), isEmpty);
      expect((first.selected, second.selected), ('b', 'a'));
    });

    test('works after the control got another label', () async {
      final c = names();
      final binding = ValueObservationBinding<List<String>>();
      select(c, binding, 'It');
      await act('setValue', ['a']);
      select(c, binding, 'Renamed');
      registry.snapshot();
      expect(history.undoSource(ChangeSource.agent), isEmpty);
      expect(c.selected, 'b');

      final headless = mount(
        switchPrimitive,
        const SdkSwitchOptions.declarative(),
        label: 'Switch',
      );
      await act('setChecked', [true], 'Switch');
      headless.setObserver(registry, label: 'Other', confirm: 'Sure?');
      registry.snapshot();
      expect(history.undoSource(ChangeSource.agent), isEmpty);
      expect(headless.context.state, isFalse);
    });

    test('works after a remount with the same record only', () async {
      Switch show(Object? record, {bool on = false}) => mount(
        switchPrimitive,
        SdkSwitchOptions.declarative(defaultChecked: on),
        record: () => record,
      );
      final ada = show('ada');
      await act('setChecked', [true]);
      ada.dispose();
      await pumpEventQueue();
      final grace = show('grace', on: true);
      registry.snapshot();
      expect(history.undoSource(ChangeSource.agent), hasLength(1));
      expect(grace.context.state, isTrue);
      grace.dispose();
      await pumpEventQueue();
      final again = show('ada', on: true);
      expect(history.undoSource(ChangeSource.agent), isEmpty);
      expect(again.context.state, isFalse);
    });

    test('takes a turn to another record for no edit', () async {
      Object? record = 'ada';
      final it = mount(
        switchPrimitive,
        const SdkSwitchOptions.declarative(checked: false),
        record: () => record,
      );
      registry.snapshot();
      record = 'grace';
      it.updateOptions(const SdkSwitchOptions.declarative(checked: true));
      expect(history.entries, isEmpty);
      it.updateOptions(const SdkSwitchOptions.declarative(checked: false));
      expect(history.entries, hasLength(1));
    });

    test('of a stage leaves another control alone too', () async {
      final first = names(), second = names()..setValues(['a']);
      final binding = ValueObservationBinding<List<String>>();
      select(first, binding, 'It');
      final stage = await stageChanges(registry, [
        const StagedChange('It', ['a']),
      ]);
      binding.dispose();
      await pumpEventQueue();
      select(second, binding, 'It');
      registry.snapshot();
      expect(await stage.revert(), hasLength(1));
      expect(second.selected, 'a');
    });
  });

  group('a stage', () {
    test('presses no button', () async {
      var pressed = 0;
      registry.attach(
        'menu',
        label: 'It',
        buttons: () => [AgentButton('Send', press: () => pressed++)],
        read: () => {'value': ''},
      );
      final stage = await stageChanges(registry, [
        const StagedChange('It', 'Send'),
      ]);
      expect(pressed, 0);
      expect(stage.applied, isEmpty);
    });

    test('restores a number the control moved to its step', () async {
      final c = SliderController(initial: [20], step: 10);
      ValueObservationBinding<List<double>>().bind(
        registry,
        c,
        component: 'slider',
        key: 'value',
        action: 'setValue',
        label: 'It',
        read: () => c.values,
        write: c.setValues,
        locked: () => false,
      );
      final stage = await stageChanges(registry, [
        const StagedChange('It', [37]),
      ]);
      expect(c.values, [40]);
      expect(stage.applied.single.value, [40]);
      expect(await stage.revert(), isEmpty);
      expect(c.values, [20]);
    });
  });

  test('a change its owner makes later in the step is the agent\'s', () async {
    final history = SdkHistory(registry);
    addTearDown(history.dispose);
    late Switch it;
    SdkSwitchOptions options(bool on) => SdkSwitchOptions.declarative(
      checked: on,
      // Like a renderer's next frame, outside the step's zone.
      onCheckedChange: (change) => Zone.root.run(
        () => Timer(
          const Duration(milliseconds: 5),
          () => it.updateOptions(options(change.value)),
        ),
      ),
    );
    it = mount(switchPrimitive, options(false));
    expect((await act('setChecked', [true])).ok, isTrue);
    expect(history.entries.single.source, ChangeSource.agent);
    // Once the step ended, what the app sets is its own again.
    it.updateOptions(options(false));
    expect(history.entries.last.source, ChangeSource.programmatic);
  });

  group('a menu that changes as it opens', () {
    Future<void> refuses(MenuEntry entry, List<MenuEntry> next) async {
      registry = ObservationRegistry();
      late SdkMenuController c;
      c = SdkMenuController(
        [entry],
        onOpenChange: (change) {
          if (change.value) c.replaceEntries(next);
        },
      );
      c.bindObservation(ValueObservationBinding<bool>(), registry, label: 'It');
      final result = await act('press', ['send']);
      expect(result.status, AgentStatus.refused, reason: result.message);
      expect(c.open, isFalse);
    }

    test('runs no entry that left, is disabled or has another mark', () async {
      var ran = 0;
      MenuEntry send([String label = 'Send', bool off = false, String? mark]) =>
          MenuEntry(
            'send',
            label,
            disabled: off,
            confirm: mark,
            onSelect: (_) => ran++,
          );
      await refuses(send(), const [MenuEntry('other', 'Other')]);
      await refuses(send(), [send('Send', true)]);
      await refuses(send(), [send('Send to all')]);
      await refuses(send(), [send('Send', false, 'Sure?')]);
      expect(ran, 0);
    });
  });

  test('a closed menu stays closed for an entry it cannot run', () async {
    final opened = <bool>[], running = Completer<void>();
    final entries = [
      MenuEntry('send', 'Send', onSelect: (_) => running.future),
      const MenuEntry('off', 'Off', disabled: true),
      const MenuEntry('more', 'More'),
    ];
    SdkMenuController menu() => SdkMenuController(
      entries,
      onOpenChange: (change) => opened.add(change.value),
    );
    final c = menu(), headless = menu();
    c.bindObservation(ValueObservationBinding<bool>(), registry, label: 'It');
    mount(
      menuPrimitive,
      SdkMenuOptions(id: 'm', controller: headless),
      label: 'Headless',
    );
    for (final (menu, ref, action) in [
      (c, 'It', 'press'),
      (headless, 'Headless', 'select'),
    ]) {
      menu.setOpen(true);
      unawaited(menu.choose('send'));
      menu.setOpen(false);
      expect(menu.pending('send'), isTrue);
      opened.clear();
      for (final entry in ['Nope', 'send', 'off']) {
        final result = await act(action, [entry], ref);
        expect(result.status, AgentStatus.refused, reason: '$ref $entry');
        expect((menu.open, opened.length), (false, 0), reason: '$ref $entry');
      }
      expect(
        (await act(action, ['Nope'], ref)).message,
        contains('No item "Nope"'),
      );
      expect((await act(action, ['more'], ref)).ok, isTrue);
    }
    running.complete();
  });

  test(
    'a menu closes again when the entry starts to run as it opens',
    () async {
      final running = Completer<void>();
      late SdkMenuController c;
      c = SdkMenuController(
        [MenuEntry('send', 'Send', onSelect: (_) => running.future)],
        onOpenChange: (change) {
          if (change.value) scheduleMicrotask(() => c.choose('send'));
        },
      );
      registry = ObservationRegistry(settle: pumpEventQueue);
      c.bindObservation(ValueObservationBinding<bool>(), registry, label: 'It');
      final result = await act('press', ['send']);
      expect((result.status, c.open), (AgentStatus.refused, false));
      running.complete();
    },
  );

  group('a calendar range', () {
    const long = ['0001-01-01', '9000-01-01'];
    final far = DateTime(2026), end = DateTime(2060);

    test('that an agent names has a limit, and a person\'s has none', () async {
      var days = 0;
      bool unavailable(DateTime _) {
        days++;
        return false;
      }

      final calendar = CalendarController(
        mode: CalendarMode.range,
        initialMonth: DateTime(2026),
        unavailable: unavailable,
      )..bindObservation(ValueObservationBinding(), registry, label: 'It');
      final picker = DatePickerController(
        range: true,
        initialMonth: DateTime(2026),
        unavailable: unavailable,
      )..bindObservation(ValueObservationBinding(), registry, label: 'Picker');
      final headless = CalendarController(
        mode: CalendarMode.range,
        initialMonth: DateTime(2026),
        unavailable: unavailable,
      );
      mount(
        calendarPrimitive,
        SdkCalendarOptions(controller: headless),
        label: 'Headless',
      );
      for (final ref in ['It', 'Picker', 'Headless']) {
        final result = await act('setValue', [long], ref);
        expect(result.status, AgentStatus.refused, reason: ref);
        expect(result.message, contains('up to 3660 days'), reason: ref);
        final short = await act('setValue', [
          ['2026-03-04', '2026-03-06'],
        ], ref);
        expect(short.ok, isTrue, reason: ref);
      }
      expect(days, lessThan(100));
      expect(calendar.setValue([far, end]), isTrue);
      expect(picker.setValue([far, end]), isTrue);

      // What a person picked comes back, however long it is.
      final stage = await stageChanges(registry, [
        const StagedChange('It', ['2026-03-04', '2026-03-06']),
      ]);
      expect(await stage.revert(), isEmpty);
      expect(calendar.value, [far, end].map(civilDate));
    });
  });
}
