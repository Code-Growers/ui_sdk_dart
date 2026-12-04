@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

@JS('Object.defineProperty')
external JSObject _define(JSObject obj, JSString key, JSObject descriptor);
@JS('Reflect.deleteProperty')
external bool _remove(JSObject obj, JSString key);

web.PointerEvent pointer(
  String type,
  double x, {
  int id = 1,
  int buttons = 1,
}) => web.PointerEvent(
  type,
  {
        'pointerType': 'mouse',
        'pointerId': id,
        'isPrimary': true,
        'clientX': x,
        'clientY': 10,
        'buttons': buttons,
        'bubbles': true,
        'cancelable': true,
      }.jsify()
      as web.PointerEventInit,
);

Future<void> nextFrame() {
  final done = Completer<void>();
  web.window.requestAnimationFrame(((num _) => done.complete()).toJS);
  return done.future;
}

void main() {
  testClient(
    'thresholded drag batches samples, flushes on release and guards its click',
    (tester) async {
      tester.pumpComponent(div(id: 'handle', []));
      await pumpEventQueue();
      final handle = web.document.getElementById('handle') as web.HTMLElement;
      final down = pointer('pointerdown', 5.25);
      final moves = <PointerSample>[], log = <String>[];
      expect(isDragPress(down), false);
      final stop = bindDrag(
        handle,
        down,
        threshold: dragThreshold,
        onStart: (_) {
          log.add('start');
          return true;
        },
        onMove: (sample) {
          moves.add(sample);
          log.add('move');
        },
        onEnd: (e, cancelled) => log.add('${e.type}:$cancelled'),
      );
      addTearDown(stop);
      expect(isDragPress(down), true);
      void send(String type, double x, {int id = 1}) =>
          web.document.dispatchEvent(pointer(type, x, id: id));
      send('pointermove', 8);
      send('pointermove', 20, id: 2);
      expect(log, isEmpty);
      send('pointermove', 8.25);
      send('pointermove', 10.75);
      expect(log, ['start']);
      await nextFrame();
      expect(
        (moves.single.x, moves.single.movementX, moves.single.locked),
        (10.75, 5.5, false),
      );
      send('pointermove', 12.5);
      send('pointerup', 12.5, id: 2);
      expect(moves.length, 1);
      send('pointerup', 12.5);
      expect(log, ['start', 'move', 'move', 'pointerup:false']);
      expect(moves.last.movementX, 1.75);
      expect(handle.dispatchEvent(pointer('click', 12.5, id: 2)), true);
      expect(handle.dispatchEvent(pointer('click', 12.5)), false);
      expect(handle.dispatchEvent(pointer('click', 12.5)), true);
      await nextFrame();
      expect(moves.length, 2);
    },
  );

  testClient(
    'Escape waits for the threshold, cancels and preserves the next independent click',
    (tester) async {
      tester.pumpComponent(div(id: 'handle', []));
      await pumpEventQueue();
      final handle = web.document.getElementById('handle') as web.HTMLElement;
      final moves = <PointerSample>[];
      final ends = <(web.PointerEvent, bool)>[];
      final stop = bindDrag(
        handle,
        pointer('pointerdown', 0),
        threshold: dragThreshold,
        cancelOnEscape: true,
        onMove: moves.add,
        onEnd: (e, c) => ends.add((e, c)),
      );
      addTearDown(stop);
      bool escape() => handle.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(bubbles: true, cancelable: true, key: 'Escape'),
        ),
      );
      expect(escape(), true);
      final move = pointer('pointermove', -3);
      web.document.dispatchEvent(move);
      expect(escape(), false);
      expect(moves.single.movementX, -3);
      expect(ends, [(move, true)]);
      handle.dispatchEvent(pointer('pointerup', -3));
      expect(handle.dispatchEvent(pointer('click', -3)), false);
      handle.dispatchEvent(pointer('pointerdown', 12));
      expect(handle.dispatchEvent(pointer('click', 12)), true);
      expect(escape(), true);
    },
  );

  testClient(
    'refusal and manual cleanup discard samples while a missed mouse release flushes them',
    (tester) async {
      tester.pumpComponent(div(id: 'handle', []));
      await pumpEventQueue();
      final handle = web.document.getElementById('handle') as web.HTMLElement;
      final moves = <PointerSample>[], ends = <bool>[];
      void Function() bind({bool Function(web.PointerEvent)? start}) =>
          bindDrag(
            handle,
            pointer('pointerdown', 0),
            onStart: start,
            onMove: moves.add,
            onEnd: (_, c) => ends.add(c),
          );
      bind(start: (_) => false);
      web.document.dispatchEvent(pointer('pointermove', 5));
      web.document.dispatchEvent(pointer('pointerup', 5));
      final stop = bind();
      web.document.dispatchEvent(pointer('pointermove', 8));
      stop();
      stop();
      await nextFrame();
      expect(moves, isEmpty);
      expect(ends, isEmpty);
      bind();
      web.document.dispatchEvent(pointer('pointermove', 3));
      web.document.dispatchEvent(pointer('pointermove', 7, buttons: 0));
      expect(moves.single.x, 3);
      expect(ends, [false]);
      bind();
      web.document.dispatchEvent(pointer('pointercancel', 0));
      expect(ends, [false, true]);
    },
  );
  testClient('pointer lock samples relative motion and releases a late grant', (
    tester,
  ) async {
    tester.pumpComponent(div(id: 'lock', []));
    await pumpEventQueue();
    final handle = web.document.getElementById('lock') as web.HTMLElement;
    Completer<JSAny?> granted = Completer<JSAny?>();
    var requests = 0, exits = 0;
    web.Element? locked;
    void override(JSObject obj, String key, Map<String, Object?> descriptor) {
      _define(
        obj,
        key.toJS,
        {'configurable': true, ...descriptor}.jsify()! as JSObject,
      );
      addTearDown(() => _remove(obj, key.toJS));
    }

    override(handle, 'requestPointerLock', {
      'value': (() {
        requests++;
        return granted.future.toJS;
      }).toJS,
    });
    override(web.document, 'pointerLockElement', {'get': (() => locked).toJS});
    override(web.document, 'exitPointerLock', {
      'value': (() {
        exits++;
        locked = null;
      }).toJS,
    });
    final moves = <PointerSample>[];
    void Function() bind() => bindDrag(
      handle,
      pointer('pointerdown', 0),
      lock: true,
      onMove: moves.add,
      onEnd: (_, _) {},
    );
    final stop = bind();
    web.document.dispatchEvent(pointer('pointermove', 2));
    expect(requests, 0);
    web.document.dispatchEvent(pointer('pointermove', 3));
    expect(requests, 1);
    await nextFrame();
    locked = handle;
    granted.complete(null);
    web.document.dispatchEvent(
      web.PointerEvent(
        'pointermove',
        web.PointerEventInit(
          pointerId: 1,
          pointerType: 'mouse',
          buttons: 1,
          clientX: 3,
          movementX: 40,
          movementY: -8,
        ),
      ),
    );
    web.document.dispatchEvent(pointer('pointerup', 3));
    expect(
      (moves.last.locked, moves.last.movementX, moves.last.movementY),
      (true, 40, -8),
    );
    expect(exits, 1);
    stop();
    await pumpEventQueue();
    granted = Completer<JSAny?>();
    final stopPending = bind();
    web.document.dispatchEvent(pointer('pointermove', 9));
    stopPending();
    locked = handle;
    granted.complete(null);
    await pumpEventQueue();
    expect(exits, 2);
    expect(locked, isNull);
  });
  testClient(
    'one session rejects secondary presses and cancels a stale primary drag once',
    (tester) async {
      tester.pumpComponent(div(id: 'surface', []));
      await pumpEventQueue();
      final root = web.document.getElementById('surface') as web.HTMLElement;
      final session = PointerDragSession(), ends = <(web.PointerEvent, bool)>[];
      final moves = <PointerSample>[];
      bool start(
        web.PointerEvent e, {
        bool Function(web.PointerEvent)? onStart,
      }) => session.start(
        root,
        e,
        onMove: moves.add,
        onStart: onStart,
        onEnd: (event, cancelled) => ends.add((event, cancelled)),
      );
      final down = pointer('pointerdown', 0), next = pointer('pointerdown', 5);
      expect(start(down), true);
      expect(start(down), false);
      for (final blocked in [
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(pointerType: 'touch', isPrimary: false),
        ),
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(pointerType: 'touch', isPrimary: true),
        ),
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(button: 2, pointerType: 'mouse'),
        ),
        pointer('pointerdown', 0)..preventDefault(),
      ]) {
        expect(start(blocked), false);
      }
      expect(ends, isEmpty);
      web.document.dispatchEvent(pointer('pointermove', 7));
      expect(start(next), true);
      expect(ends, [(down, true)]);
      expect(moves, isEmpty);
      session.cancel();
      session.cancel();
      expect(ends, [(down, true), (next, true)]);
      expect(start(down, onStart: (_) => false), true);
      web.document.dispatchEvent(pointer('pointermove', 6));
      expect(start(next), true);
      final up = pointer('pointerup', 5);
      web.document.dispatchEvent(up);
      expect(ends.last, (up, false));
      expect(ends.length, 3);
    },
  );

  testClient(
    'a deferred drag can tap, yield to scrolling, or take ownership on movement',
    (tester) async {
      tester.pumpComponent(div(id: 'surface', []));
      await pumpEventQueue();
      final root = web.document.getElementById('surface') as web.HTMLElement;
      final session = PointerDragSession(),
          ends = <bool>[],
          moves = <PointerSample>[];
      var taps = 0;
      web.PointerEvent begin() {
        final down = pointer('pointerdown', 0);
        expect(
          session.startOnMove(
            root,
            down,
            pick: (e) => e.clientX < 0
                ? false
                : e.clientX < 4
                ? null
                : true,
            onTap: (_) => taps++,
            onMove: moves.add,
            onEnd: (_, c) => ends.add(c),
          ),
          true,
        );
        return down;
      }

      void send(String type, double x) =>
          web.document.dispatchEvent(pointer(type, x));
      begin();
      send('pointermove', 2);
      send('pointerup', 2);
      expect(taps, 1);
      expect(root.dispatchEvent(pointer('click', 2)), true);
      begin();
      send('pointermove', -8);
      send('pointerup', -8);
      begin();
      send('pointercancel', 0);
      begin();
      session.cancel();
      send('pointerup', 0);
      expect(taps, 1);
      expect(ends, isEmpty);
      final down = begin();
      expect(isDragPress(down), false);
      send('pointermove', 6);
      expect(isDragPress(down), true);
      send('pointermove', 7);
      send('pointerup', 7);
      expect(moves.single.movementX, 1);
      expect(ends, [false]);
      expect(root.dispatchEvent(pointer('click', 7)), false);
      expect(root.dispatchEvent(pointer('click', 7)), true);
    },
  );
}
