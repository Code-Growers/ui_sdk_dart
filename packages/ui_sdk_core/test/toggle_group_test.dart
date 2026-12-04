import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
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
}
