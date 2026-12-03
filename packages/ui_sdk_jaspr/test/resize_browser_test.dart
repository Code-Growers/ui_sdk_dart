@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'drawing, nested handles and keyboard changes update the same native box',
    (tester) async {
      final changes = <BoxResizeReason>[];
      final c = ResizeController(
        onChange: (event) => changes.add(event.reason),
      );
      tester.pumpComponent(
        SdkDrawSurface(
          id: 'surface',
          label: 'Board',
          controller: c,
          newKey: () => 'item',
          toCanvas: (_) => (x: 100, y: 100),
          child: SdkResizeBox(
            id: 'box',
            boxKey: 'item',
            label: 'Card',
            controller: c,
            child: SdkResizeHandle(
              id: 'edge',
              boxKey: 'item',
              handle: ResizeHandle.w,
              controller: c,
              label: 'Left edge',
              child: span([.text('Resize')]),
            ),
          ),
        ),
      );
      await pumpEventQueue();
      final surface = web.document.getElementById('surface')!;
      final box = web.document.getElementById('box') as web.HTMLElement;
      final edge = web.document.getElementById('edge')!;
      void pointer(
        web.EventTarget target,
        String type,
        int x,
        int y, {
        bool shift = false,
      }) => target.dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            pointerId: 1,
            pointerType: 'mouse',
            isPrimary: true,
            clientX: x,
            clientY: y,
            shiftKey: shift,
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      expect(box.hasAttribute('hidden'), isTrue);
      pointer(surface, 'pointerdown', 70, 70);
      pointer(web.document, 'pointermove', 60, 40, shift: true);
      expect(box.hasAttribute('hidden'), isFalse);
      expect(box.getAttribute('data-dragging'), 'nw');
      expect(box.style.width, '30px');
      expect(box.style.top, '70px');
      expect(c.boxes, isEmpty);
      pointer(web.document, 'pointerup', 60, 40);
      expect(
        box.querySelector('[role=status]')!.textContent,
        'Card resized to 30 by 30.',
      );
      pointer(edge, 'pointerdown', 70, 70);
      pointer(web.document, 'pointermove', 50, 90);
      expect(box.getAttribute('data-dragging'), 'w');
      expect(box.style.width, '50px');
      web.document.dispatchEvent(
        web.KeyboardEvent('keydown', web.KeyboardEventInit(key: 'Escape')),
      );
      pointer(web.document, 'pointerup', 50, 90);
      expect(box.style.width, '30px');
      expect(box.hasAttribute('data-dragging'), isFalse);
      edge.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 'ArrowLeft',
            shiftKey: true,
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      expect(c.boxes['item'], (x: 60, y: 70, width: 40, height: 30));
      expect(changes, [BoxResizeReason.drag, BoxResizeReason.resizeKey]);
      pointer(box, 'pointerdown', 60, 70);
      pointer(web.document, 'pointermove', 70, 90);
      pointer(web.document, 'pointerup', 70, 90);
      expect(c.boxes['item'], (x: 70, y: 90, width: 40, height: 30));
      bool press(String key) => edge.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
        ),
      );
      expect(press('End'), isTrue); // An unbounded edge has no maximum.
      expect(press('PageUp'), isFalse);
      expect(c.box('item')!.width, 50);
      expect(press('PageDown'), isFalse);
      expect(c.box('item')!.width, 40);
      expect(press('Home'), isFalse);
      expect(c.box('item')!.x, 109);
      expect(c.box('item')!.width, 1);
    },
  );
}
