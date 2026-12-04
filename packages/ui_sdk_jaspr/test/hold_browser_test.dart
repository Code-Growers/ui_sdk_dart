@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

bool pointer(
  web.EventTarget target,
  String type, {
  int x = 0,
  int y = 0,
  int id = 4,
  int buttons = 1,
  int button = 0,
  String kind = 'touch',
  bool primary = true,
}) => target.dispatchEvent(
  web.PointerEvent(
    type,
    web.PointerEventInit(
      bubbles: true,
      cancelable: true,
      pointerId: id,
      pointerType: kind,
      button: button,
      buttons: buttons,
      isPrimary: primary,
      clientX: x,
      clientY: y,
    ),
  ),
);
bool key(
  web.HTMLElement el,
  String type,
  String key, {
  bool repeat = false,
  bool alt = false,
}) => el.dispatchEvent(
  web.KeyboardEvent(
    type,
    web.KeyboardEventInit(
      bubbles: true,
      cancelable: true,
      key: key,
      repeat: repeat,
      altKey: alt,
    ),
  ),
);

void main() {
  testClient(
    'pointer holds keep clicks for short taps and suppress them after a hold or cancellation',
    (tester) async {
      tester.pumpComponent(button(id: 'target', [.text('Press')]));
      await pumpEventQueue();
      final el = web.document.getElementById('target')! as web.HTMLElement;
      var clicks = 0, repeats = 0;
      el.addEventListener(
        'click',
        ((web.Event _) {
          clicks++;
        }).toJS,
      );
      final ends = <(HoldInput, bool, bool, String)>[];
      final stop = bindHold(
        el,
        delay: Duration.zero,
        repeat: const Duration(milliseconds: 2),
        onHold: (_, count) {
          repeats = count;
          return count < 2;
        },
        onEnd: (e) => ends.add((e.input, e.held, e.cancelled, e.event.type)),
      );
      addTearDown(stop);
      expect(el.style.getPropertyValue('--hold-delay'), '0ms');
      pointer(el, 'pointerdown', primary: false);
      pointer(el, 'pointerdown', kind: 'mouse', button: 2);
      expect(el.hasAttribute('data-holding'), false);
      pointer(el, 'pointerdown');
      expect(el.hasAttribute('data-holding'), true);
      pointer(web.document, 'pointercancel', id: 8);
      expect(ends, isEmpty);
      pointer(web.document, 'pointerup');
      el.click();
      expect(clicks, 1);
      expect(ends.last, (HoldInput.touch, false, false, 'pointerup'));
      pointer(el, 'pointerdown', kind: 'pen');
      expect(
        el.dispatchEvent(
          web.Event(
            'contextmenu',
            web.EventInit(bubbles: true, cancelable: true),
          ),
        ),
        false,
      );
      pointer(web.document, 'pointermove', kind: 'pen', x: 8, y: 8);
      expect(ends.last, (HoldInput.pen, false, true, 'pointermove'));
      pointer(el, 'pointerup', kind: 'pen');
      pointer(el, 'click', kind: 'pen', buttons: 0);
      expect(clicks, 1);
      pointer(el, 'pointerdown', kind: 'mouse');
      expect(
        el.dispatchEvent(
          web.Event(
            'contextmenu',
            web.EventInit(bubbles: true, cancelable: true),
          ),
        ),
        true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(repeats, 2);
      expect(el.hasAttribute('data-held'), true);
      pointer(web.document, 'pointermove', kind: 'mouse', x: 60);
      pointer(web.document, 'pointermove', kind: 'mouse', x: 60, buttons: 0);
      expect(ends.last, (HoldInput.mouse, true, false, 'pointermove'));
      el.click();
      expect(clicks, 1);
      expect(el.hasAttribute('data-held'), false);
    },
  );

  testClient(
    'keyboard hold owns repeats, cancellation, and short-key activation',
    (tester) async {
      tester.pumpComponent(
        div([
          button(id: 'target', [.text('Hold')]),
          button(id: 'other', [.text('Other')]),
        ]),
      );
      await pumpEventQueue();
      final el = web.document.getElementById('target')! as web.HTMLElement;
      var presses = 0, clicks = 0, ticks = 0;
      var disabled = false, allow = false;
      final ends = <(bool, bool)>[];
      el.addEventListener(
        'click',
        ((web.Event _) {
          clicks++;
        }).toJS,
      );
      final stop = bindHold(
        el,
        delay: Duration.zero,
        disabled: () => disabled,
        onPress: (e) {
          presses++;
          return allow;
        },
        onHold: (_, count) {
          ticks++;
          return false;
        },
        onEnd: (e) => ends.add((e.held, e.cancelled)),
      );
      addTearDown(stop);
      el.focus();
      expect(key(el, 'keydown', 'Enter', alt: true), true);
      expect(key(el, 'keydown', 'Enter', repeat: true), true);
      expect(key(el, 'keydown', 'Enter'), true);
      expect(presses, 1);
      allow = true;
      disabled = true;
      expect(key(el, 'keydown', 'Enter'), true);
      disabled = false;
      expect(key(el, 'keydown', 'Enter'), false);
      expect(key(el, 'keydown', 'Enter', repeat: true), false);
      expect(key(el, 'keyup', 'Enter'), false);
      expect(clicks, 1);
      expect(ends, [(false, false)]);
      key(el, 'keydown', ' ');
      expect(key(el, 'keydown', 'Escape'), false);
      expect(key(el, 'keydown', ' ', repeat: true), false);
      expect(key(el, 'keyup', ' '), false);
      expect(ends.last, (false, true));
      key(el, 'keydown', 'Enter');
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(ticks, 1);
      key(el, 'keyup', 'Enter');
      expect(clicks, 1);
      expect(ends.last, (true, false));
      key(el, 'keydown', 'Enter');
      (web.document.getElementById('other')! as web.HTMLElement).focus();
      if (!web.document.hasFocus()) el.dispatchEvent(web.FocusEvent('blur'));
      expect(ends.last, (false, true));
      el.focus();
      key(el, 'keydown', 'Enter');
      stop();
      expect(key(el, 'keyup', 'Enter'), true);
      expect(el.hasAttribute('data-holding'), false);
      expect(el.style.getPropertyValue('--hold-delay'), '');
      await pumpEventQueue();
      expect(ends.length, 4);
    },
  );
}
