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

    ({void Function(ChangeSource) press, List<ActionDetails> heard})
    withDetails() {
      final heard = <ActionDetails>[];
      final menu = SdkMenuController(const [
        MenuEntry('save', 'Save', shortcut: 'mod+s'),
      ], onActionWithDetails: (_, details) => heard.add(details));
      addTearDown(menu.dispose);
      final registry = SdkShortcutRegistry();
      menu.registerShortcuts(registry);
      return (
        heard: heard,
        press: (source) => registry.dispatch(
          const ShortcutPress('s', control: true),
          apple: false,
          source: source,
        ),
      );
    }

    test("tells onAction a person's key press ran it", () async {
      final m = withDetails();
      m.press(ChangeSource.keyboard);
      await settle();
      expect(m.heard.single.input.event, isNull);
      expect(m.heard.single.source, ChangeSource.keyboard);
    });

    test('passes no event, as a closed menu has none', () async {
      final m = withDetails();
      m.press(ChangeSource.programmatic);
      await settle();
      expect(m.heard.single.input.event, isNull);
      expect(m.heard.single.source, ChangeSource.programmatic);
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
  group('a submenu that refuses to close', () {
    ({SdkMenuController root, List<SubmenuCloseReason> asked}) tree(
      SubmenuCloseReason refuse,
    ) {
      final asked = <SubmenuCloseReason>[];
      final root = SdkMenuController(
        const [
          MenuEntry(
            'share',
            'Share',
            kind: MenuEntryKind.submenu,
            children: [MenuEntry('email', 'Email')],
          ),
          MenuEntry(
            'export',
            'Export',
            kind: MenuEntryKind.submenu,
            children: [MenuEntry('pdf', 'PDF')],
          ),
          MenuEntry('copy', 'Copy'),
        ],
        initialOpen: true,
        onSubmenuClose: (submenu, change) {
          asked.add(change.reason);
          if (submenu == 'share' && change.reason == refuse) change.cancel();
        },
      );
      addTearDown(root.dispose);
      root.enter('share');
      return (root: root, asked: asked);
    }

    test('keeps a sibling from opening beside it', () {
      final (:root, asked: _) = tree(SubmenuCloseReason.submenuSwitch);
      expect(root.address(0, 'export') && root.enter('export'), isFalse);
      expect(root.path, ['share']);
    });

    test('keeps the highlight on its trigger', () {
      final (:root, asked: _) = tree(SubmenuCloseReason.submenuSwitch);
      expect(root.address(0, 'copy'), isFalse);
      expect(root.path, ['share']);
      expect(root.active, 'email');
    });

    test(
      'keeps the pointer resting on another item from moving the highlight',
      () {
        final (:root, :asked) = tree(SubmenuCloseReason.submenuSwitch);
        final pointer = MenuPointer(root);
        addTearDown(pointer.dispose);
        pointer.move(0, 'copy', (x: 1, y: 0));
        expect(root.path, ['share']);
        expect(root.active, 'email');
        expect(asked, [SubmenuCloseReason.submenuSwitch]);
      },
    );

    test('keeps its parent open', () {
      final (:root, asked: _) = tree(SubmenuCloseReason.parentClose);
      expect(root.close(), isFalse);
      expect(root.open, isTrue);
      expect(root.path, ['share']);
    });
  });
}
