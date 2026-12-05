import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream shortcut-repeat.test.ts cases.
void main() {
  bool press(SdkShortcutRegistry set, bool repeat) => set.dispatch(
    ShortcutPress('j', code: 'KeyJ', repeat: repeat),
    apple: false,
  );

  test('a held key runs only a shortcut that opts into repeat', () {
    final set = SdkShortcutRegistry();
    var once = 0, held = 0;
    final off = set.register(ShortcutBinding('j', () => once++));
    press(set, false);
    expect(press(set, true), isFalse);
    expect(once, 1);
    off();
    set.register(ShortcutBinding('j', () => held++, repeat: true));
    press(set, false);
    expect(press(set, true), isTrue);
    expect(held, 2);
  });

  test(
    "a held key doesn't fall through to an older shortcut that the newer one replaced",
    () {
      final set = SdkShortcutRegistry();
      var older = 0, newer = 0;
      set.register(ShortcutBinding('j', () => older++, repeat: true));
      set.register(ShortcutBinding('j', () => newer++, when: () => true));
      press(set, false);
      expect(press(set, true), isFalse);
      press(set, true);
      expect(newer, 1);
      expect(older, 0);
    },
  );
}
