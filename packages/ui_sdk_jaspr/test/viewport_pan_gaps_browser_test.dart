@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

/// Ports of upstream viewport-pan.test.ts cases that need the DOM surface.
void main() {
  web.KeyboardEvent space({bool composed = false}) => web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(
      key: ' ',
      bubbles: true,
      cancelable: true,
      composed: composed,
    ),
  );

  bool pointer(web.Element el, String type, int x) => el.dispatchEvent(
    web.PointerEvent(
      type,
      web.PointerEventInit(
        pointerType: 'mouse',
        pointerId: 1,
        isPrimary: true,
        button: 0,
        buttons: type == 'pointerup' ? 0 : 1,
        clientX: x,
        clientY: 100,
        bubbles: true,
        cancelable: true,
      ),
    ),
  );

  Future<web.Element> canvas(ClientTester tester) async {
    tester.pumpComponent(
      SdkCanvasViewport(
        id: 'canvas',
        label: 'Diagram',
        controller: CanvasViewportController(),
        child: div(id: 'item', attributes: {'tabindex': '0'}, []),
      ),
    );
    await pumpEventQueue();
    return web.document.getElementById('canvas')!;
  }

  testClient("Space in a field inside a shadow root stays the field's", (
    tester,
  ) async {
    final surface = await canvas(tester);
    final item = web.document.getElementById('item')!;
    final input = web.document.createElement('input');
    item.attachShadow(web.ShadowRootInit(mode: 'open')).appendChild(input);
    final down = space(composed: true);
    input.dispatchEvent(down);
    expect(down.defaultPrevented, isFalse);
    expect(surface.hasAttribute('data-panning'), isFalse);
  });

  testClient("Space on a role button inside the canvas stays the button's", (
    tester,
  ) async {
    final surface = await canvas(tester);
    final item = web.document.getElementById('item')!
      ..setAttribute('role', 'button');
    final down = space();
    item.dispatchEvent(down);
    expect(down.defaultPrevented, isFalse);
    expect(surface.hasAttribute('data-panning'), isFalse);
  });

  testClient('the surface has data-panning while a drag pans it', (
    tester,
  ) async {
    final surface = await canvas(tester);
    pointer(surface, 'pointerdown', 100);
    expect(surface.hasAttribute('data-panning'), isFalse);
    pointer(surface, 'pointermove', 140);
    expect(surface.hasAttribute('data-panning'), isTrue);
    pointer(surface, 'pointerup', 140);
    expect(surface.hasAttribute('data-panning'), isFalse);
  });

  testClient(
    "a press that pans doesn't click the surface, and one that stays put does",
    (tester) async {
      final surface = await canvas(tester);
      var clicks = 0;
      surface.addEventListener('click', ((web.Event _) => clicks++).toJS);
      web.MouseEvent click() =>
          web.MouseEvent('click', web.MouseEventInit(bubbles: true));
      pointer(surface, 'pointerdown', 100);
      pointer(surface, 'pointermove', 140);
      pointer(surface, 'pointerup', 140);
      surface.dispatchEvent(click());
      expect(clicks, 0);
      pointer(surface, 'pointerdown', 100);
      pointer(surface, 'pointerup', 100);
      surface.dispatchEvent(click());
      expect(clicks, 1);
    },
  );
}
