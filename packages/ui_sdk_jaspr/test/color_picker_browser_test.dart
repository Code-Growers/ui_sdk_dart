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
      final pick = web.document.querySelector(
        '[data-slot=color-picker-eye-dropper]',
      ) as web.HTMLButtonElement;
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

  testClient(
    'a held key on the area or a slider commits once, when it comes up or focus leaves',
    (tester) async {
      final commits = <(String, ColorReason)>[];
      final c = ColorPickerController(
        initial: '#3366cc',
        onCommit: (color, reason) => commits.add((color.hex, reason)),
      );
      tester.pumpComponent(
        SdkColorPicker(id: 'held', label: 'Held', controller: c),
      );
      await pumpEventQueue();
      web.KeyboardEvent key(String type, {bool repeat = false}) =>
          web.KeyboardEvent(
            type,
            web.KeyboardEventInit(
              key: 'ArrowRight',
              repeat: repeat,
              bubbles: true,
              cancelable: true,
            ),
          );
      final area = web.document.querySelector(
        '#held [data-slot=color-picker-area]',
      ) as web.HTMLElement;
      final slider = web.document.querySelector(
        '#held input[data-channel]',
      ) as web.HTMLInputElement;
      void release(web.HTMLElement el, bool byKey) => byKey
          ? el.dispatchEvent(key('keyup'))
          : el.dispatchEvent(
              web.FocusEvent(
                el == area ? 'focusout' : 'blur',
                web.FocusEventInit(bubbles: el == area),
              ),
            );
      for (final byKey in [true, false]) {
        commits.clear();
        area.dispatchEvent(key('keydown'));
        area.dispatchEvent(key('keydown', repeat: true));
        area.dispatchEvent(key('keydown', repeat: true));
        expect(commits, isEmpty);
        release(area, byKey);
        area.dispatchEvent(key('keyup'));
        expect(commits, [(c.value, ColorReason.key)]);

        // A native range moves and fires change on each key repeat.
        commits.clear();
        for (var i = 0; i < 3; i++) {
          slider.dispatchEvent(key('keydown', repeat: i > 0));
          slider.valueAsNumber = slider.valueAsNumber + 1;
          slider.dispatchEvent(
            web.Event('input', web.EventInit(bubbles: true)),
          );
          slider.dispatchEvent(
            web.Event('change', web.EventInit(bubbles: true)),
          );
        }
        expect(commits, isEmpty);
        release(slider, byKey);
        slider.dispatchEvent(key('keyup'));
        expect(commits, [(c.value, ColorReason.key)]);
      }
    },
  );
}
