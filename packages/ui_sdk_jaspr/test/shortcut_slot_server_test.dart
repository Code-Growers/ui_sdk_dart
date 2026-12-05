@TestOn('vm')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  // shortcut-slot.test.ts
  testServer(
    'shows the keys with neutral names until the client binds, hidden from screen readers',
    (tester) async {
      tester.pumpComponent(
        div([
          const SdkShortcutKeys('mod+k'),
          SdkPopover<void, void>(
            id: 'p',
            label: 'Search',
            trigger: 'Search',
            triggerShortcut: 'mod+k',
            showShortcut: true,
            controller: PopoverController<void, void>(),
            content: (_) => div([]),
          ),
        ]),
      );
      final result = await tester.request('/');
      final neutral = formatShortcut('mod+k', apple: false);
      expect(neutral, isNot(formatShortcut('mod+k', apple: true)));
      for (final slot in ['shortcut', 'popover-shortcut']) {
        final keys = result.document!.querySelector('[data-slot=$slot]')!;
        expect(keys.text, neutral, reason: slot);
        expect(keys.attributes['aria-hidden'], 'true', reason: slot);
      }
    },
  );
}
