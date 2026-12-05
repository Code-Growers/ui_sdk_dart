@TestOn('browser')
library;

import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/testing.dart' show settle;
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    "a slider's track draws its channel, and alpha keeps its transparency",
    (tester) async {
      tester.pumpComponent(
        SdkColorPicker(
          id: 'paint',
          label: 'Paint',
          controller: ColorPickerController(initial: '#ff0000'),
        ),
      );
      await settle();
      String style(String channel) => web.document
          .querySelector('#paint input[data-channel=$channel]')!
          .getAttribute('style')!;
      expect(
        style('hue'),
        contains(
          '--color-slider-background:linear-gradient(to right, hsl(0 100% 50%)',
        ),
      );
      expect(style('alpha'), contains('hsl(0 100% 50% / 0), hsl(0 100% 50%))'));
    },
  );

  testClient(
    'a swatch writes its color variable only when the value is a color',
    (tester) async {
      tester.pumpComponent(
        SdkColorPicker(
          id: 'paint',
          label: 'Paint',
          controller: ColorPickerController(),
          swatches: const ['rgb(0 0 255)', 'red;position:fixed;inset:0'],
        ),
      );
      await settle();
      final swatches = web.document.querySelectorAll(
        '#paint button[aria-pressed]',
      );
      expect(
        (swatches.item(0) as web.Element).getAttribute('style'),
        '--color-picker-color:rgb(0 0 255)',
      );
      expect((swatches.item(1) as web.Element).hasAttribute('style'), isFalse);
    },
  );

  testClient(
    'a drag on the area or a slider stops once the picker turns read-only',
    (tester) async {
      var commits = 0;
      late void Function(void Function()) update;
      var controller = ColorPickerController(
        initial: 'hsl(0 100% 50%)',
        onCommit: (_, _) => commits++,
      );
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkColorPicker(
              id: 'paint',
              label: 'Paint',
              controller: controller,
            );
          },
        ),
      );
      await settle();
      void lock() => update(
        () => controller = ColorPickerController(
          initial: controller.value,
          readOnly: true,
          onCommit: (_, _) => commits++,
        ),
      );

      // The area.
      final area = web.document.querySelector('[data-slot=color-picker-area]')!;
      final box = area.getBoundingClientRect();
      void send(String type, double fraction) => area.dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            pointerId: 1,
            button: 0,
            buttons: 1,
            clientX: (box.left + box.width * fraction).round(),
            clientY: (box.top + box.height / 2).round(),
          ),
        ),
      );
      send('pointerdown', .2);
      send('pointermove', .4);
      await settle();
      final held = controller.value;
      expect(held, isNot('#ff0000'));
      lock();
      await settle();
      send('pointermove', .9);
      send('pointerup', .9);
      await settle();
      expect(controller.value, held);
      expect(commits, 1);

      // A slider.
      commits = 0;
      update(
        () => controller = ColorPickerController(
          initial: 'hsl(0 100% 50%)',
          onCommit: (_, _) => commits++,
        ),
      );
      await settle();
      web.HTMLInputElement hue() =>
          web.document.querySelector('#paint input[data-channel=hue]')
              as web.HTMLInputElement;
      void slide(String value) {
        hue().value = value;
        hue().dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
      }

      slide('40');
      await settle();
      final slid = controller.value;
      expect(controller.channelValue(PickerChannel.hue), closeTo(40, 1e-6));
      lock();
      await settle();
      slide('90');
      hue().dispatchEvent(web.Event('change', web.EventInit(bubbles: true)));
      await settle();
      expect(controller.value, slid);
      expect(commits, 1);
    },
  );
}
