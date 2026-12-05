import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  final items = [
    const MenuEntry('copy', 'Copy', shortcut: 'Mod+C'),
    const MenuEntry('wrap', 'Wrap', kind: MenuEntryKind.checkbox),
    const MenuEntry('delete', 'Delete', destructive: true, disabled: true),
  ];

  test('a menu opens, highlights, checks and runs items', () async {
    final actions = <String>[];
    final checks = <(String, bool)>[];
    final instance = menuPrimitive.create(
      SdkMenuOptions.declarative(
        id: 'edit',
        items: items,
        onAction: actions.add,
        onCheckedChange: (id, change) => checks.add((id, change.value)),
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    expect(parts.trigger.resolve(const MenuTriggerProps('t')).open, isFalse);
    expect(instance.api.setOpen(true), isTrue);
    expect(instance.context.state, isTrue);
    expect(parts.content.resolve(null).label, 'Menu');

    parts.item.resolve('wrap').press();
    await Future<void>.delayed(Duration.zero);
    expect(checks, [('wrap', true)]);
    expect(parts.item.resolve('wrap').checked, isTrue);
    expect(instance.context.state, isTrue, reason: 'Checkboxes stay open.');

    parts.item.resolve('copy').highlight();
    expect(parts.item.resolve('copy').active, isTrue);
    expect(parts.shortcut.resolve('copy').keys, 'Mod+C');
    parts.item.resolve('copy').press();
    await Future<void>.delayed(Duration.zero);
    expect(actions, ['copy']);
    expect(instance.context.state, isFalse);
    expect(parts.item.resolve('delete').disabled, isTrue);
  });

  test('agents open menus and select items by label', () async {
    final actions = <String>[];
    final instance = menuPrimitive.create(
      SdkMenuOptions.declarative(id: 'm', items: items, onAction: actions.add),
    );
    addTearDown(instance.dispose);
    final agent = menuPrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(agent['select']!(['Copy']), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(actions, ['copy']);
    expect(agent['select']!(['Delete']), isFalse);
    expect(agent['open']!([]), isTrue);
    expect(agent['close']!([]), isTrue);
    expect(instance.context.state, isFalse);
  });

  test(
    'a menu radio group whose name has a space is named by one id',
    () async {
      final instance = menuPrimitive.create(
        SdkMenuOptions.declarative(id: 'm', items: items),
      );
      addTearDown(instance.dispose);
      instance.mountPart('group-label').update(const {}, {
        'group': 'sort order',
      }, const {});
      await Future<void>.delayed(Duration.zero);
      final label = instance.parts.groupLabel.resolve('sort order').id;
      expect(label, isNot(contains(' ')));
      expect(instance.parts.group.resolve('sort order').labelledBy, label);
    },
  );
}
