@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored color picker submits and follows its value', (
    tester,
  ) async {
    late ColorPickerApi api;
    tester.pumpComponent(
      form(id: 'form', [
        SdkPrimitive(
          definition: colorPickerPrimitive,
          options: const SdkColorPickerOptions.declarative(
            id: 'tint',
            name: 'tint',
            defaultValue: '#ff0000',
          ),
          builder: (instance) {
            api = instance.api;
            return const SdkColorPickerPart();
          },
        ),
      ]),
    );
    await pumpEventQueue();
    final owner = web.document.getElementById('form') as web.HTMLFormElement;
    expect(web.FormData(owner).get('tint') as String?, '#ff0000');
    expect(api.setValue('#336699'), isTrue);
    await pumpEventQueue();
    expect(web.FormData(owner).get('tint') as String?, '#336699');
    final text =
        web.document.getElementById('tint-text') as web.HTMLInputElement;
    expect(text.value, '#336699');
  });
}
