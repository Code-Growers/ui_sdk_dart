@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Ports of the pinned upstream experiment-blocks.test.ts `createMove`
/// second-finger cases, which the Jaspr move item carries out.

Future<void> _frame() {
  final next = Completer<void>();
  web.window.requestAnimationFrame(((num _) => next.complete()).toJS);
  return next.future;
}

void _touch(web.EventTarget target, String type, int x, int y, int id) =>
    target.dispatchEvent(
      web.PointerEvent(
        type,
        web.PointerEventInit(
          pointerId: id,
          pointerType: 'touch',
          isPrimary: id == 1,
          clientX: x,
          clientY: y,
          bubbles: true,
          cancelable: true,
        ),
      ),
    );

web.HTMLElement _card(String key) =>
    web.document.getElementById('card-$key')! as web.HTMLElement;

void main() {
  late MoveController c;
  late List<MoveReason> changes;

  void board(ClientTester tester) {
    changes = [];
    c = MoveController(
      initial: {'a': (x: 0, y: 0), 'b': (x: 200, y: 0), 'c': (x: 20, y: 150)},
      onChange: (change) => changes.add(change.reason),
    );
    tester.pumpComponent(
      div(
        attributes: {'style': 'position:relative;width:400px;height:300px'},
        [
          for (final key in ['a', 'b', 'c'])
            SdkMoveItem(
              id: 'card-$key',
              itemKey: key,
              label: key,
              controller: c,
              child: div(
                attributes: {'style': 'width:50px;height:50px'},
                [.text(key)],
              ),
            ),
        ],
      ),
    );
  }

  testClient(
    'a second finger pressing another card mid-drag leaves the first card following the first finger',
    (tester) async {
      board(tester);
      await pumpEventQueue();
      _touch(_card('a'), 'pointerdown', 10, 10, 1);
      _touch(web.document, 'pointermove', 40, 10, 1);
      await _frame();
      _touch(_card('b'), 'pointerdown', 210, 10, 2);
      _touch(web.document, 'pointerup', 210, 10, 2);
      expect(changes, isEmpty);
      _touch(web.document, 'pointermove', 60, 30, 1);
      _touch(web.document, 'pointerup', 60, 30, 1);
      expect(c.positions['a'], (x: 50, y: 20));
      expect(c.draft, isNull);
      expect(changes, [MoveReason.drag]);
    },
  );

  testClient(
    'a second finger landing before the first has moved past the threshold leaves the card to the first finger',
    (tester) async {
      board(tester);
      await pumpEventQueue();
      _touch(_card('a'), 'pointerdown', 10, 10, 1);
      _touch(_card('b'), 'pointerdown', 210, 10, 2);
      _touch(web.document, 'pointermove', 40, 10, 1);
      await _frame();
      final draft = c.draft!;
      expect(draft.keys, ['a']);
      expect((draft.dx, draft.dy), (30, 0));
      _touch(web.document, 'pointerup', 40, 10, 1);
    },
  );
}
