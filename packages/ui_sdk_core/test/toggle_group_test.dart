import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'a child observed separately inherits privacy from its group without revealing its name',
    () {
      final registry = ObservationRegistry();
      final group = toggleGroupPrimitive.create(
        const ToggleGroupOptions.declarative(),
        secret: true,
      );
      final child = togglePrimitive.create(
        ToggleOptions(group: group.api, value: 'private'),
        observer: registry,
        label: 'Private option',
      );
      addTearDown(group.dispose);
      addTearDown(child.dispose);
      final history = SdkHistory(registry);
      addTearDown(history.dispose);
      final entry = registry.snapshot().single;
      expect(entry.label, isNull);
      expect(entry.state, {'value': '[redacted]'});
      expect(entry.actions, isEmpty);
      expect(child.api.press(), true);
      expect(history.entries.last.redacted, true);
      group.setObserver(null, secret: false);
      expect(registry.snapshot().single.label, 'Private option');
      expect(registry.snapshot().single.state, {'pressed': true});
    },
  );

  test(
    'a grouped Toggle keeps its generated value, hears its own veto and leaves on disposal',
    () async {
      final group = toggleGroupPrimitive.create(
        const ToggleGroupOptions.declarative(),
      );
      final events = <ToggleChange>[];
      final item = togglePrimitive.create(
        ToggleOptions(group: group.api, onChange: events.add),
      );
      final key = item.api.groupValue!;
      await Future<void>.value();
      expect(key, isNotEmpty);
      expect(item.api.tabIndex, 0);
      item.updateOptions(
        ToggleOptions(group: group.api, label: 'New', onChange: events.add),
      );
      expect(item.api.groupValue, key);
      final second = togglePrimitive.create(
        ToggleOptions(
          group: group.api,
          value: key,
          onChange: (c) => c.cancel(),
        ),
      );
      expect(second.api.press(), false);
      final event = Object();
      expect(item.api.press(event), true);
      expect(events.single.event, same(event));
      expect(second.api.isPressed, true);
      expect(group.api.value, [key]);
      item.context.setFormDisabled(true);
      expect(item.api.toggle(), false);
      item.context.setFormDisabled(false);
      second.dispose();
      expect(group.api.controller.items.single.label, 'New');
      group.dispose();
      expect(item.api.toggle(), false);
      item.dispose();
    },
  );

  test(
    'declarative groups keep live registrations, late values, and focus across options',
    () async {
      final instance = toggleGroupPrimitive.create(
        const ToggleGroupOptions.declarative(
          defaultValue: ['b'],
          multiple: true,
        ),
      );
      final api = instance.api;
      final controller = api.controller;
      final focused = <String>[];
      final a = api.registerItem(
        const ToggleItem('a', 'Align'),
        focus: () => focused.add('a'),
      );
      final b = api.registerItem(
        const ToggleItem('b', 'Bold'),
        focus: () => focused.add('b'),
      );
      await Future<void>.value();
      expect(controller.active, 'b');
      api.focus();
      expect(focused, ['b']);
      expect(api.toggle('a'), true);
      expect(api.value, ['a', 'b']);
      b.dispose();
      await Future<void>.value();
      expect(controller.items.map((i) => i.value), ['a']);
      expect(api.value, ['a', 'b']);
      final changed = <List<String>>[];
      instance.updateOptions(
        ToggleGroupOptions.declarative(
          value: ['b'],
          loop: false,
          orientation: ToggleGroupOrientation.vertical,
          onValueChange: (c) => changed.add(c.value),
        ),
      );
      expect(api.controller, same(controller));
      expect(api.value, ['b']);
      a.update(const ToggleItem('a', 'New label', disabled: true));
      expect(api.toggle('a'), false);
      a.update(const ToggleItem('a', 'New label'));
      expect(api.toggle('a'), true);
      expect(changed, [
        ['a'],
      ]);
      expect(api.value, ['b']);
      api.registerItem(
        const ToggleItem('b', 'Bold'),
        focus: () => focused.add('b'),
      );
      await Future<void>.value();
      expect(controller.roving.key('a', 'ArrowRight'), false);
      expect(controller.roving.key('b', 'ArrowDown'), true);
      expect(focused, ['b']);
      expect(controller.roving.key('b', 'ArrowUp'), true);
      expect(focused, ['b', 'a']);
      final external = ToggleGroupController([]);
      instance.updateOptions(ToggleGroupOptions(controller: external));
      await Future<void>.value();
      expect(controller.items, isEmpty);
      expect(external.items.map((i) => i.value), ['a', 'b']);
      instance.dispose();
      expect(external.items, isEmpty);
      a.dispose();
    },
  );

  test(
    'a controlled group accepts owner order and discards a vetoed synchronous echo',
    () {
      late PrimitiveInstance<
        ToggleGroupOptions,
        List<String>,
        ToggleGroupApi,
        ToggleGroupParts
      >
      instance;
      bool veto = true;
      ToggleGroupOptions options(List<String> value) =>
          ToggleGroupOptions.declarative(
            value: value,
            onValueChange: (change) {
              instance.updateOptions(options(change.value));
              if (veto) change.cancel();
            },
          );
      instance = toggleGroupPrimitive.create(options(['later', 'first']));
      addTearDown(instance.dispose);
      expect(instance.api.value, ['later', 'first']);
      expect(instance.api.setValue(['other', 'first']), false);
      expect(instance.api.value, ['later', 'first']);
      veto = false;
      expect(instance.api.setValue(['other', 'first']), true);
      expect(instance.api.value, ['other']);
    },
  );

  test('typed group follows replacement, fieldset state and disposal', () {
    final a = ToggleGroupController(
      const [ToggleItem('a', 'Align')],
      initial: ['a'],
    );
    final b = ToggleGroupController(
      const [ToggleItem('b', 'Bold')],
      multiple: true,
      vertical: true,
    );
    final instance = toggleGroupPrimitive.create(
      ToggleGroupOptions(controller: a),
    );
    final api = instance.api;
    ToggleGroupState group() => instance.parts.group.resolve(null);
    expect(group(), (
      value: a.value,
      multiple: false,
      disabled: false,
      orientation: ToggleGroupOrientation.horizontal,
    ));
    instance.context.setFormDisabled(true);
    expect(a.toggle('a'), false);
    expect(api.toggle('a'), false);
    expect(api.setValue([]), true);
    instance.updateOptions(ToggleGroupOptions(controller: b));
    expect(a.hasListeners, false);
    expect(a.toggle('a'), true);
    expect(b.toggle('b'), false);
    expect(group().disabled, true);
    expect(group().multiple, true);
    expect(group().orientation, ToggleGroupOrientation.vertical);
    instance.context.setFormDisabled(false);
    expect(b.toggle('b'), true);
    expect(group().value, ['b']);
    instance.dispose();
    expect(b.hasListeners, false);
    expect(api.toggle('b'), false);
    expect(api.setValue([]), false);
    expect(b.toggle('b'), true);
    a.dispose();
    b.dispose();
  });

  test(
    'typed group agent actions share vetoes, keep secrets and restore list history',
    () async {
      final registry = ObservationRegistry();
      final history = SdkHistory(registry);
      addTearDown(history.dispose);
      final c = ToggleGroupController([
        ToggleItem('a', 'Align'),
        ToggleItem('v', 'Veto', onChange: (c) => c.cancel()),
      ]);
      final instance = toggleGroupPrimitive.create(
        ToggleGroupOptions(controller: c),
        observer: registry,
        label: 'Format',
      );
      addTearDown(instance.dispose);
      Future<AgentStatus> toggle(String id) async => (await registry.act([
        AgentStep('Format', 'toggle', [id]),
      ])).status;
      expect(await toggle('v'), AgentStatus.refused);
      expect(await toggle('a'), AgentStatus.completed);
      expect(registry.snapshot().single.state, {
        'value': ['a'],
      });
      expect(history.seek(0), true);
      expect(instance.api.value, isEmpty);
      final secret = ToggleGroupController(const [
        ToggleItem('private', 'Private', disabled: true),
      ], secret: true);
      instance.updateOptions(ToggleGroupOptions(controller: secret));
      expect(registry.snapshot().single.state, {'value': '[redacted]'});
      expect(await toggle('private'), AgentStatus.unavailable);
      expect(
        (await registry.act([
          AgentStep('Format', 'setValue', [
            ['private'],
          ]),
        ])).status,
        AgentStatus.refused,
      );
    },
  );

  test(
    'group controller toggles known values and single selection uses the first requested key',
    () {
      final items = <ToggleChange>[], groups = <ToggleGroupChange>[];
      final c = ToggleGroupController(
        [
          ToggleItem('bold', 'Bold', onChange: items.add),
          ToggleItem('italic', 'Italic', onChange: items.add),
          const ToggleItem('locked', 'Locked', disabled: true),
        ],
        deselectable: false,
        onChange: groups.add,
      );
      addTearDown(c.dispose);
      expect(c.toggle('absent'), false);
      expect(c.setValue(['italic', 'bold']), true);
      expect(c.value, ['italic']);
      expect(c.toggle('italic'), false);
      expect(c.toggle('locked'), false);
      final event = Object();
      expect(c.toggle('bold', event: event), true);
      expect(groups.last.event, same(event));
      expect(items, isEmpty);
      expect(
        withChangeSource(ChangeSource.agent, () => c.toggle('italic')),
        true,
      );
      expect(items.single.source, ChangeSource.agent);
      final disabled = ToggleGroupController(c.items, disabled: true);
      addTearDown(disabled.dispose);
      expect(disabled.toggle('bold'), false);
      expect(disabled.setValue(['bold']), true);
      expect(disabled.value, ['bold']);
      expect(
        withChangeSource(
          ChangeSource.agent,
          () => disabled.setValue(['italic']),
        ),
        false,
      );
    },
  );

  test(
    'item and group share the input cause and a veto discards a synchronous owner echo',
    () {
      final event = Object();
      final items = <ToggleChange>[], groups = <ToggleGroupChange>[];
      late ToggleGroupController c;
      bool veto = true;
      c = ToggleGroupController(
        [
          ToggleItem(
            'a',
            'A',
            onChange: (change) {
              items.add(change);
              c.sync(['a']);
              if (veto) change.cancel();
            },
          ),
        ],
        controlled: true,
        onChange: groups.add,
      );
      addTearDown(c.dispose);
      bool press() =>
          withChangeSource(ChangeSource.pen, () => c.press('a', event: event));
      expect(press(), false);
      expect(c.value, isEmpty);
      expect(groups, isEmpty);
      veto = false;
      expect(press(), true);
      expect(c.value, ['a']);
      expect(items.last.reason, PressReason.press);
      expect(groups.single.reason, ToggleGroupReason.itemPress);
      expect(items.last.source, ChangeSource.pen);
      expect(groups.single.source, ChangeSource.pen);
      expect(items.last.event, same(event));
      expect(groups.single.event, same(event));
    },
  );

  test(
    'standalone toggle reports the event and source before the owner can veto',
    () {
      final c = ToggleController(), event = Object();
      final heard = <ToggleChange>[];
      bool veto = true;
      final instance = togglePrimitive.create(
        ToggleOptions(
          controller: c,
          onChange: (change) {
            heard.add(change);
            if (veto) change.cancel();
          },
        ),
      );
      addTearDown(instance.dispose);
      final root = instance.parts.root.resolve(null);
      expect(
        withChangeSource(ChangeSource.keyboard, () => root.press(event)),
        false,
      );
      expect(c.isPressed, false);
      expect(heard.single.reason, PressReason.press);
      expect(heard.single.event, same(event));
      expect(heard.single.source, ChangeSource.keyboard);
      veto = false;
      expect(
        withChangeSource(ChangeSource.mouse, () => c.toggle(event: event)),
        true,
      );
      expect(heard.last.reason, PressReason.imperative);
      expect(heard.last.source, ChangeSource.programmatic);
      expect(heard.last.event, same(event));
      expect(
        withChangeSource(ChangeSource.agent, () => c.setPressed(false)),
        true,
      );
      expect(heard.last.source, ChangeSource.agent);
    },
  );

  test('item hears first and either participant can veto', () {
    final log = <String>[];
    final c = ToggleGroupController(
      [
        ToggleItem(
          'a',
          'A',
          onChange: (e) {
            log.add('a');
            e.cancel();
          },
        ),
        ToggleItem('b', 'B', onChange: (_) => log.add('b')),
      ],
      onChange: (e) {
        log.add('group');
        e.cancel();
      },
    );
    expect(c.press('a'), false);
    expect(c.press('b'), false);
    expect(log, ['a', 'b', 'group']);
    expect(c.value, isEmpty);
    c.dispose();
  });
  test(
    'initial pressed focus, disabled navigation, ordered selection and unmounted values',
    () {
      final c = ToggleGroupController(
        const [
          ToggleItem('a', 'A'),
          ToggleItem('b', 'B', disabled: true),
          ToggleItem('c', 'C'),
        ],
        multiple: true,
        initial: ['missing', 'c'],
      );
      expect(c.active, 'c');
      c.roving.key('c', 'ArrowLeft');
      expect(c.active, 'b');
      expect(c.press('b'), false);
      c.press('a');
      expect(c.value, ['a', 'c', 'missing']);
      c.dispose();
    },
  );
  test(
    'imperative controller follows options, transfers mounts and detaches',
    () {
      final controller = ToggleController(),
          a = togglePrimitive.create(ToggleOptions(controller: controller));
      controller.toggle();
      expect(controller.isPressed, true);
      final b = togglePrimitive.create(ToggleOptions(controller: controller));
      a.dispose();
      expect(controller.toggle(), true);
      expect(b.context.state, true);
      b.updateOptions(ToggleOptions(controller: controller, disabled: true));
      expect(controller.toggle(), false);
      b.dispose();
      expect(controller.setPressed(true), false);
    },
  );

  test('in a disabled group, the first toggle claims the tab stop before '
      'anything binds', () {
    final group = toggleGroupPrimitive.create(
      const ToggleGroupOptions.declarative(defaultValue: ['b'], disabled: true),
    );
    addTearDown(group.dispose);
    final a = togglePrimitive.create(
      ToggleOptions(group: group.api, value: 'a'),
    );
    final b = togglePrimitive.create(
      ToggleOptions(group: group.api, value: 'b'),
    );
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    expect(a.api.tabIndex, 0);
    expect(a.api.disabled, isTrue);
    expect(b.api.tabIndex, -1);
  });
}
