@TestOn('vm')
library;

import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/src/dom_tree.dart' show toLocale, userLocale;
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  test('is undefined on the server', () {
    expect(userLocale(), isNull);
    expect(toLocale('en-US'), isNull);
  });

  // A value's labels join in English on the server, whatever the page's
  // language, so the first client render can match it.
  testServer("a Select's value joins its labels in English on the server", (
    tester,
  ) async {
    tester.pumpComponent(
      SdkSelect(
        id: 'fruit',
        label: 'Fruit',
        placeholder: 'Choose',
        controller: SelectController(
          const [
            SelectOption('apple', 'Apple'),
            SelectOption('banana', 'Banana'),
            SelectOption('orange', 'Orange'),
          ],
          multiple: true,
          initialValues: const ['apple', 'banana', 'orange'],
        ),
        maxLabels: 1,
        getMoreLabel: (count) => '$count más',
      ),
    );
    final response = await tester.request('/');
    expect(response.body, contains('Apple and 2 más'));
  });

  // form-ssr.test.tsx
  testServer(
    "an autoResize textarea sizes to its text before the page runs, beside the author's style",
    (tester) async {
      tester.pumpComponent(
        SdkInput(
          id: 'note',
          multiline: true,
          autoResize: true,
          controller: InputController(initial: 'Hello'),
          attributes: const {'style': 'min-height:40px'},
        ),
      );
      final response = await tester.request('/');
      expect(
        response.body,
        contains('style="min-height:40px;field-sizing:content"'),
      );
    },
  );
}
