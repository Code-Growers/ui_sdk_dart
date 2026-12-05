@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/controller_view.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Port of upstream toast-swipe.test.ts "a swipe cut short by its region going
// away lets go of the toast".
web.PointerEvent touch(String type, double x, double y) => web.PointerEvent(
  type,
  web.PointerEventInit(
    clientX: x.round(),
    clientY: y.round(),
    pointerId: 1,
    pointerType: 'touch',
    isPrimary: true,
    button: 0,
    buttons: type == 'pointerup' ? 0 : 1,
    bubbles: true,
  ),
);

void main() {
  testClient(
    'a swipe cut short by its region going away lets go of the toast',
    (tester) async {
      final q = Toaster()..show('Saved', persistent: true);
      final view = InputController();
      tester.pumpComponent(
        ControllerView(
          controller: view,
          builder: () => view.value == 'gone'
              ? div([])
              : SdkToastRegion(id: 'swipes', toaster: q),
        ),
      );
      await pumpEventQueue();
      final el =
          web.document.querySelector('#swipes [data-toast]')!
              as web.HTMLElement;
      final box = el.getBoundingClientRect();
      final x = box.left + 4, y = box.top + 4;
      el.dispatchEvent(touch('pointerdown', x, y));
      el.dispatchEvent(touch('pointermove', x, y + 20));
      expect(el.hasAttribute('data-swiping'), true);
      view.setValue('gone');
      await pumpEventQueue();
      expect(el.hasAttribute('data-swiping'), false);
      expect(el.style.getPropertyValue('--toast-swipe-y'), isEmpty);
      // The pointer no longer reaches it.
      el.dispatchEvent(touch('pointermove', x, y + 80));
      expect(el.style.getPropertyValue('--toast-swipe-y'), isNot('80px'));
    },
  );
}
