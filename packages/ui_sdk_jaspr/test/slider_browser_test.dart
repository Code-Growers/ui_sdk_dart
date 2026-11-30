@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'native range adjustment, external form reset and disabled fieldset',
    (tester) async {
      final changes = <SliderChange>[];
      final controller = SliderController(
        initial: [20, 80],
        onCommit: changes.add,
      );
      tester.pumpComponent(
        div([
          form(id: 'prices', []),
          fieldset(id: 'group', [
            SdkSlider(
              id: 'price',
              controller: controller,
              thumbInputId: 'minimum',
              thumbLabel: (i) => 'Price $i',
              name: 'range',
              form: 'prices',
              showValue: true,
            ),
          ]),
        ]),
      );
      await pumpEventQueue();
      final first =
          web.document.getElementById('minimum') as web.HTMLInputElement;
      final formElement =
          web.document.getElementById('prices') as web.HTMLFormElement;
      final hidden =
          web.document.querySelector('input[name=range]')
              as web.HTMLInputElement;
      expect(first.type, 'range');
      first.value = '35';
      first.dispatchEvent(web.Event('input'));
      await pumpEventQueue();
      expect(controller.values, [35, 80]);
      expect(changes.single.reason, SliderReason.accessibilityAdjust);
      expect(hidden.value, '35/80');
      expect(web.document.querySelector('output')!.textContent, '35 – 80');
      formElement.reset();
      await pumpEventQueue();
      expect(controller.values, [20, 80]);
      expect(first.value, '20');
      expect(hidden.value, '20/80');
      web.document.getElementById('group')!.setAttribute('disabled', '');
      first.value = '45';
      first.dispatchEvent(web.Event('input'));
      expect(controller.values, [20, 80]);
      expect(first.value, '20');
    },
  );
}
