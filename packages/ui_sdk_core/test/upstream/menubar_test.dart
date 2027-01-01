import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream menubar.test.ts cases.
void main() {
  List<MenubarEntry> entries() => [
    MenubarEntry('file', 'File', SdkMenuController(const [])),
    MenubarEntry('edit', 'Edit', SdkMenuController(const [])),
  ];

  test('the root is a horizontal menubar by default', () {
    final plain = menubarPrimitive.create(
      SdkMenubarOptions.declarative(id: 'm', entries: entries()),
    );
    addTearDown(plain.dispose);
    final root = plain.parts.root.resolve(null);
    expect((root.vertical, root.disabled, root.open), (false, false, null));

    final vertical = menubarPrimitive.create(
      SdkMenubarOptions.declarative(
        id: 'm',
        entries: entries(),
        vertical: true,
        disabled: true,
      ),
    );
    addTearDown(vertical.dispose);
    final other = vertical.parts.root.resolve(null);
    expect((other.vertical, other.disabled), (true, true));
  });

  test(
    'a disabled menubar still renders one tab stop, on its first trigger',
    () {
      final bar = MenubarController(entries(), disabled: true);
      addTearDown(bar.dispose);
      expect(bar.active, 'file');
      final instance = menubarPrimitive.create(
        SdkMenubarOptions.declarative(
          id: 'm',
          entries: entries(),
          disabled: true,
        ),
      );
      addTearDown(instance.dispose);
      expect(instance.parts.root.resolve(null).active, 'file');
    },
  );

  test(
    'it tracks the open menu, and a stale close leaves another menu open',
    () {
      final list = entries();
      final file = list[0].menu, edit = list[1].menu;
      final bar = MenubarController(list);
      addTearDown(bar.dispose);
      file.setOpen(true);
      expect(bar.open, 'file');
      edit.setOpen(true);
      file.setOpen(false);
      expect(bar.open, 'edit');
      expect(edit.open, isTrue);
      edit.setOpen(false);
      expect(bar.open, isNull);
    },
  );

  test('moving starts from the open menu, whichever trigger took focus', () {
    final list = entries()
      ..add(MenubarEntry('view', 'View', SdkMenuController(const [])));
    final bar = MenubarController(list);
    addTearDown(bar.dispose);
    bar.activate('view', openMenu: true);
    bar.move(-1);
    // The menu that closed gives focus back to its trigger.
    bar.activate('view');
    bar.move(-1);
    expect(bar.open, 'file');
  });
}
