import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('shortcut handlers retain their source across async actions', () async {
    const press = ShortcutPress('r');
    final registry = SdkShortcutRegistry();
    final actions = <Future<ChangeSource>>[];
    registry.register(
      ShortcutBinding('r', () {
        actions.add(Future.microtask(() => currentChangeSource));
      }),
    );
    registry.dispatch(press, apple: false);
    registry.dispatch(press, apple: false, source: ChangeSource.programmatic);
    withChangeSource(
      ChangeSource.agent,
      () => registry.dispatch(press, apple: false),
    );
    expect(await Future.wait(actions), [
      ChangeSource.keyboard,
      ChangeSource.programmatic,
      ChangeSource.agent,
    ]);
  });
  test(
    'alternative shortcuts publish all keys and display the first chord',
    () {
      const redo = ' mod+shift+z\n mod+y ';
      expect(ariaKeyshortcuts(redo, apple: false), 'Control+Shift+Z Control+Y');
      expect(formatShortcut(redo, apple: true), '\u2066⇧⌘Z\u2069');
      expect(formatShortcut('   ', apple: true), '');
      expect(
        matchesShortcut(
          const ShortcutPress('y', control: true),
          redo,
          apple: false,
        ),
        isTrue,
      );
      expect(
        matchesShortcut(
          const ShortcutPress('z', control: true),
          redo,
          apple: false,
        ),
        isFalse,
      );
      expect(
        matchesToastShortcut(
          const ShortcutPress('F6', inInput: true),
          'F6',
          apple: false,
        ),
        isTrue,
      );
      expect(
        matchesToastShortcut(
          const ShortcutPress('j', inInput: true),
          'j ctrl+j',
          apple: false,
        ),
        isFalse,
      );
    },
  );

  test('closed menu shortcuts honor vetoes and skip disabled subtrees', () {
    final registry = SdkShortcutRegistry();
    var veto = true;
    const item = MenuEntry(
      'pin',
      'Pin',
      kind: MenuEntryKind.checkbox,
      shortcut: 'alt+p',
    );
    final menu = SdkMenuController(
      [
        item,
        const MenuEntry(
          'hidden',
          'Hidden',
          kind: MenuEntryKind.submenu,
          disabled: true,
          children: [MenuEntry('run', 'Run', shortcut: 'j')],
        ),
      ],
      onCheckedChange: (_, event) {
        expect(event.reason, MenuReason.shortcut);
        if (veto) event.cancel();
      },
    );
    final stop = menu.registerShortcuts(registry);
    expect(registry.active.length, 1);
    const press = ShortcutPress('p', alt: true);
    registry.dispatch(press, apple: false);
    expect(menu.checked(item), false);
    veto = false;
    registry.dispatch(press, apple: false);
    expect(menu.open, false);
    expect(menu.checked(item), true);
    stop();
    expect(registry.active, isEmpty);
  });
  test('platform display, physical keys, scopes and typing exclusions', () {
    expect(
      formatShortcut('mod+shift+alt+ctrl+k', apple: true),
      '\u2066⌃⌥⇧⌘K\u2069',
    );
    expect(ariaKeyshortcuts('mod+shift+k', apple: true), 'Meta+Shift+K');
    expect(formatShortcut('mod+k', apple: false), '\u2066Ctrl+K\u2069');
    expect(
      matchesShortcut(
        const ShortcutPress('˜', code: 'KeyN', alt: true),
        'alt+n',
        apple: true,
      ),
      true,
    );
    expect(
      matchesShortcut(
        const ShortcutPress('m', code: 'KeyN', alt: true),
        'alt+n',
        apple: true,
      ),
      false,
    );
    expect(
      matchesShortcut(const ShortcutPress('?', shift: true), '?', apple: false),
      true,
    );
    final registry = SdkShortcutRegistry();
    var hits = 0;
    final remove = registry.register(
      ShortcutBinding('j', () => hits++, scope: 'list'),
    );
    expect(registry.dispatch(const ShortcutPress('j'), apple: false), false);
    registry.setScope('list', true);
    expect(
      registry.dispatch(const ShortcutPress('j', inInput: true), apple: false),
      false,
    );
    expect(
      registry.dispatch(const ShortcutPress('j', repeat: true), apple: false),
      false,
    );
    expect(registry.dispatch(const ShortcutPress('j'), apple: false), true);
    remove();
    expect(registry.dispatch(const ShortcutPress('j'), apple: false), false);
    expect(hits, 1);
  });
}
