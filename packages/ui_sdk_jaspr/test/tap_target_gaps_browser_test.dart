@TestOn('browser')
library;

import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream tap-target.test.ts. WebKit gives a tap's click to a nearby
// clickable node, like a marker button above a timeline, unless the surface
// under the finger listens for clicks.
@JS('eval')
external JSAny? _eval(JSString source);

// Records every target that adds a click listener until [stop].
void Function() _spyClickListeners() {
  _eval(
    '''
    (() => {
      const add = EventTarget.prototype.addEventListener;
      window.__clickTargets = new Set();
      window.__restoreAdd = () => {
        EventTarget.prototype.addEventListener = add;
      };
      EventTarget.prototype.addEventListener = function (type, ...rest) {
        if (type === "click") window.__clickTargets.add(this);
        return add.call(this, type, ...rest);
      };
    })()
  '''
        .toJS,
  );
  return () => _eval('window.__restoreAdd()'.toJS);
}

bool _listens(web.Element? el) =>
    el != null &&
    (_eval('window.__clickTargets'.toJS) as JSObject)
        .callMethod<JSBoolean>('has'.toJS, el)
        .toDart;

void main() {
  testClient("a slider's control listens for clicks", (tester) async {
    addTearDown(_spyClickListeners());
    tester.pumpComponent(
      SdkSlider(
        id: 'volume',
        controller: SliderController(initial: [50]),
        thumbLabel: (_) => 'Volume',
      ),
    );
    await pumpEventQueue();
    expect(
      _listens(web.document.querySelector('[data-slot="slider-control"]')),
      true,
    );
  });

  testClient("a color picker's area and channel slider listen for clicks", (
    tester,
  ) async {
    addTearDown(_spyClickListeners());
    tester.pumpComponent(
      div([
        SdkColorPicker(
          id: 'paint',
          label: 'Paint',
          controller: ColorPickerController(),
        ),
        SdkArea(
          id: 'pad',
          label: 'Pan and level',
          controller: AreaController(),
          child: div(attributes: {'style': 'height:100px'}, []),
          thumb: .text('•'),
        ),
      ]),
    );
    await pumpEventQueue();
    expect(
      _listens(web.document.querySelector('[data-slot="color-picker-area"]')),
      true,
    );
    expect(_listens(web.document.querySelector('[data-slot="area"]')), true);
    // The channel sliders are native range inputs, which WebKit already
    // treats as clickable.
    final channel = web.document.querySelector(
      '[data-slot="color-picker-root"] input[type="range"]',
    );
    expect(channel, isNotNull);
  });
}
