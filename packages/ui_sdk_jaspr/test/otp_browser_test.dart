@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('password manager badge reserves space while the editor is focused', (
    tester,
  ) async {
    tester.pumpComponent(
      SdkOtpInput(id: 'code', label: 'Code', controller: OtpController()),
    );
    await pumpEventQueue();
    final input = web.document.getElementById('code') as web.HTMLInputElement;
    input.focus();
    expect(web.document.activeElement, input);
    // An inactive Firefox test window updates activeElement without delivering focus.
    if (!web.document.hasFocus()) input.dispatchEvent(web.FocusEvent('focus'));
    final badge = web.document.createElement('com-1password-button');
    web.document.body!.appendChild(badge);
    try {
      await pumpEventQueue();
      expect(
        input.style.width,
        contains('40px'),
        reason:
            'focus=${web.document.activeElement?.id} view=${web.window.innerWidth} right=${input.parentElement!.getBoundingClientRect().right} focused=${input.parentElement!.hasAttribute('data-focused')}',
      );
      badge.remove();
      await pumpEventQueue();
      expect(input.style.width, '100%');
    } finally {
      badge.remove();
    }
  });
}
