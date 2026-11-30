@TestOn('browser')
library;

import 'dart:async';
import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'wide-gamut CSS and sampled colors flow through the picker and native form',
    (tester) async {
      final chosen = Completer<String?>();
      final c = ColorPickerController(
        format: SdkColorSpace.p3,
        gamut: SdkColorSpace.p3,
      );
      tester.pumpComponent(
        form(id: 'owner', [
          SdkColorPicker(
            id: 'paint',
            label: 'Paint',
            controller: c,
            name: 'paint',
            sampleColor: () => chosen.future,
          ),
        ]),
      );
      await pumpEventQueue();
      c.setText('color(display-p3 0 1 0)');
      await pumpEventQueue();
      final f = web.document.getElementById('owner') as web.HTMLFormElement;
      expect(
        (web.FormData(f).get('paint') as JSString).toDart,
        'color(display-p3 0 1 0)',
      );
      final pick =
          web.document.querySelector('[data-slot=color-picker-eye-dropper]')
              as web.HTMLButtonElement;
      pick.click();
      await pumpEventQueue();
      expect(pick.disabled, true);
      chosen.complete('#663399');
      await pumpEventQueue();
      expect(pick.disabled, false);
      expect(c.matches('rebeccapurple'), true);
      expect((web.FormData(f).get('paint') as JSString).toDart, c.value);
    },
  );
}
