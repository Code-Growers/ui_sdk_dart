@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'move items preview together, commit once, and cancel without activating the child',
    (tester) async {
      var clicks = 0;
      final changes = <MoveReason>[];
      final c = MoveController(
        initial: {'a': (x: 10, y: 0), 'b': (x: 40, y: 20)},
        group: (_) => ['a', 'b'],
        snap: (offset, keys, modifiers) =>
            modifiers.alt ? offset : MoveOffset(30, offset.dy),
        onChange: (event) => changes.add(event.reason),
      );
      tester.pumpComponent(
        div([
          for (final item in ['a', 'b'])
            SdkMoveItem(
              id: item,
              itemKey: item,
              label: item,
              controller: c,
              child: button(id: 'child-$item', onClick: () => clicks++, [
                .text(item),
              ]),
            ),
        ]),
      );
      await pumpEventQueue();
      final a = web.document.getElementById('a') as web.HTMLElement;
      final b = web.document.getElementById('b') as web.HTMLElement;
      final child = web.document.getElementById('child-a') as web.HTMLElement;
      void pointer(web.EventTarget target, String type, int x) =>
          target.dispatchEvent(
            web.PointerEvent(
              type,
              web.PointerEventInit(
                pointerId: 7,
                pointerType: 'mouse',
                isPrimary: true,
                clientX: x,
                clientY: 0,
                bubbles: true,
                cancelable: true,
              ),
            ),
          );
      void click() => child.dispatchEvent(
        web.PointerEvent(
          'click',
          web.PointerEventInit(pointerId: 7, bubbles: true, cancelable: true),
        ),
      );
      pointer(child, 'pointerdown', 0);
      pointer(web.document, 'pointerup', 1);
      click();
      expect(clicks, 1);
      pointer(child, 'pointerdown', 0);
      pointer(web.document, 'pointermove', 26);
      expect(a.hasAttribute('data-dragging'), isTrue);
      expect(b.style.getPropertyValue('--move-x'), '30px');
      expect(b.style.left, '40px');
      pointer(web.document, 'pointerup', 26);
      click();
      expect(clicks, 1);
      expect(a.style.left, '40px');
      expect(b.style.left, '70px');
      expect(changes, [MoveReason.drag]);
      expect(
        a.querySelector('[role=status]')!.textContent,
        '2 items moved to 40, 0.',
      );
      pointer(child, 'pointerdown', 26);
      pointer(web.document, 'pointermove', 50);
      web.document.dispatchEvent(
        web.KeyboardEvent('keydown', web.KeyboardEventInit(key: 'Escape')),
      );
      pointer(web.document, 'pointerup', 50);
      click();
      expect(clicks, 1);
      expect(c.draft, isNull);
      expect(a.style.left, '40px');
      a.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'ArrowDown', altKey: true, shiftKey: true),
        ),
      );
      expect(b.style.top, '30px');
      expect(changes, [MoveReason.drag, MoveReason.moveKey]);
      expect(web.document.getElementById('child-a'), child);
    },
  );
}
