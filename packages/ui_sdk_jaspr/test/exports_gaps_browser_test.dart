@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Upstream core exports that had no Dart counterpart: isRTL,
// supportsTopLayer, and setPlatform with isApple.

void main() {
  tearDown(() => setPlatform(null));

  group('isRTL', () {
    test('reads the computed direction of an element', () {
      final rtl = web.document.createElement('div')..setAttribute('dir', 'rtl');
      final inner = web.document.createElement('span');
      rtl.append(inner);
      final ltr = web.document.createElement('div');
      web.document.body!
        ..append(rtl)
        ..append(ltr);
      addTearDown(() {
        rtl.remove();
        ltr.remove();
      });
      expect(isRtl(rtl), isTrue);
      expect(isRtl(inner), isTrue);
      expect(isRtl(ltr), isFalse);
      expect(isRtl(null), isFalse);
    });
  });

  test('supportsTopLayer is true where the popover attribute is known', () {
    expect(supportsTopLayer(), isTrue);
  });

  group('setPlatform', () {
    test('overrides platform detection for isApple', () {
      setPlatform(ShortcutPlatform.apple);
      expect(isApple(), isTrue);
      setPlatform(ShortcutPlatform.other);
      expect(isApple(), isFalse);
    });

    testClient('shortcut labels follow the platform it sets', (tester) async {
      setPlatform(ShortcutPlatform.apple);
      tester.pumpComponent(div(id: 'keys', [const SdkShortcutKeys('mod+k')]));
      await pumpEventQueue();
      final apple = web.document.getElementById('keys')!.textContent;
      // The label is wrapped in bidi isolates.
      expect(apple, contains('⌘K'));
      expect(apple, isNot(contains('Ctrl')));
    });

    testClient('shortcut labels read Ctrl on other platforms', (tester) async {
      setPlatform(ShortcutPlatform.other);
      tester.pumpComponent(div(id: 'keys', [const SdkShortcutKeys('mod+k')]));
      await pumpEventQueue();
      expect(
        web.document.getElementById('keys')!.textContent,
        contains('Ctrl+K'),
      );
    });
  });
}
