@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream drag-helpers.test.ts and reorder.test.ts `bindDrag` cases.
web.PointerEvent pointer(String type, double x, {int id = 1}) =>
    web.PointerEvent(
      type,
      web.PointerEventInit(
        pointerType: 'mouse',
        pointerId: id,
        isPrimary: id == 1,
        clientX: x.round(),
        clientY: 10,
        buttons: type == 'pointerup' || type == 'click' ? 0 : 1,
        bubbles: true,
        cancelable: true,
      ),
    );

web.MouseEvent click() => web.MouseEvent(
  'click',
  web.MouseEventInit(bubbles: true, cancelable: true),
);

bool escape(web.EventTarget target) => target.dispatchEvent(
  web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
  ),
);

Future<void> nextFrame() {
  final done = Completer<void>();
  web.window.requestAnimationFrame(((num _) => done.complete()).toJS);
  return done.future;
}

Future<void> tick() => Future<void>.delayed(Duration.zero);

void main() {
  late web.HTMLElement el;
  late List<int> clicks;

  setUp(() {
    clicks = [];
  });

  Future<web.HTMLElement> handle(ClientTester tester) async {
    tester.pumpComponent(div(id: 'handle', []));
    await pumpEventQueue();
    final node = web.document.getElementById('handle') as web.HTMLElement;
    node.addEventListener(
      'click',
      ((web.Event _) => clicks.add(clicks.length)).toJS,
    );
    return node;
  }

  // Presses, passes the threshold and cancels with Escape.
  Future<List<bool>> escapedDrag({void Function(PointerSample)? onMove}) async {
    final ends = <bool>[];
    final stop = bindDrag(
      el,
      pointer('pointerdown', 0),
      threshold: 3,
      cancelOnEscape: true,
      onMove: onMove ?? (_) {},
      onEnd: (_, cancelled) => ends.add(cancelled),
    );
    addTearDown(stop);
    web.document.dispatchEvent(pointer('pointermove', 20));
    await nextFrame();
    expect(escape(web.document), false);
    return ends;
  }

  testClient('listens from the press when there is no threshold', (
    tester,
  ) async {
    el = await handle(tester);
    final ends = <bool>[];
    final stop = bindDrag(
      el,
      pointer('pointerdown', 0),
      cancelOnEscape: true,
      onMove: (_) {},
      onEnd: (_, cancelled) => ends.add(cancelled),
    );
    addTearDown(stop);
    expect(escape(el), false);
    expect(ends, [true]);
  });

  testClient(
    "another pointer's release doesn't disarm the click guard of a drag canceled with Escape",
    (tester) async {
      el = await handle(tester);
      await escapedDrag();
      web.document.dispatchEvent(pointer('pointerdown', 0, id: 2));
      web.document.dispatchEvent(pointer('pointerup', 0, id: 2));
      await tick();
      el.dispatchEvent(pointer('pointerup', 20));
      expect(el.dispatchEvent(click()), false);
      expect(clicks, isEmpty);
    },
  );

  testClient(
    'a release that sends no click after Escape, like a finger lifting, leaves the next click alone',
    (tester) async {
      el = await handle(tester);
      await escapedDrag();
      el.dispatchEvent(pointer('pointerup', 20));
      await tick();
      expect(el.dispatchEvent(click()), true);
      expect(clicks, hasLength(1));
    },
  );

  testClient('Escape ends the drag for good', (tester) async {
    el = await handle(tester);
    final moves = <PointerSample>[];
    final ends = await escapedDrag(onMove: moves.add);
    final seen = moves.length;
    web.document.dispatchEvent(pointer('pointermove', 60));
    await nextFrame();
    web.document.dispatchEvent(pointer('pointerup', 60));
    expect(moves, hasLength(seen));
    expect(ends, [true]);
  });

  testClient(
    "Escape's click guard prevents the dragged pointer's click and lets another pointer's click through",
    (tester) async {
      el = await handle(tester);
      await escapedDrag();
      el.dispatchEvent(pointer('pointerdown', 0, id: 2));
      el.dispatchEvent(pointer('pointerup', 0, id: 2));
      expect(el.dispatchEvent(pointer('click', 0, id: 2)), true);
      expect(clicks, hasLength(1));
      el.dispatchEvent(pointer('pointerup', 20));
      expect(el.dispatchEvent(pointer('click', 20)), false);
      expect(clicks, hasLength(1));
    },
  );

  // Ports of the drag-session.test.ts cases for a release the page stops.
  for (final type in ['pointerup', 'pointercancel']) {
    void stopRelease() => el.addEventListener(
      type,
      ((web.Event event) => event.stopPropagation()).toJS,
    );

    testClient('a $type that a handler in the page stops still ends a drag', (
      tester,
    ) async {
      el = await handle(tester);
      stopRelease();
      final ends = <bool>[];
      addTearDown(
        bindDrag(
          el,
          pointer('pointerdown', 0),
          onMove: (_) {},
          onEnd: (_, cancelled) => ends.add(cancelled),
        ),
      );
      el.dispatchEvent(pointer(type, 0));
      expect(ends, [type == 'pointercancel']);
    });

    testClient(
      'a $type that a handler in the page stops still ends a press waiting in startOnMove',
      (tester) async {
        el = await handle(tester);
        stopRelease();
        var picks = 0;
        final session = PointerDragSession();
        addTearDown(session.cancel);
        session.startOnMove(
          el,
          pointer('pointerdown', 0),
          pick: (_) {
            picks++;
            return true;
          },
          onMove: (_) {},
          onEnd: (_, _) {},
        );
        el.dispatchEvent(pointer(type, 0));
        web.document.dispatchEvent(pointer('pointermove', 20));
        expect(picks, 0);
      },
    );
  }
}
