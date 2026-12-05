import 'dart:async';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

class _Position implements ObservationPosition {
  const _Position(this.tree, this.index);
  @override
  final String tree;
  final int index;
  @override
  int compareTo(covariant _Position other) => index.compareTo(other.index);
}

void main() {
  test(
    'renderer positions preserve registration slots for other trees and break ties in mount order',
    () {
      final registry = ObservationRegistry();
      final positions = <String, _Position>{
        'Last': const _Position('page', 3),
        'Other page': const _Position('other', 1),
        'First': const _Position('page', 1),
        'Same place': const _Position('page', 1),
      };
      for (final name in [
        'Last',
        'Headless',
        'Other page',
        'First',
        'Same place',
      ]) {
        registry.attach(
          'button',
          label: name,
          resolvePosition: () => positions[name],
        );
      }
      List<String?> names() =>
          registry.snapshot().map((entry) => entry.label).toList();
      expect(names(), [
        'First',
        'Headless',
        'Other page',
        'Same place',
        'Last',
      ]);
      positions.remove('First');
      expect(names(), [
        'Same place',
        'Headless',
        'Other page',
        'First',
        'Last',
      ]);
    },
  );

  for (final kind in ['checkbox', 'toggle', 'single toggle']) {
    test(
      'private $kind replacements preserve disabled choices and redact events',
      () async {
        final registry = ObservationRegistry();
        final history = SdkHistory(registry);
        addTearDown(history.dispose);
        final binding = ValueObservationBinding<List<String>>();
        addTearDown(binding.dispose);
        late List<String> Function() read;
        late void Function(List<String>) sync;
        var secret = true;
        var disabled = true;
        if (kind == 'checkbox') {
          final group = CheckboxGroupController(const [
            CheckboxChoice('a', 'A'),
            CheckboxChoice('b', 'B'),
          ]);
          group.bindObservation(
            binding,
            registry,
            label: 'Choices',
            resolveSecret: () => secret,
            itemDisabled: (id) => disabled && id == 'a',
          );
          read = () => group.value;
          sync = group.sync;
        } else {
          final group = ToggleGroupController(
            const [ToggleItem('a', 'A'), ToggleItem('b', 'B')],
            multiple: kind == 'toggle',
            deselectable: kind != 'single toggle',
          );
          addTearDown(group.dispose);
          group.bindObservation(
            binding,
            registry,
            label: 'Choices',
            resolveSecret: () => secret,
            itemDisabled: (id) => disabled && id == 'a',
          );
          read = () => group.value;
          sync = group.sync;
        }
        final entry = registry.snapshot().single;
        expect(entry.state, {'value': '[redacted]'});
        expect(entry.actions, ['setValue']);
        expect(entry.items, isEmpty);
        for (final held in [
          <String>[],
          ['a'],
          ['b'],
        ]) {
          sync(held);
          for (final requested in [
            <String>[],
            ['a'],
            ['b'],
          ]) {
            final result = await registry.act([
              AgentStep(entry.ref, 'setValue', [requested]),
            ]);
            expect(result.status, AgentStatus.refused);
            expect(read(), held);
          }
        }
        disabled = false;
        sync([]);
        if (kind == 'single toggle') {
          expect(
            (await registry.act([
              AgentStep(entry.ref, 'setValue', [[]]),
            ])).status,
            AgentStatus.refused,
          );
        }
        final replace = AgentStep(entry.ref, 'setValue', ['a']);
        expect((await registry.act([replace])).status, AgentStatus.completed);
        expect(read(), ['a']);
        expect(history.entries, isNotEmpty);
        expect(
          history.entries.every(
            (e) =>
                e.redacted &&
                e.previous == '[redacted]' &&
                e.value == '[redacted]',
          ),
          isTrue,
        );
        expect(history.seek(0), isFalse);
        secret = false;
        final stage = await stageChanges(
          registry,
          [StagedChange(entry.ref, 'b')],
          allow: (_, _) async {
            secret = true;
            return true;
          },
        );
        expect(stage.applied, isEmpty);
        expect(read(), ['a']);
      },
    );
  }

  test(
    'committing a newly private control redacts the buffered previous value',
    () {
      final registry = ObservationRegistry();
      final events = <ObservedChange>[];
      registry.observe(events.add);
      var secret = false;
      final control = registry.attach('input', resolveSecret: () => secret);
      control.change('value', 'old', 'intermediate', 'input', step: true);
      secret = true;
      control.commit('value', 'final', 'input');
      expect(events.single.previous, '[redacted]');
      expect(events.single.value, '[redacted]');
      expect(events.single.redacted, isTrue);
    },
  );

  test(
    'agent toggle changes let every affected item veto the group update',
    () async {
      final calls = <String>[];
      var veto = true;
      late final ToggleGroupController group;
      group = ToggleGroupController(
        [
          ToggleItem(
            'a',
            'A',
            onChange: (event) {
              calls.add('a:${event.value}');
              if (veto) event.cancel();
            },
          ),
          ToggleItem(
            'b',
            'B',
            onChange: (event) {
              calls.add('b:${event.value}');
              group.sync(['b']);
            },
          ),
        ],
        initial: ['a'],
        onChange: (_) => calls.add('group'),
      );
      final registry = ObservationRegistry();
      final binding = ValueObservationBinding<List<String>>();
      group.bindObservation(binding, registry, label: 'Choices');
      expect(
        (await registry.act([
          AgentStep('Choices', 'setValue', [
            ['b'],
          ]),
        ])).status,
        AgentStatus.refused,
      );
      expect(group.value, ['a']);
      expect(calls, ['b:true', 'a:false']);
      calls.clear();
      veto = false;
      expect(
        (await registry.act([
          AgentStep('Choices', 'toggle', ['b']),
        ])).status,
        AgentStatus.completed,
      );
      expect(group.value, ['b']);
      expect(calls, ['b:true', 'a:false', 'group']);
      binding.dispose();
      group.dispose();
    },
  );

  test(
    'single selection can replace a disabled pressed item while direct release stays blocked',
    () async {
      final registry = ObservationRegistry();
      final items = const [
        ToggleItem('a', 'A', disabled: true),
        ToggleItem('b', 'B'),
      ];
      final group = ToggleGroupController(
        items,
        initial: ['a'],
        deselectable: false,
      );
      final binding = ValueObservationBinding<List<String>>();
      group.bindObservation(binding, registry, label: 'Choices');
      Future<AgentStatus> act(String action, Object argument) async =>
          (await registry.act([
            AgentStep('Choices', action, [argument]),
          ])).status;
      expect(await act('setValue', []), AgentStatus.refused);
      expect(await act('toggle', 'a'), AgentStatus.refused);
      expect(group.value, ['a']);
      for (final (action, arg) in [
        ('toggle', 'b'),
        ('setValue', ['b']),
      ]) {
        group.sync(['a']);
        expect(await act(action, arg), AgentStatus.completed);
        expect(group.value, ['b']);
        expect(await act('setValue', ['a']), AgentStatus.refused);
      }
      final multiple = ToggleGroupController(
        items,
        initial: ['a'],
        multiple: true,
      );
      group.dispose();
      multiple.bindObservation(binding, registry, label: 'Choices');
      expect(await act('setValue', ['b']), AgentStatus.refused);
      expect(await act('toggle', 'b'), AgentStatus.completed);
      expect(multiple.value, ['a', 'b']);
      expect(await act('toggle', 'a'), AgentStatus.refused);
      binding.dispose();
      multiple.dispose();
    },
  );

  test('confirmation expires and a late reply cannot run the action', () {
    fakeAsync((clock) {
      final registry = ObservationRegistry(
        confirmationTimeout: const Duration(milliseconds: 10),
      );
      final approval = Completer<bool>();
      var presses = 0;
      final control = registry.attach(
        'button',
        actions: () => {
          'press': (_) {
            presses++;
            return true;
          },
        },
      );
      AgentResult? result;
      unawaited(
        registry
            .act([
              AgentStep(control.ref, 'press'),
            ], allow: (_, __) => approval.future)
            .then((value) => result = value),
      );
      clock.elapse(const Duration(milliseconds: 10));
      clock.flushMicrotasks();
      expect(result?.status, AgentStatus.confirmationTimedOut);
      expect(presses, 0);
      approval.complete(true);
      clock.flushMicrotasks();
      expect(presses, 0);
    });
  });

  test('a newly ambiguous name cannot use an earlier approval', () async {
    final registry = ObservationRegistry();
    final approval = Completer<bool>();
    var presses = 0;
    void attach() => registry.attach(
      'button',
      label: 'Apply',
      actions: () => {
        'press': (_) {
          presses++;
          return true;
        },
      },
    );
    attach();
    final result = registry.act([
      AgentStep('Apply', 'press'),
    ], allow: (_, __) => approval.future);
    attach();
    approval.complete(true);
    expect((await result).status, AgentStatus.ambiguous);
    expect(presses, 0);
  });

  test(
    'ambiguous reveal routes and private values do not run actions',
    () async {
      final registry = ObservationRegistry();
      final steps = [
        AgentStep('Settings', 'open', ['notifications']),
      ];
      final remove = registry.registerRevealPath(
        AgentRevealPath('Weekly digest', steps),
      );
      final other = registry.registerRevealPath(
        AgentRevealPath('Weekly digest', steps),
      );
      expect(registry.revealTargets(query: 'digest'), ['Weekly digest']);
      expect(
        (await registry.act([
          AgentStep('Weekly digest', 'setValue', [true]),
        ])).status,
        AgentStatus.ambiguous,
      );
      remove();
      expect(registry.revealTargets(), ['Weekly digest']);
      final offLimits = registry.attach(
        'checkbox',
        label: 'Weekly digest',
        offLimits: true,
      );
      expect(registry.revealTargets(), isEmpty);
      expect(
        (await registry.act([
          AgentStep('Weekly digest', 'setValue', [true]),
        ])).status,
        AgentStatus.unavailable,
      );
      offLimits.detach();
      other();
      expect(registry.revealTargets(), isEmpty);

      var reads = 0;
      registry.attach(
        'otp-input',
        label: 'Code',
        read: () {
          reads++;
          return {'value': '123'};
        },
      );
      expect(
        (await registry.act([AgentStep.expect('Code', '123')])).status,
        AgentStatus.unavailable,
      );
      expect(reads, 0);
    },
  );

  test(
    'scoped queries page after filtering and count the remaining matches',
    () {
      final registry = ObservationRegistry();
      final list = registry.attach(
        'listbox',
        label: 'Places',
        items: () sync* {
          for (var i = 0; i < 215; i++) {
            yield AgentItem('v$i', i.isEven ? 'Café $i' : 'Bakery $i');
          }
        },
      );
      final first = registry.query(within: 'Places', text: 'cafe').single;
      expect(first.items.length, 50);
      expect(first.items.last.value, 'v98');
      expect(first.moreItems, 58);
      final second = registry
          .query(within: list.ref, text: 'cafe', from: 50)
          .single;
      expect(second.items.first.value, 'v100');
      expect(second.moreItems, 8);
      final last = registry
          .query(within: list.ref, text: 'cafe', from: 100)
          .single;
      expect(last.items.length, 8);
      expect(last.moreItems, 0);
      final pastEnd = registry
          .query(within: list.ref, text: 'cafe', from: 110)
          .single;
      expect(pastEnd.items, isEmpty);
      expect(pastEnd.moreItems, 0);
      final count = registry
          .query(within: 'Places', text: 'cafe', from: 50, itemLimit: 0)
          .single;
      expect(count.items, isEmpty);
      expect(count.moreItems, 58);
      expect(() => registry.query(from: 0), throwsArgumentError);
      expect(
        () => registry.query(within: 'Places', from: -1),
        throwsArgumentError,
      );
    },
  );

  test(
    'an unscoped query finds matching options without reading private lists',
    () {
      final registry = ObservationRegistry();
      final list = registry.attach(
        'select',
        label: 'Places',
        items: () => const [
          AgentItem('prg', 'Staré Město'),
          AgentItem('brn', 'Brno'),
        ],
      );
      registry.attach(
        'select',
        label: 'Secret',
        secret: true,
        items: () => throw StateError('private read'),
      );
      registry.attach(
        'select',
        label: 'Hidden',
        offLimits: true,
        items: () => throw StateError('hidden read'),
      );
      registry.attach('input', label: 'Město', read: () => {'value': ''});
      final matches = registry.query(text: 'mesto');
      expect(matches.map((entry) => entry.label), ['Places', 'Město']);
      expect(matches.first.items.single.value, 'prg');
      expect(
        registry.query(text: 'brn', component: 'select').single.ref,
        list.ref,
      );
      expect(registry.query(text: 'brn', component: 'input'), isEmpty);
      expect(registry.snapshot(query: 'mesto').single.label, 'Město');
      expect(registry.query(text: 'unknown'), isEmpty);
    },
  );

  test(
    'snapshot limits options and queries live items without disclosing secret lists',
    () {
      final registry = ObservationRegistry();
      final c = ComboboxController(const [
        SelectOption('one', 'One'),
        SelectOption('two', 'Café', disabled: true),
      ]);
      c.bindObservation(
        ValueObservationBinding<Object?>(),
        registry,
        label: 'Place',
      );
      registry.attach(
        'select',
        secret: true,
        label: 'Private',
        items: () => const [AgentItem('secret', 'Secret')],
      );
      final snapshot = registry.snapshot(query: 'Place', itemLimit: 1).single;
      expect(snapshot.items.single.value, 'one');
      expect(snapshot.moreItems, 1);
      final found = registry
          .query(within: snapshot.ref, text: 'cafe')
          .single
          .items
          .single;
      expect(found.value, 'two');
      expect(found.disabled, true);
      expect(registry.query(within: 'Private').single.items, isEmpty);
    },
  );

  test(
    'scoped menu actions use item labels and await the selected action',
    () async {
      final registry = ObservationRegistry();
      final done = Completer<void>();
      final c = SdkMenuController([
        MenuEntry('save', 'Save draft', onSelect: (_) => done.future),
      ]);
      c.bindObservation(
        ValueObservationBinding<bool>(),
        registry,
        label: 'Actions',
      );
      final run = registry.act([
        AgentStep('Actions', 'press', ['Save draft']),
      ]);
      expect(c.open, true);
      expect(c.pending('save'), true);
      done.complete();
      expect((await run).status, AgentStatus.completed);
      expect(c.open, false);
    },
  );

  test(
    'a stage restores repeated edits in reverse and reports detached controls',
    () async {
      final registry = ObservationRegistry();
      final select = SelectController(const [
        SelectOption('a', 'A'),
        SelectOption('b', 'B'),
      ]);
      final fields = ValueObservationBinding<List<String>>();
      fields.bind(
        registry,
        select,
        component: 'select',
        key: 'value',
        action: 'setValue',
        read: () => select.selectedValues,
        write: select.setValues,
        locked: () => false,
        label: 'Owner',
      );
      final stage = await stageChanges(registry, [
        const StagedChange('Owner', ['a']),
        const StagedChange('Owner', ['b']),
        const StagedChange('missing', true),
      ]);
      expect(select.selected, 'b');
      expect(stage.applied.map((change) => change.previous), [
        const [],
        ['a'],
      ]);
      expect(await stage.revert(), isEmpty);
      expect(select.selected, isNull);
      final detached = await stageChanges(registry, [
        const StagedChange('Owner', ['a']),
      ]);
      fields.dispose();
      expect(await detached.revert(), detached.applied);
      expect(await detached.revert(), isEmpty);
    },
  );

  test(
    'a stage reads after confirmation and revert keeps newer changes',
    () async {
      final registry = ObservationRegistry();
      var value = 'draft';
      final entry = registry.attach(
        'input',
        confirm: 'Apply?',
        read: () => {'value': value},
        actions: () => {
          'setValue': (args) {
            value = args.single as String;
            return true;
          },
        },
      );
      final allowed = Completer<bool>();
      final first = stageChanges(registry, [
        StagedChange(entry.ref, 'preview'),
      ], allow: (_, __) => allowed.future);
      value = 'owner edit';
      allowed.complete(true);
      final stage = await first;
      expect(stage.applied.single.previous, 'owner edit');
      expect(value, 'preview');
      expect(await stage.revert(), isEmpty);
      expect(value, 'owner edit');
      final later = await stageChanges(registry, [
        StagedChange(entry.ref, 'preview'),
      ], allow: (_, __) => true);
      value = 'newer edit';
      expect(await later.revert(), later.applied);
      expect(value, 'newer edit');
    },
  );

  test(
    'awaits an action before starting the next and stops on refusal',
    () async {
      final registry = ObservationRegistry(), pending = Completer<bool>();
      final calls = <int>[];
      final entry = registry.attach(
        'command',
        actions: () => {
          'run': (_) {
            calls.add(1);
            return pending.future;
          },
          'reject': (_) {
            calls.add(2);
            return false;
          },
        },
      );
      final result = registry.act([
        for (final name in ['run', 'reject', 'run']) AgentStep(entry.ref, name),
      ]);
      expect(calls, [1]);
      pending.complete(true);
      final settled = await result;
      expect(settled.status, AgentStatus.refused);
      expect(settled.completed, 1);
      expect(calls, [1, 2]);
    },
  );

  test(
    'navigation close uses the active menu and respects its owner',
    () async {
      final registry = ObservationRegistry();
      final nav = NavigationMenuController(const [
        NavigationItem('tools', 'Tools'),
      ]);
      nav.bindObservation(
        ValueObservationBinding<String?>(),
        registry,
        label: 'Sections',
      );
      final child = SdkMenuController(const [MenuEntry('cut', 'Cut')]);
      final bar = MenubarController([MenubarEntry('edit', 'Edit', child)]);
      bar.bindObservation(
        ValueObservationBinding<String?>(),
        registry,
        label: 'Bar',
      );
      expect(registry.snapshot(query: 'Bar').single.actions, ['close']);
      bar.activate('edit', openMenu: true);
      final result = await registry.act([
        AgentStep('Bar', 'close'),
        AgentStep('Sections', 'setValue', ['tools']),
        AgentStep('Sections', 'close'),
      ]);
      expect(result.completed, 3);
      expect(child.open, false);
      expect(nav.value, isNull);
    },
  );

  test(
    'token edits validate whole values and preserve generated identity through undo',
    () async {
      final registry = ObservationRegistry(), editor = TokenInputController();
      var locked = false;
      editor.bindObservation(
        ValueObservationBinding<List<Object?>>(),
        registry,
        label: 'Editor',
        locked: () => locked,
      );
      Future<AgentStatus> act(
        String method, [
        List<Object?> args = const [],
      ]) async =>
          (await registry.act([AgentStep('Editor', method, args)])).status;
      expect(
        await act('setValue', [
          ['Ask '],
        ]),
        AgentStatus.completed,
      );
      expect(
        await act('insert', [
          {'type': 'mention', 'label': 'Ada', 'value': 'ada'},
          {'at': 'end'},
        ]),
        AgentStatus.completed,
      );
      final id = editor.value.whereType<InputToken>().single.id;
      expect(editor.label, 'Ask Ada ');
      expect(
        await act('setValue', [
          ['discard', 42],
        ]),
        AgentStatus.refused,
      );
      expect(
        await act('setValue', [
          [
            'discard',
            {'type': 'mention', 'value': 'ada'},
          ],
        ]),
        AgentStatus.refused,
      );
      expect(editor.label, 'Ask Ada ');
      expect(await act('removeToken', [id]), AgentStatus.completed);
      editor.history();
      expect(editor.value.whereType<InputToken>().single.id, id);
      locked = true;
      expect(await act('clear'), AgentStatus.unavailable);
    },
  );

  test(
    'drawer and calendar agent actions retain ownership, constraints and labels',
    () async {
      final registry = ObservationRegistry();
      final drawer = DrawerController<String, String>(
        points: const [DrawerSnap.fraction(.5), DrawerSnap.pixels(300)],
      );
      final drawerBinding = ValueObservationBinding<bool>();
      drawer.bindObservation(
        drawerBinding,
        registry,
        label: 'Details',
        payload: 'page',
        disabled: () => false,
      );
      final picker = DatePickerController(
        min: DateTime.utc(2024, 3, 1),
        max: DateTime.utc(2024, 6, 30),
      );
      final dateBinding = ValueObservationBinding<List<String>>();
      picker.bindObservation(dateBinding, registry, label: 'Day');
      Future<AgentStatus> run(
        String label,
        String action, [
        List<Object?> args = const [],
      ]) async => (await registry.act([AgentStep(label, action, args)])).status;
      expect(await run('Details', 'setOpen', [true]), AgentStatus.completed);
      expect(drawer.payload, 'page');
      expect(
        await run('Details', 'setSnapPoint', ['300px']),
        AgentStatus.completed,
      );
      expect(drawer.snap, const DrawerSnap.pixels(300));
      expect(
        await run('Details', 'setSnapPoint', ['3rem']),
        AgentStatus.refused,
      );
      expect(
        await run('Day', 'setValue', ['2024-03-31']),
        AgentStatus.completed,
      );
      expect(await run('Day', 'setValue', ['2024-02-31']), AgentStatus.refused);
      expect(await run('Day', 'setMonth', ['2024-05']), AgentStatus.completed);
      expect(await run('Day', 'next'), AgentStatus.completed);
      expect(await run('Day', 'next'), AgentStatus.refused);
      expect(await run('Day', 'clear'), AgentStatus.completed);
      expect(picker.value, isEmpty);
      drawerBinding.dispose();
      dateBinding.dispose();
      // What left the page stays listed as off the page, like upstream.
      expect(registry.snapshot().where((c) => !c.offPage), isEmpty);
    },
  );
  test(
    'snapshots and scoped actions respect disabled state, redaction and veto',
    () async {
      final registry = ObservationRegistry();
      final events = <ObservedChange>[];
      registry.observe(events.add);
      final instance = togglePrimitive.create(
        const ToggleOptions(),
        observer: registry,
        label: 'Café',
      );
      expect(registry.snapshot(query: 'cafe').single.actions, ['setPressed']);
      final step = AgentStep('Café', 'setPressed', [true]);
      expect((await registry.act([step])).status, AgentStatus.completed);
      expect(events.single.source, ChangeSource.agent);
      final secret = registry.attach(
        'password-input',
        read: () => {'value': 'private'},
        actions: () => {'clear': (_) => true},
      );
      expect(
        registry.snapshot(component: 'password-input').single.state['value'],
        '[redacted]',
      );
      expect(
        (await registry.act([AgentStep(secret.ref, 'clear')])).status,
        AgentStatus.unavailable,
      );
      instance.updateOptions(const ToggleOptions(disabled: true));
      expect((await registry.act([step])).status, AgentStatus.unavailable);
      instance.dispose();
      expect(registry.snapshot(query: 'Café'), isEmpty);
    },
  );

  test(
    'duplicate labels, off-limits entries and unmount during confirmation',
    () async {
      final registry = ObservationRegistry();
      var calls = 0;
      final a = registry.attach(
        'button',
        label: 'Save',
        confirm: 'Save changes',
        actions: () => {
          'press': (_) {
            calls++;
            return true;
          },
        },
      );
      final hidden = registry.attach('button', label: 'Save', offLimits: true);
      expect(registry.snapshot().single.ref, a.ref);
      expect(
        (await registry.act([AgentStep(hidden.ref, 'press')])).status,
        AgentStatus.unavailable,
      );
      final step = AgentStep('Save', 'press');
      expect(
        (await registry.act([step])).status,
        AgentStatus.confirmationRequired,
      );
      final b = registry.attach(
        'button',
        label: 'Save',
        actions: () => {'press': (_) => true},
      );
      expect((await registry.act([step])).status, AgentStatus.ambiguous);
      b.detach();
      final allow = Completer<bool>();
      final result = registry.act([step], allow: (_, __) => allow.future);
      a.detach();
      allow.complete(true);
      expect((await result).status, AgentStatus.unavailable);
      expect(calls, 0);
    },
  );
}
