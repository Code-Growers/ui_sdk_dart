import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream shortcuts.test.ts cases.
void main() {
  ShortcutPress key(
    String key, {
    String code = '',
    bool meta = false,
    bool ctrl = false,
    bool alt = false,
    bool shift = false,
  }) => ShortcutPress(
    key,
    code: code,
    meta: meta,
    control: ctrl,
    alt: alt,
    shift: shift,
  );
  String plain(String text) => text.replaceAll(RegExp('[\u2066\u2069]'), '');

  group('matching shortcuts', () {
    test(
      "a keydown with no key, like Chrome's autofill sends, matches nothing",
      () {
        expect(matchesShortcut(key(''), 'f6', apple: true), isFalse);
        expect(matchesShortcut(key(''), 'mod+k', apple: false), isFalse);
      },
    );

    test(
      'a symbol matches the character it types, whether or not the layout needs Shift for it',
      () {
        bool typed(ShortcutPress press, String shortcut) =>
            matchesShortcut(press, shortcut, apple: false);
        expect(typed(key('?', code: 'Slash', shift: true), '?'), isTrue);
        expect(typed(key('!', code: 'Digit1', shift: true), '!'), isTrue);
        expect(typed(key('!', code: 'Slash'), '!'), isTrue);
        expect(typed(key('?', code: 'Slash', shift: true), 'shift+?'), isTrue);
        expect(typed(key('!', code: 'Slash'), 'shift+!'), isFalse);
        expect(
          typed(key('?', code: 'Slash', shift: true, ctrl: true), '?'),
          isFalse,
        );
        expect(typed(key('A', code: 'KeyA', shift: true), 'a'), isFalse);
        expect(typed(key('Ä', code: 'Quote', shift: true), 'ä'), isFalse);
      },
    );

    test('letters match the typed key, case-insensitively', () {
      expect(
        matchesShortcut(
          key('n', code: 'KeyN', meta: true),
          'mod+n',
          apple: true,
        ),
        isTrue,
      );
      expect(
        matchesShortcut(
          key('N', code: 'KeyN', ctrl: true, shift: true),
          'mod+shift+n',
          apple: false,
        ),
        isTrue,
      );
    });

    test("the same keys parsed for one platform still match the other's", () {
      final command = key('k', code: 'KeyK', meta: true);
      final control = key('k', code: 'KeyK', ctrl: true);
      expect(matchesShortcut(command, 'mod+k', apple: true), isTrue);
      expect(matchesShortcut(command, 'mod+k', apple: false), isFalse);
      expect(matchesShortcut(control, 'mod+k', apple: false), isTrue);
      expect(matchesShortcut(control, 'mod+k', apple: true), isFalse);
    });

    test('Option shortcuts on a Mac match by physical key', () {
      expect(
        matchesShortcut(
          key('˜', code: 'KeyN', alt: true),
          'alt+n',
          apple: true,
        ),
        isTrue,
      );
      expect(
        matchesShortcut(
          key('Dead', code: 'KeyN', alt: true),
          'alt+n',
          apple: true,
        ),
        isTrue,
      );
      expect(
        matchesShortcut(
          key('¡', code: 'Digit1', alt: true),
          'alt+1',
          apple: true,
        ),
        isTrue,
      );
    });

    test('punctuation with Option or Shift matches by physical key', () {
      bool pressed(ShortcutPress press, String shortcut, [bool apple = true]) =>
          matchesShortcut(press, shortcut, apple: apple);
      expect(pressed(key('≤', code: 'Comma', alt: true), 'alt+,'), isTrue);
      expect(pressed(key('≥', code: 'Period', alt: true), 'alt+.'), isTrue);
      expect(pressed(key('÷', code: 'Slash', alt: true), 'alt+/'), isTrue);
      expect(
        pressed(key('<', code: 'Comma', shift: true), 'shift+,', false),
        isTrue,
      );
      expect(
        pressed(key('>', code: 'Period', shift: true), 'shift+.', false),
        isTrue,
      );
      expect(
        pressed(
          key('<', code: 'Comma', meta: true, shift: true),
          'mod+shift+,',
        ),
        isTrue,
      );
      expect(
        pressed(key('≤', code: 'Comma', meta: true, alt: true), 'mod+alt+,'),
        isTrue,
      );
      expect(
        pressed(key('¯', code: 'Comma', alt: true, shift: true), 'alt+,'),
        isFalse,
      );
      expect(
        pressed(key('Dead', code: 'Backquote', alt: true), 'alt+`'),
        isTrue,
      );
      expect(
        pressed(key('_', code: 'Slash', shift: true), 'shift+/', false),
        isFalse,
      );
      expect(pressed(key('<', code: 'Comma', shift: true), '<'), isTrue);
      expect(pressed(key('<', code: 'Comma', shift: true), ','), isFalse);
      expect(pressed(key(';', code: 'Comma'), ','), isFalse);
      expect(pressed(key('w', code: 'Comma', alt: true), 'alt+,'), isFalse);
      expect(
        pressed(key('<', code: 'IntlBackslash'), 'shift+,', false),
        isFalse,
      );
    });

    test('other alphabets match by physical key', () {
      expect(
        matchesShortcut(
          key('т', code: 'KeyN', ctrl: true),
          'mod+n',
          apple: false,
        ),
        isTrue,
      );
    });

    test(
      'a Latin letter matches by what it types, so other layouts keep their letters',
      () {
        expect(
          matchesShortcut(
            key('q', code: 'KeyA', ctrl: true),
            'mod+a',
            apple: false,
          ),
          isFalse,
        );
        expect(
          matchesShortcut(
            key('a', code: 'KeyQ', ctrl: true),
            'mod+a',
            apple: false,
          ),
          isTrue,
        );
      },
    );

    test('shifted digits match by physical key', () {
      expect(
        matchesShortcut(
          key('!', code: 'Digit1', shift: true),
          'shift+1',
          apple: false,
        ),
        isTrue,
      );
    });

    test('other keys match by name, with aliases', () {
      expect(
        matchesShortcut(
          key('Backspace', code: 'Backspace', meta: true),
          'mod+backspace',
          apple: true,
        ),
        isTrue,
      );
      expect(matchesShortcut(key('Escape'), 'esc', apple: true), isTrue);
      expect(
        matchesShortcut(key('ArrowUp', alt: true), 'alt+up', apple: true),
        isTrue,
      );
      expect(
        matchesShortcut(
          key(' ', code: 'Space', ctrl: true),
          'ctrl+space',
          apple: true,
        ),
        isTrue,
      );
      expect(
        matchesShortcut(
          key('/', code: 'Slash', meta: true),
          'mod+/',
          apple: true,
        ),
        isTrue,
      );
    });

    test('modifiers must match exactly', () {
      expect(
        matchesShortcut(
          key('n', code: 'KeyN', meta: true, shift: true),
          'mod+n',
          apple: true,
        ),
        isFalse,
      );
      expect(
        matchesShortcut(key('n', code: 'KeyN'), 'mod+n', apple: true),
        isFalse,
      );
      expect(
        matchesShortcut(
          key('m', code: 'KeyM', meta: true),
          'mod+n',
          apple: true,
        ),
        isFalse,
      );
    });
  });

  group('formatting shortcuts', () {
    test(
      'Apple platforms order modifiers as Control, Option, Shift, Command',
      () {
        expect(plain(formatShortcut('mod+shift+o', apple: true)), '⇧⌘O');
        expect(plain(formatShortcut('shift+mod+o', apple: true)), '⇧⌘O');
        expect(plain(formatShortcut('mod+alt+i', apple: true)), '⌥⌘I');
        expect(plain(formatShortcut('mod+ctrl+f', apple: true)), '⌃⌘F');
        expect(
          plain(formatShortcut('shift+alt+ctrl+mod+k', apple: true)),
          '⌃⌥⇧⌘K',
        );
        expect(
          plain(formatShortcut('mod+shift+o', apple: false)),
          'Ctrl+Shift+O',
        );
      },
    );

    test('Apple platforms show glyphs', () {
      String f(String s) => plain(formatShortcut(s, apple: true));
      // Dart follows upstream 21919d1 (after the pin): Apple modifier order,
      // where the pinned test expects the authored order '⌘⇧N'.
      expect(f('mod+shift+n'), '⇧⌘N');
      expect(f('mod+n'), '⌘N');
      expect(f('alt+n'), '⌥N');
      expect(f('mod+backspace'), '⌘⌫');
      expect(f('delete'), '⌦');
      expect(f('shift+enter'), '⇧↩');
      expect(f('esc'), '⎋');
      expect(f('ctrl+tab'), '⌃⇥');
      expect(f('alt+up'), '⌥↑');
      expect(f('mod+down'), '⌘↓');
      expect(f('mod+left'), '⌘←');
      expect(f('mod+right'), '⌘→');
      expect(f('ctrl+space'), '⌃␣');
    });

    test('other platforms show readable names', () {
      String f(String s) => plain(formatShortcut(s, apple: false));
      expect(f('mod+n'), 'Ctrl+N');
      expect(f('mod+backspace'), 'Ctrl+Backspace');
      expect(f('delete'), 'Del');
      expect(f('shift+enter'), 'Shift+Enter');
      expect(f('esc'), 'Esc');
      expect(f('ctrl+tab'), 'Ctrl+Tab');
      expect(f('alt+up'), 'Alt+Up');
      expect(f('ctrl+space'), 'Ctrl+Space');
    });

    test(
      "the text is isolated left to right, so right-to-left layouts don't reorder it",
      () {
        expect(formatShortcut('mod+n', apple: true), '\u2066⌘N\u2069');
        expect(formatShortcut('mod+n', apple: false), '\u2066Ctrl+N\u2069');
      },
    );

    test('aria-keyshortcuts uses standard key names', () {
      expect(ariaKeyshortcuts('mod+backspace', apple: true), 'Meta+Backspace');
      expect(ariaKeyshortcuts('option+esc', apple: false), 'Alt+Escape');
      expect(ariaKeyshortcuts('cmd+up', apple: false), 'Meta+ArrowUp');
      expect(ariaKeyshortcuts('shift+space', apple: true), 'Shift+Space');
    });

    test('a shortcut with no keys formats as nothing', () {
      for (final apple in [true, false]) {
        expect(formatShortcut('', apple: apple), '');
        expect(ariaKeyshortcuts('', apple: apple), '');
      }
    });
  });

  group('the shortcut manager', () {
    test(
      'shortcuts with Command, Control or Option run in text fields, plain keys don\'t',
      () {
        bool inField(String keys) {
          final registry = SdkShortcutRegistry()
            ..register(ShortcutBinding(keys, () {}));
          final parts = keys.split('+');
          final press = ShortcutPress(
            parts.last,
            meta: parts.contains('mod'),
            alt: parts.contains('alt'),
            control: parts.contains('ctrl'),
            shift: parts.contains('shift'),
            inInput: true,
          );
          return registry.match(press, apple: true) != null;
        }

        expect(inField('mod+k'), isTrue);
        expect(inField('alt+n'), isTrue);
        expect(inField('ctrl+shift+p'), isTrue);
        expect(inField('/'), isFalse);
        expect(inField('shift+g'), isFalse);
      },
    );

    test('list() describes what would run now, formatted for the platform', () {
      final set = SdkShortcutRegistry();
      final off = set.register(
        ShortcutBinding('mod+k', () {}, description: 'Search'),
      );
      set.register(ShortcutBinding('mod+s', () {}, scope: 'editor'));
      set.register(ShortcutBinding('g', () {}, when: () => false));
      expect(set.active.map((b) => b.keys), ['mod+k']);
      final search = set.active.single;
      expect(search.description, 'Search');
      expect(ariaKeyshortcuts(search.keys, apple: false), 'Control+K');
      expect(plain(formatShortcut(search.keys, apple: true)), '⌘K');
      set.setScope('editor', true);
      expect(set.active.map((b) => b.keys), ['mod+k', 'mod+s']);
      off();
      expect(set.active.map((b) => b.keys), ['mod+s']);
    });

    List<String> printed(void Function() body) {
      final lines = <String>[];
      runZoned(
        body,
        zoneSpecification: ZoneSpecification(
          print: (_, __, ___, line) => lines.add(line),
        ),
      );
      return lines;
    }

    test('registering the same keys twice in one scope warns', () {
      final set = SdkShortcutRegistry();
      expect(
        printed(() {
          set.register(ShortcutBinding('mod+k', () {}));
          set.register(ShortcutBinding('Meta+K', () {}, scope: 'other'));
        }),
        isEmpty,
      );
      expect(
        printed(() => set.register(ShortcutBinding('mod+k', () {}))),
        hasLength(1),
      );
    });

    test(
      "the same keys registered with a condition don't warn, since the condition picks one",
      () {
        final set = SdkShortcutRegistry();
        expect(
          printed(() {
            set.register(ShortcutBinding('mod+k', () {}));
            set.register(ShortcutBinding('mod+k', () {}, when: () => true));
          }),
          isEmpty,
        );
      },
    );
  });
}
