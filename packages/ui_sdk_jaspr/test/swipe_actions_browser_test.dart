@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'arrows reveal only the chosen tray, move focus between actions and close on Escape or an outside press',
    (tester) async {
      final c = SwipeActionsController<String>();
      tester.pumpComponent(
        div(
          attributes: {'dir': 'rtl'},
          [
            for (final key in ['a', 'b'])
              SdkSwipeRow(
                controller: c,
                rowKey: key,
                label: key,
                startActions: div([
                  button(id: 'first-$key', [.text('Save')]),
                  button(id: 'last-$key', [.text('More')]),
                ]),
                child: .text(key),
              ),
          ],
        ),
      );
      await pumpEventQueue();
      web.HTMLElement row(String k) =>
          web.document.querySelector('[aria-label=$k]')! as web.HTMLElement;
      bool send(web.HTMLElement el, String key) => el.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
        ),
      );
      final a = row('a'),
          first = web.document.getElementById('first-a')! as web.HTMLElement,
          last = web.document.getElementById('last-a')! as web.HTMLElement;
      final tray = a.querySelector('[data-side=start]')! as web.HTMLElement;
      expect(tray.inert, true);
      a.focus();
      expect(send(a, 'ArrowRight'), true);
      expect(send(a, 'ArrowLeft'), false);
      expect(a.getAttribute('data-open'), 'start');
      expect(tray.inert, false);
      expect(web.document.activeElement, first);
      expect(c.offset('a'), -tray.getBoundingClientRect().width);
      send(first, 'ArrowLeft');
      expect(web.document.activeElement, last);
      send(last, 'Escape');
      expect(web.document.activeElement, a);
      expect(tray.inert, true);
      c.show('a', SwipeSide.start);
      row('b').dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(
            pointerId: 3,
            pointerType: 'touch',
            isPrimary: false,
            bubbles: true,
          ),
        ),
      );
      expect(c.open?.key, 'a');
      row('b').dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(
            pointerId: 4,
            pointerType: 'touch',
            isPrimary: true,
            bubbles: true,
          ),
        ),
      );
      expect(c.open, isNull);
      web.document.dispatchEvent(
        web.PointerEvent('pointerup', web.PointerEventInit(pointerId: 4)),
      );
    },
  );

  testClient(
    'the row keeps taps and vertical scrolls, exposes a live horizontal draft and performs a full swipe once',
    (tester) async {
      final calls = <Object?>[];
      final c = SwipeActionsController<String>(
        onFullSwipe: (row, side, event) {
          calls.add(event);
          return true;
        },
      );
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:200px'},
          [
            SdkSwipeRow(
              controller: c,
              rowKey: 'a',
              child: button(id: 'message', [.text('Message')]),
              endActions: button(id: 'archive', [.text('Archive')]),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final face =
          web.document.querySelector('[data-slot=swipe-content]')!
              as web.HTMLElement;
      final row = face.parentElement!;
      void send(String type, double x, double y, {int id = 5}) =>
          (type == 'pointerdown' ? face : web.document).dispatchEvent(
            web.PointerEvent(
              type,
              {
                    'pointerType': 'pen',
                    'pointerId': id,
                    'buttons': type == 'pointerup' ? 0 : 1,
                    'isPrimary': true,
                    'clientX': x,
                    'clientY': y,
                    'bubbles': true,
                  }.jsify()
                  as web.PointerEventInit,
            ),
          );
      send('pointerdown', 150, 10);
      send('pointermove', 148, 30);
      send('pointermove', 10, 35);
      send('pointerup', 10, 35);
      expect(c.open, isNull);
      expect(calls, isEmpty);
      send('pointerdown', 150.25, 10.5);
      send('pointermove', 100.25, 10.5);
      expect(face.hasAttribute('data-swiping'), true);
      expect(face.getAttribute('data-swipe'), 'end');
      expect(face.style.getPropertyValue('--swipe-x'), '-50px');
      send('pointerup', 100, 10);
      expect(row.getAttribute('data-open'), 'end');
      expect(face.hasAttribute('data-swiping'), false);
      final archive = web.document.getElementById('archive')!;
      archive.dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(
            pointerType: 'mouse',
            pointerId: 6,
            isPrimary: true,
            bubbles: true,
          ),
        ),
      );
      web.document.dispatchEvent(
        web.PointerEvent('pointerup', web.PointerEventInit(pointerId: 6)),
      );
      expect(c.open?.side, SwipeSide.end);
      send('pointerdown', 150, 10);
      send('pointerup', 150, 10);
      expect(c.open, isNull);
      send('pointerdown', 150, 10);
      send('pointermove', 20, 10);
      expect(face.hasAttribute('data-full'), true);
      send('pointerup', 20, 10);
      expect(calls.length, 1);
      expect((calls.single as web.PointerEvent).type, 'pointerup');
      expect(c.open, isNull);
    },
  );
}
