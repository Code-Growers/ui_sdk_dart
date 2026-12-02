@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  for (final rtl in [false, true]) {
    testClient(
      'native scroll reveals a canvas item and resets the pane (rtl=$rtl)',
      (tester) async {
        final reasons = <ViewportReason>[];
        final c = CanvasViewportController(
          onChange: (event) => reasons.add(event.reason),
        );
        final style =
            web.document.createElement('style') as web.HTMLStyleElement;
        style.textContent = '#find-canvas { width:240px; height:120px; }';
        web.document.head!.appendChild(style);
        addTearDown(() => style.remove());
        tester.pumpComponent(
          div(
            attributes: {'dir': rtl ? 'rtl' : 'ltr'},
            [
              SdkCanvasViewport(
                id: 'find-canvas',
                label: 'Diagram',
                findable: true,
                controller: c,
                child: button(
                  id: 'target',
                  attributes: {
                    'style':
                        'position:absolute;inset-inline-start:800px;top:500px',
                  },
                  [.text('Distant node')],
                ),
              ),
            ],
          ),
        );
        await pumpEventQueue();
        await Future<void>.delayed(const Duration(milliseconds: 60));
        final pane =
            web.document.getElementById('find-canvas') as web.HTMLElement;
        final target = web.document.getElementById('target') as web.HTMLElement;
        final restX = pane.scrollLeft, restY = pane.scrollTop;
        expect(restX, rtl ? lessThan(0) : greaterThan(0));
        expect(restY, greaterThan(0));
        target.scrollIntoView(
          web.ScrollIntoViewOptions(block: 'center', inline: 'center'),
        );
        for (var i = 0; reasons.isEmpty && i < 50; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
        }
        expect(reasons, contains(ViewportReason.findInPage));
        expect(pane.scrollLeft, restX);
        expect(pane.scrollTop, restY);
        final box = pane.getBoundingClientRect(),
            shown = target.getBoundingClientRect();
        expect(shown.top, inInclusiveRange(box.top, box.bottom - shown.height));
        expect(shown.left, inInclusiveRange(box.left, box.right - shown.width));
      },
    );
  }

  testClient(
    'Space and middle-button panning preserve control activation and consume drag clicks',
    (tester) async {
      final c = CanvasViewportController();
      var clicks = 0, presses = 0;
      tester.pumpComponent(
        SdkCanvasViewport(
          id: 'canvas',
          label: 'Diagram',
          controller: c,
          child: div(
            id: 'item',
            events: {'pointerdown': (_) => presses++, 'click': (_) => clicks++},
            [
              button(id: 'edit', [.text('Edit')]),
            ],
          ),
        ),
      );
      await pumpEventQueue();
      final surface = web.document.getElementById('canvas')!;
      final item = web.document.getElementById('item')!;
      final edit = web.document.getElementById('edit')!;
      web.KeyboardEvent key(String type) => web.KeyboardEvent(
        type,
        web.KeyboardEventInit(
          key: ' ',
          bubbles: true,
          cancelable: true,
          composed: true,
        ),
      );
      bool pointer(web.Element el, String type, int x, int button) =>
          el.dispatchEvent(
            web.PointerEvent(
              type,
              web.PointerEventInit(
                pointerType: 'mouse',
                pointerId: 1,
                button: button,
                clientX: x,
                clientY: 10,
                bubbles: true,
                cancelable: true,
              ),
            ),
          );
      expect(edit.dispatchEvent(key('keydown')), isTrue);
      expect(surface.hasAttribute('data-panning'), isFalse);
      expect(surface.dispatchEvent(key('keydown')), isFalse);
      expect(surface.hasAttribute('data-panning'), isTrue);
      pointer(item, 'pointerdown', 10, 0);
      pointer(surface, 'pointermove', 40, 0);
      pointer(surface, 'pointerup', 40, 0);
      expect(
        item.dispatchEvent(
          web.MouseEvent(
            'click',
            web.MouseEventInit(bubbles: true, cancelable: true),
          ),
        ),
        isFalse,
      );
      expect(clicks, 0);
      expect(presses, 0);
      expect(c.view.x, 30);
      web.document.dispatchEvent(key('keyup'));
      expect(surface.hasAttribute('data-panning'), isFalse);

      pointer(item, 'pointerdown', 40, 1);
      pointer(surface, 'pointermove', 50, 1);
      expect(surface.hasAttribute('data-panning'), isTrue);
      pointer(surface, 'pointerup', 50, 1);
      expect(
        item.dispatchEvent(
          web.MouseEvent(
            'auxclick',
            web.MouseEventInit(bubbles: true, cancelable: true),
          ),
        ),
        isFalse,
      );
      expect(c.view.x, 40);
      expect(surface.hasAttribute('data-panning'), isFalse);
      pointer(edit, 'pointerdown', 50, 0);
      (edit as web.HTMLButtonElement).click();
      expect(presses, 1);
      expect(clicks, 1);
    },
  );

  testClient(
    'wheel and keyboard transform the world without remounting its child',
    (tester) async {
      final c = CanvasViewportController();
      tester.pumpComponent(
        SdkCanvasViewport(
          id: 'canvas',
          label: 'Diagram',
          controller: c,
          zoomMessage: (zoom) => 'Scale ${(zoom * 100).round()}',
          child: div(id: 'node', []),
        ),
      );
      await pumpEventQueue();
      final surface = web.document.getElementById('canvas')!;
      final node = web.document.getElementById('node')!;
      final point = (x: 100.0, y: 80.0);
      final anchor = c.toCanvas(point);
      surface.dispatchEvent(
        web.WheelEvent(
          'wheel',
          web.WheelEventInit(
            ctrlKey: true,
            deltaY: -10,
            clientX: 100,
            clientY: 80,
            cancelable: true,
          ),
        ),
      );
      expect(c.view.zoom, greaterThan(1));
      expect(c.toScreen(anchor).x, closeTo(point.x, 1e-8));
      final world =
          surface.querySelector('[data-slot=canvas-world]') as web.HTMLElement;
      expect(world.style.getPropertyValue('--canvas-zoom'), '${c.view.zoom}');
      surface.dispatchEvent(
        web.KeyboardEvent('keydown', web.KeyboardEventInit(key: '0')),
      );
      expect(c.view.zoom, 1);
      expect(surface.querySelector('[role=status]')!.textContent, 'Scale 100');
      expect(web.document.getElementById('node'), node);
    },
  );
}
