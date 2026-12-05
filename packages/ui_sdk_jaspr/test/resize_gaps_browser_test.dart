@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show Component;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Ports of the pinned upstream editor-blocks.test.ts `createResize` cases
/// about presses and keys between a box and the handles inside it, and a
/// second finger, which the Jaspr resize box and handle carry out.

const _start = (x: 100.0, y: 100.0, width: 100.0, height: 50.0);

web.HTMLElement _el(String id) =>
    web.document.getElementById(id)! as web.HTMLElement;

void _pointer(
  web.EventTarget target,
  String type,
  int x,
  int y, {
  int id = 1,
  String kind = 'mouse',
  bool primary = true,
}) => target.dispatchEvent(
  web.PointerEvent(
    type,
    web.PointerEventInit(
      pointerId: id,
      pointerType: kind,
      isPrimary: primary,
      clientX: x,
      clientY: y,
      bubbles: true,
      cancelable: true,
    ),
  ),
);

bool _key(web.EventTarget target, String key) => target.dispatchEvent(
  web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
  ),
);

Future<void> _frame() {
  final next = Completer<void>();
  web.window.requestAnimationFrame(((num _) => next.complete()).toJS);
  return next.future;
}

Component _surface(List<Component> boxes) => div(
  attributes: {'style': 'position:relative;width:400px;height:300px'},
  boxes,
);

void main() {
  testClient(
    "the box's own move ignores presses and keys from the handles inside it",
    (tester) async {
      final changes = <BoxResizeReason>[];
      final c = ResizeController(
        initial: {'a': _start},
        step: 10,
        onChange: (change) => changes.add(change.reason),
      );
      tester.pumpComponent(
        _surface([
          SdkResizeBox(
            id: 'box',
            label: 'Crop',
            boxKey: 'a',
            controller: c,
            // A handle of the page's own, which the box leaves alone.
            child: div(
              id: 'handle',
              attributes: {'data-resize-handle': 'se'},
              [.text('Corner')],
            ),
          ),
        ]),
      );
      await pumpEventQueue();
      final box = _el('box'), handle = _el('handle');
      expect(_key(handle, 'ArrowRight'), isTrue);
      _pointer(handle, 'pointerdown', 200, 150);
      _pointer(web.document, 'pointermove', 260, 160);
      _pointer(web.document, 'pointerup', 260, 160);
      expect(changes, isEmpty);
      expect(c.boxes['a'], _start);
      expect(_key(box, 'ArrowRight'), isFalse);
      expect(c.boxes['a'], (x: 110, y: 100, width: 100, height: 50));
    },
  );

  testClient(
    'a press on a handle that bubbles to its box still resizes from the handle',
    (tester) async {
      final c = ResizeController(initial: {'a': _start});
      tester.pumpComponent(
        _surface([
          SdkResizeBox(
            id: 'box',
            label: 'Crop',
            boxKey: 'a',
            controller: c,
            child: SdkResizeHandle(
              id: 'corner',
              label: 'Corner',
              boxKey: 'a',
              handle: ResizeHandle.se,
              controller: c,
              child: span([.text('Corner')]),
            ),
          ),
        ]),
      );
      await pumpEventQueue();
      // The press lands on the handle and bubbles to the box.
      _pointer(_el('corner'), 'pointerdown', 200, 150);
      _pointer(web.document, 'pointermove', 260, 160);
      _pointer(web.document, 'pointerup', 260, 160);
      expect(c.boxes['a'], (x: 100, y: 100, width: 160, height: 60));
    },
  );

  testClient(
    'a second finger pressing another box mid-drag leaves both boxes to the first finger',
    (tester) async {
      var changes = 0;
      final c = ResizeController(
        initial: {'a': _start, 'b': (x: 250, y: 200, width: 50, height: 50)},
        onChange: (_) => changes++,
      );
      tester.pumpComponent(
        _surface([
          SdkResizeBox(
            id: 'a',
            label: 'A',
            boxKey: 'a',
            controller: c,
            child: SdkResizeHandle(
              id: 'a-corner',
              label: 'Corner',
              boxKey: 'a',
              handle: ResizeHandle.se,
              controller: c,
              child: span([.text('Corner')]),
            ),
          ),
          SdkResizeBox(
            id: 'b',
            label: 'B',
            boxKey: 'b',
            controller: c,
            child: span([.text('B')]),
          ),
        ]),
      );
      await pumpEventQueue();
      void touch(web.EventTarget target, String type, int x, int y, int id) =>
          _pointer(target, type, x, y, id: id, kind: 'touch', primary: id == 1);
      touch(_el('a-corner'), 'pointerdown', 200, 150, 1);
      touch(web.document, 'pointermove', 240, 160, 1);
      await _frame();
      touch(_el('b'), 'pointerdown', 260, 210, 2);
      touch(web.document, 'pointerup', 260, 210, 2);
      expect(c.boxes['b'], (x: 250, y: 200, width: 50, height: 50));
      touch(web.document, 'pointermove', 260, 170, 1);
      touch(web.document, 'pointerup', 260, 170, 1);
      expect(c.boxes['a'], (x: 100, y: 100, width: 160, height: 70));
      expect(changes, 1);
    },
  );
}
