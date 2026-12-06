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

  group('feature parts', () {
    final checkable = [
      const MenuEntry('wrap', 'Wrap', kind: MenuEntryKind.checkbox),
      const MenuEntry(
        'ruler',
        'Ruler',
        kind: MenuEntryKind.checkbox,
        disabled: true,
      ),
      const MenuRadioGroup(
        'size',
        'Size',
        initialValue: 'm',
        children: [
          MenuEntry(
            'small',
            'Small',
            kind: MenuEntryKind.radio,
            radioValue: 's',
          ),
          MenuEntry(
            'medium',
            'Medium',
            kind: MenuEntryKind.radio,
            radioValue: 'm',
          ),
        ],
      ),
      const MenuEntry(
        'name',
        'Name',
        kind: MenuEntryKind.radio,
        group: 'sort',
        closeOnSelect: true,
      ),
      const MenuEntry('date', 'Date', kind: MenuEntryKind.radio, group: 'sort'),
    ];

    test('a checkbox item toggles and its indicator follows', () async {
      final checks = <(String, bool)>[];
      final instance = menuPrimitive.create(
        SdkMenuOptions.declarative(
          id: 'view',
          items: checkable,
          defaultOpen: true,
          onCheckedChange: (id, change) => checks.add((id, change.value)),
        ),
      );
      addTearDown(instance.dispose);
      final parts = instance.parts;
      final wrap = parts.checkboxItem.resolve('wrap');
      expect(
        (wrap.id, wrap.label, wrap.checked, wrap.disabled),
        ('view-item-wrap', 'Wrap', false, false),
      );
      expect(parts.itemIndicator.resolve('wrap'), (
        checked: false,
        disabled: false,
      ));
      wrap.highlight();
      expect(parts.checkboxItem.resolve('wrap').active, isTrue);
      wrap.press();
      await Future<void>.delayed(Duration.zero);
      expect(checks, [('wrap', true)]);
      expect(parts.checkboxItem.resolve('wrap').checked, isTrue);
      expect(parts.itemIndicator.resolve('wrap').checked, isTrue);
      expect(instance.context.state, isTrue, reason: 'Checkboxes stay open.');

      final ruler = parts.checkboxItem.resolve('ruler');
      expect(ruler.disabled, isTrue);
      expect(parts.itemIndicator.resolve('ruler').disabled, isTrue);
      ruler.press();
      await Future<void>.delayed(Duration.zero);
      expect(checks, hasLength(1));
      expect(() => parts.checkboxItem.resolve('small'), throwsArgumentError);
    });

    test('radio items check within their group', () async {
      final values = <(String, String)>[];
      final instance = menuPrimitive.create(
        SdkMenuOptions.declarative(
          id: 'view',
          items: checkable,
          defaultOpen: true,
          onValueChange: (group, change) => values.add((group, change.value)),
        ),
      );
      addTearDown(instance.dispose);
      final parts = instance.parts;
      expect(parts.radioGroup.resolve('size'), (
        id: 'view-group-size',
        labelledBy: null,
        value: 'm',
      ));
      expect(parts.radioGroup.resolve('sort').value, isNull);
      final small = parts.radioItem.resolve('small');
      expect(
        (small.id, small.group, small.value, small.checked),
        ('view-item-small', 'size', 's', false),
      );
      expect(parts.radioItem.resolve('medium').checked, isTrue);
      expect(parts.itemIndicator.resolve('medium').checked, isTrue);
      small.press();
      await Future<void>.delayed(Duration.zero);
      expect(values, [('size', 's')]);
      expect(parts.radioGroup.resolve('size').value, 's');
      expect(parts.itemIndicator.resolve('small').checked, isTrue);
      expect(parts.itemIndicator.resolve('medium').checked, isFalse);
      expect(instance.context.state, isTrue);

      parts.radioItem.resolve('name').press();
      await Future<void>.delayed(Duration.zero);
      expect(parts.radioGroup.resolve('sort').value, 'name');
      expect(instance.context.state, isFalse, reason: 'It closes on select.');
      expect(() => parts.radioItem.resolve('wrap'), throwsArgumentError);
    });

    test('a context trigger opens at the pointer with its payload', () {
      final payloads = <Object?>[];
      final reasons = <MenuReason>[];
      final instance = menuPrimitive.create(
        SdkMenuOptions.declarative(
          id: 'm',
          items: items,
          onPayloadChange: (change) => payloads.add(change.value),
          onOpenChange: (change) => reasons.add(change.reason),
        ),
      );
      addTearDown(instance.dispose);
      final parts = instance.parts;
      const area = MenuTriggerProps('area', payload: 'row 1');
      expect(parts.contextTrigger.resolve(area).open, isFalse);
      parts.contextTrigger.resolve(area).openAt(point: (x: 40, y: 30));
      expect(instance.context.state, isTrue);
      expect(reasons, [MenuReason.contextTrigger]);
      expect(payloads, ['row 1']);
      expect(instance.api.controller.anchor, (
        x: 40,
        y: 30,
        width: 0,
        height: 0,
      ));
      expect(parts.contextTrigger.resolve(area).open, isTrue);
      expect(
        parts.contextTrigger.resolve(const MenuTriggerProps('other')).open,
        isFalse,
      );
      parts.contextTrigger.resolve(area).openAt(point: (x: 90, y: 10));
      expect(instance.context.state, isTrue, reason: 'It moves, not closes.');
      expect(instance.api.controller.anchor, (
        x: 90,
        y: 10,
        width: 0,
        height: 0,
      ));
      parts.contextTrigger.resolve(area).openAt();
      expect(instance.api.controller.anchor, isNull, reason: 'At the area.');

      instance.api.setOpen(false);
      const off = MenuTriggerProps('off', disabled: true);
      expect(parts.contextTrigger.resolve(off).disabled, isTrue);
      parts.contextTrigger.resolve(off).openAt(point: (x: 1, y: 1));
      expect(instance.context.state, isFalse);
    });
  });
}
