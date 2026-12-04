@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  const items = [SelectOption('ada', 'Ada'), SelectOption('alan', 'Alan')];

  void type(web.HTMLInputElement input, String text) {
    input.value = text;
    input.dispatchEvent(
      web.InputEvent(
        'input',
        web.InputEventInit(inputType: 'insertText', data: text, bubbles: true),
      ),
    );
  }

  testClient('an authored combobox filters, chooses and submits', (
    tester,
  ) async {
    tester.pumpComponent(
      form(id: 'form', [
        SdkPrimitive(
          definition: comboboxPrimitive,
          options: const SdkComboboxOptions.declarative(
            id: 'who',
            name: 'who',
            items: items,
          ),
          builder: (_) => const SdkComboboxPart(),
        ),
      ]),
    );
    await pumpEventQueue();
    final input =
        web.document.getElementById('who-input') as web.HTMLInputElement;
    input.focus();
    type(input, 'al');
    await pumpEventQueue();
    expect(input.getAttribute('aria-expanded'), 'true');
    final options = web.document.querySelectorAll('[role=option]');
    expect(options.length, 1);
    (options.item(0) as web.HTMLElement).click();
    await pumpEventQueue();
    final owner = web.document.getElementById('form') as web.HTMLFormElement;
    expect(web.FormData(owner).get('who') as String?, 'alan');
  });

  testClient('an authored autocomplete completes its text', (tester) async {
    tester.pumpComponent(
      SdkPrimitive(
        definition: autocompletePrimitive,
        options: const SdkAutocompleteOptions.declarative(
          id: 'q',
          items: items,
        ),
        builder: (_) => const SdkAutocompletePart(),
      ),
    );
    await pumpEventQueue();
    final input =
        web.document.getElementById('q-input') as web.HTMLInputElement;
    input.focus();
    type(input, 'ad');
    await pumpEventQueue();
    final options = web.document.querySelectorAll('[role=option]');
    (options.item(0) as web.HTMLElement).click();
    await pumpEventQueue();
    expect(input.value, 'Ada');
  });
}
