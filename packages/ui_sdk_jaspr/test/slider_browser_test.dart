@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('pointer motion starts at the pressed thumb value', (
    tester,
  ) async {
    final writes = <SliderChange>[];
    final c = SliderController(initial: [40, 50], onChange: writes.add);
    tester.pumpComponent(
      div(
        attributes: {'style': 'width:200px'},
        [SdkSlider(id: 'range', controller: c, thumbLabel: (i) => 'Thumb $i')],
      ),
    );
    await pumpEventQueue();
    final root = web.document.getElementById('range') as web.HTMLElement;
    final thumb = root.querySelector('[data-thumb="0"]')!;
    final rect = root.getBoundingClientRect();
    void send(web.Element node, String type, double fraction) =>
        node.dispatchEvent(
          web.PointerEvent(
            type,
            web.PointerEventInit(
              bubbles: true,
              cancelable: true,
              pointerType: 'mouse',
              pointerId: 1,
              button: 0,
              clientX: (rect.x + fraction * rect.width).round(),
            ),
          ),
        );
    send(thumb, 'pointerdown', .47);
    expect(writes, isEmpty);
    send(root, 'pointermove', .51);
    send(root, 'pointerup', .51);
    expect(c.values, [44, 50]);
    expect(writes.single.thumb, 0);
  });

  testClient(
    'Escape restores the range and consumes only the canceled release click',
    (tester) async {
      var clicks = 0, escaped = 0;
      final commits = <SliderChange>[];
      final c = SliderController(initial: [50], onCommit: commits.add);
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:200px'},
          events: {'click': (_) => clicks++, 'keydown': (_) => escaped++},
          [SdkSlider(id: 'volume', controller: c, thumbLabel: (_) => 'Volume')],
        ),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('volume') as web.HTMLElement;
      final thumb =
          web.document.getElementById('volume-thumb-0') as web.HTMLInputElement;
      final rect = root.getBoundingClientRect();
      void pointer(String type, double fraction) => root.dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            pointerId: 7,
            pointerType: 'mouse',
            button: 0,
            clientX: (rect.x + fraction * rect.width).round(),
          ),
        ),
      );
      pointer('pointerdown', .5);
      pointer('pointermove', .75);
      expect(c.values, [75]);
      final escape = web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
      );
      thumb.dispatchEvent(escape);
      expect(escape.defaultPrevented, isTrue);
      expect(escaped, 0);
      pointer('pointerup', .75);
      void click() => root.dispatchEvent(
        web.MouseEvent(
          'click',
          web.MouseEventInit(bubbles: true, cancelable: true),
        ),
      );
      click();
      expect((c.valueAt(0), thumb.value, clicks), (50.0, '50', 0));
      expect(commits, isEmpty);
      click();
      expect(clicks, 1);
      pointer('pointerdown', .75);
      pointer('pointercancel', .75);
      expect(commits.single.value, [75]);
    },
  );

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
      final hidden = web.document.querySelector(
        'input[name=range]',
      ) as web.HTMLInputElement;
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
