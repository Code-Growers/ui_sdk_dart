@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/testing.dart' show settle;
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

import 'focus_fixture.dart';

void main() {
  Future<(web.HTMLInputElement, OtpController)> mountCode(
    ClientTester tester,
    String value,
  ) async {
    final c = OtpController(length: 6, initial: value);
    tester.pumpComponent(SdkOtpInput(id: 'code', label: 'Code', controller: c));
    await settle();
    final input = web.document.getElementById('code') as web.HTMLInputElement;
    focusOn(input);
    await settle();
    return (input, c);
  }

  Future<(int?, int?)> caret(web.HTMLInputElement input, int at) async {
    input.setSelectionRange(at, at);
    await settle();
    return (input.selectionStart, input.selectionEnd);
  }

  testClient('a caret inside the code selects the character after it', (
    tester,
  ) async {
    final (input, c) = await mountCode(tester, '1234');
    expect(c.selection, (start: 4, end: 4));
    expect(await caret(input, 0), (0, 1));
    expect(c.selection, (start: 0, end: 1));
    expect(await caret(input, 2), (2, 3));
    expect(c.selection, (start: 2, end: 3));
    // After the code, while it isn't full, the caret stays for the next one.
    expect(await caret(input, 4), (4, 4));
  });

  testClient('a caret at the end of a full code selects its last character', (
    tester,
  ) async {
    final (input, c) = await mountCode(tester, '123456');
    expect(c.selection, (start: 5, end: 6));
    expect(await caret(input, 0), (0, 1));
    expect(await caret(input, 6), (5, 6));
    expect(c.selection, (start: 5, end: 6));
  });
}
