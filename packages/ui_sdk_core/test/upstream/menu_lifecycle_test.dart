import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream menu-lifecycle.test.ts cases.
void main() {
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group("a data menu item's shortcut while the menu is closed", () {
    ({SdkMenuController menu, bool Function() press}) dataMenu(
      FutureOr<void> Function(String) onAction,
    ) {
      final menu = SdkMenuController(const [
        MenuEntry('save', 'Save', shortcut: 'mod+s'),
      ], onAction: onAction);
      addTearDown(menu.dispose);
      final registry = SdkShortcutRegistry();
      menu.registerShortcuts(registry);
      return (
        menu: menu,
        press: () => registry.dispatch(
          const ShortcutPress('s', control: true),
          apple: false,
        ),
      );
    }

    test('waits for a pending action before running it again', () async {
      final done = Completer<void>();
      var calls = 0;
      final m = dataMenu((_) {
        calls++;
        return done.future;
      });
      m.press();
      m.press();
      expect(calls, 1);
      expect(m.menu.pending('save'), isTrue);
      done.complete();
      await settle();
      expect(m.menu.pending('save'), isFalse);
      m.press();
      expect(calls, 2);
    });

    test('keeps a rejected action from going unhandled', () async {
      final unhandled = <Object>[];
      await runZonedGuarded(() async {
        final m = dataMenu((_) => Future<void>.error(StateError('offline')));
        m.press();
        await settle();
        await settle();
        expect(m.menu.error('save'), isA<StateError>());
      }, (error, _) => unhandled.add(error));
      expect(unhandled, isEmpty);
    });
  });

  group('a menubar menu that refuses to close', () {
    test('keeps focus off a disabled trigger an arrow key moves to', () {
      final file = SdkMenuController(
        const [MenuEntry('new', 'New')],
        onOpenChange: (change) {
          if (!change.value) change.cancel();
        },
      );
      final edit = SdkMenuController(const [MenuEntry('undo', 'Undo')]);
      final bar = MenubarController([
        MenubarEntry('file', 'File', file),
        MenubarEntry('edit', 'Edit', edit, disabled: true),
      ]);
      addTearDown(bar.dispose);
      bar.activate('file', openMenu: true);
      expect(file.open, isTrue);
      bar.move(1);
      expect(file.open, isTrue);
      expect(edit.open, isFalse);
      expect(bar.active, 'file');
    });
  });
}
