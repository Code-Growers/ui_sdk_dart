import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream shortcut-keys.test.ts: several keys for one shortcut,
/// and `allowInInput`. A press in a text field is a [ShortcutPress] with
/// `inInput: true`; `dispatch` returns whether a shortcut took the press (the
/// renderer prevents its default then).
void main() {
  String plain(String text) => text.replaceAll(RegExp('[\u2066\u2069]'), '');

  List<String> printed(void Function() body) {
    final lines = <String>[];
    runZoned(
      body,
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => lines.add(line),
      ),
    );
    return lines;
  }

  test('one registration runs for each of its shortcuts', () {
    final set = SdkShortcutRegistry();
    var redo = 0;
    set.register(ShortcutBinding('ctrl+shift+z ctrl+y', () => redo++));
    set.dispatch(
      const ShortcutPress('z', code: 'KeyZ', control: true, shift: true),
      apple: false,
    );
    set.dispatch(
      const ShortcutPress('y', code: 'KeyY', control: true),
      apple: false,
    );
    set.dispatch(
      const ShortcutPress('z', code: 'KeyZ', control: true),
      apple: false,
    );
    expect(redo, 2);
  });

  test(
    'a hint shows the first of several shortcuts, and aria-keyshortcuts lists them all',
    () {
      expect(
        plain(formatShortcut('mod+shift+z mod+y', apple: false)),
        'Ctrl+Shift+Z',
      );
      expect(
        ariaKeyshortcuts('mod+shift+z mod+y', apple: false),
        'Control+Shift+Z Control+Y',
      );
      expect(plain(formatShortcut(' mod+y', apple: false)), 'Ctrl+Y');
      expect(
        ariaKeyshortcuts('mod+z\n  mod+y ', apple: false),
        'Control+Z Control+Y',
      );
      final set = SdkShortcutRegistry();
      set.register(ShortcutBinding('delete backspace', () {}));
      final binding = set.active.first;
      expect(binding.keys, 'delete backspace');
      expect(ariaKeyshortcuts(binding.keys, apple: false), 'Delete Backspace');
    },
  );

  test(
    'of several shortcuts, only the ones with Command, Control or Option run in a text field',
    () {
      final set = SdkShortcutRegistry();
      var find = 0;
      set.register(ShortcutBinding('/ ctrl+f', () => find++));
      expect(
        set.dispatch(
          const ShortcutPress('/', code: 'Slash', inInput: true),
          apple: false,
        ),
        isFalse,
      );
      expect(
        set.dispatch(
          const ShortcutPress('f', code: 'KeyF', control: true, inInput: true),
          apple: false,
        ),
        isTrue,
      );
      expect(find, 1);
    },
  );

  test(
    'allowInInput false keeps a shortcut with Control out of text fields',
    () {
      final set = SdkShortcutRegistry();
      var undo = 0;
      set.register(
        ShortcutBinding('ctrl+z', () => undo++, allowInInput: false),
      );
      expect(
        set.dispatch(
          const ShortcutPress('z', code: 'KeyZ', control: true, inInput: true),
          apple: false,
        ),
        isFalse,
      );
      expect(undo, 0);
      expect(
        set.dispatch(
          const ShortcutPress('z', code: 'KeyZ', control: true),
          apple: false,
        ),
        isTrue,
      );
      expect(undo, 1);
    },
  );

  test(
    "allowInInput modifier is the default: Control runs in a text field and a plain key doesn't",
    () {
      // Dart's `allowInInput: null` is upstream's "modifier".
      final set = SdkShortcutRegistry();
      var save = 0, next = 0;
      set.register(ShortcutBinding('ctrl+s', () => save++));
      set.register(ShortcutBinding('j', () => next++));
      set.dispatch(
        const ShortcutPress('s', code: 'KeyS', control: true, inInput: true),
        apple: false,
      );
      set.dispatch(
        const ShortcutPress('j', code: 'KeyJ', inInput: true),
        apple: false,
      );
      expect(save, 1);
      expect(next, 0);
    },
  );

  test(
    'the same shortcut in two registrations warns, in whichever place each lists it',
    () {
      final set = SdkShortcutRegistry();
      expect(
        printed(() {
          set.register(ShortcutBinding('delete backspace', () {}));
          set.register(ShortcutBinding('mod+d', () {}));
        }),
        isEmpty,
      );
      expect(
        printed(() => set.register(ShortcutBinding('backspace', () {}))),
        hasLength(1),
      );
    },
  );
}
