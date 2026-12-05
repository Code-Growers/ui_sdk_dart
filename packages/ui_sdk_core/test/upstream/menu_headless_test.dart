import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream menu-headless.test.ts cases. The core is pure
/// Dart, so every case here already runs without a DOM.
void main() {
  group('menu without a DOM', () {
    test(
      'opening, closing, toggling and running actions never touch the DOM',
      () async {
        final actions = <String>[];
        final changes = <bool>[];
        final c = SdkMenuController(
          const [
            MenuEntry('rename', 'Rename'),
            MenuEntry(
              'sub',
              'Move to',
              kind: MenuEntryKind.submenu,
              children: [MenuEntry('move', 'Move')],
            ),
          ],
          onAction: actions.add,
          onOpenChange: (change) => changes.add(change.value),
        );
        addTearDown(c.dispose);
        c.setOpen(true);
        c.close();
        c.toggle();
        c.toggle();
        c.setOpen(true);
        await c.choose('rename');
        c.setOpen(true);
        expect(c.enter('sub'), isTrue);
        expect(c.back(), isTrue);
        c.enter('sub');
        await c.choose('move');
        expect(actions, ['rename', 'move']);
        expect(changes, [true, false, true, false, true, false, true, false]);
        expect(c.open, isFalse);
      },
    );

    test('destructive items say so in their attributes', () {
      final instance = menuPrimitive.create(
        const SdkMenuOptions.declarative(
          id: 'attrs',
          items: [
            MenuEntry('delete', 'Delete', destructive: true),
            MenuEntry('rename', 'Rename'),
          ],
        ),
      );
      addTearDown(instance.dispose);
      expect(instance.parts.item.resolve('delete').destructive, isTrue);
      expect(instance.parts.item.resolve('rename').destructive, isFalse);
    });
  });

  group('menu presses without a DOM', () {
    test(
      'onSelect gets a real select Event it can cancel, which keeps the menu open',
      () async {
        final actions = <String>[];
        ActionSelection<MenuReason>? received;
        final c = SdkMenuController([
          MenuEntry(
            'pin',
            'Pin',
            onSelect: (selection) {
              received = selection;
              selection.cancel();
            },
          ),
          MenuEntry('copy', 'Copy', onSelect: (_) {}),
        ], onAction: actions.add);
        addTearDown(c.dispose);
        c.setOpen(true);
        await c.choose('pin');
        expect(received?.value, 'pin');
        expect(received?.reason, MenuReason.item);
        expect(received?.cancelled, isTrue);
        expect(c.open, isTrue);
        expect(actions, isEmpty);
        await c.choose('copy');
        expect(actions, ['copy']);
        expect(c.open, isFalse);
      },
    );

    test('a disabled submenu trigger never opens its submenu', () async {
      final instance = menuPrimitive.create(
        const SdkMenuOptions.declarative(
          id: 'root',
          items: [
            MenuEntry(
              'sub',
              'Share',
              kind: MenuEntryKind.submenu,
              disabled: true,
              children: [MenuEntry('email', 'Email')],
            ),
            MenuEntry(
              'other',
              'More',
              kind: MenuEntryKind.submenu,
              children: [MenuEntry('print', 'Print')],
            ),
          ],
        ),
      );
      addTearDown(instance.dispose);
      final c = instance.api.controller;
      instance.api.setOpen(true);
      final sub = instance.parts.item.resolve('sub');
      expect(sub.disabled, isTrue);
      sub.press();
      await Future<void>.delayed(Duration.zero);
      expect(c.path, isEmpty);
      expect(c.enter('sub'), isFalse);
      expect(c.path, isEmpty);
      instance.parts.item.resolve('other').press();
      expect(c.path, ['other']);
    });

    test(
      'choosing the selected radio item still closes a menu that closes on select',
      () async {
        final changes = <String>[];
        final c = SdkMenuController(const [
          MenuEntry(
            'personal',
            'Personal',
            kind: MenuEntryKind.radio,
            group: 'account',
            closeOnSelect: true,
          ),
        ], onRadioChange: (_, change) => changes.add(change.value));
        addTearDown(c.dispose);
        c.setOpen(true);
        await c.choose('personal');
        expect(c.open, isFalse);
        c.setOpen(true);
        await c.choose('personal');
        expect(c.open, isFalse);
        expect(changes, ['personal']);
      },
    );

    test(
      'choosing the selected radio item keeps a menu open by default',
      () async {
        final c = SdkMenuController(const [
          MenuEntry('name', 'Name', kind: MenuEntryKind.radio, group: 'sort'),
        ]);
        addTearDown(c.dispose);
        c.setOpen(true);
        await c.choose('name');
        await c.choose('name');
        expect(c.open, isTrue);
      },
    );
  });
}
