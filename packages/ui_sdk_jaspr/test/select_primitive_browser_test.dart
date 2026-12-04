@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored select opens, chooses and submits', (tester) async {
    tester.pumpComponent(
      form(id: 'form', [
        SdkPrimitive(
          definition: selectPrimitive,
          options: const SdkSelectOptions.declarative(
            id: 'fruit',
            name: 'fruit',
            placeholder: 'Pick',
            items: [SelectOption('a', 'Apple'), SelectOption('b', 'Banana')],
          ),
          builder: (_) => const SdkSelectPart(),
        ),
      ]),
    );
    await pumpEventQueue();
    final trigger =
        web.document.querySelector('[role=combobox]') as web.HTMLElement;
    trigger.focus();
    trigger.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(
          key: 'ArrowDown',
          bubbles: true,
          cancelable: true,
        ),
      ),
    );
    await pumpEventQueue();
    expect(trigger.getAttribute('aria-expanded'), 'true');
    final options = web.document.querySelectorAll('[role=option]');
    expect(options.length, 2);
    (options.item(1) as web.HTMLElement).click();
    await pumpEventQueue();
    final owner = web.document.getElementById('form') as web.HTMLFormElement;
    expect(web.FormData(owner).get('fruit') as String?, 'b');
    expect(trigger.getAttribute('aria-expanded'), 'false');
  });
}
