@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored command palette filters and runs', (tester) async {
    final ran = <String>[];
    tester.pumpComponent(
      SdkPrimitive(
        definition: commandPrimitive,
        options: SdkCommandOptions.declarative(
          id: 'cmd',
          items: const [
            CommandItem('copy', 'Copy'),
            CommandItem('paste', 'Paste'),
          ],
          onAction: ran.add,
        ),
        builder: (_) => const SdkCommandPart(),
      ),
    );
    await pumpEventQueue();
    final input =
        web.document.getElementById('cmd-search') as web.HTMLInputElement;
    input.value = 'pas';
    input.dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
    await pumpEventQueue();
    expect(web.document.getElementById('cmd-command-copy'), isNull);
    expect(input.getAttribute('aria-activedescendant'), 'cmd-command-paste');
    (web.document.getElementById('cmd-command-paste') as web.HTMLElement)
        .click();
    await pumpEventQueue();
    expect(ran, ['paste']);
  });
}
