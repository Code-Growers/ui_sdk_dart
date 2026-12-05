@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Ports of the pinned upstream editor-blocks.test.ts `createSwipeActions`
/// cases about a second finger and presses outside the open row, which the
/// Jaspr swipe row carries out. Rows are 400px wide with 160px of actions on
/// their end, two buttons, and none on their start.

Future<void> _frame() {
  final next = Completer<void>();
  web.window.requestAnimationFrame(((num _) => next.complete()).toJS);
  return next.future;
}

void _pointer(
  web.EventTarget target,
  String type,
  int x,
  int y, {
  int id = 1,
  String kind = 'touch',
  bool? primary,
}) => target.dispatchEvent(
  web.PointerEvent(
    type,
    web.PointerEventInit(
      pointerId: id,
      pointerType: kind,
      isPrimary: primary ?? id == 1,
      clientX: x,
      clientY: y,
      bubbles: true,
      cancelable: true,
    ),
  ),
);

web.HTMLElement _content(String row) =>
    web.document.querySelector('[aria-label=$row] [data-slot=swipe-content]')!
        as web.HTMLElement;

void main() {
  SwipeActionsController<String> rows(ClientTester tester) {
    final c = SwipeActionsController<String>();
    tester.pumpComponent(
      div(
        attributes: {'style': 'width:400px'},
        [
          for (final key in ['a', 'b'])
            SdkSwipeRow(
              controller: c,
              rowKey: key,
              label: key,
              endActions: div([
                button(
                  id: 'flag-$key',
                  attributes: {'style': 'width:80px'},
                  [.text('Flag')],
                ),
                button(attributes: {'style': 'width:80px'}, [.text('Delete')]),
              ]),
              child: div(
                attributes: {'style': 'height:60px;background:white'},
                [.text('Message $key')],
              ),
            ),
        ],
      ),
    );
    return c;
  }

  Future<void> settle() async {
    await pumpEventQueue();
    await _frame();
  }

  testClient(
    'a second finger pressing another row mid-swipe leaves the first row to the first finger',
    (tester) async {
      final c = rows(tester);
      await settle();
      final y = _content('a').getBoundingClientRect().top.round() + 30;
      _pointer(_content('a'), 'pointerdown', 300, y, id: 1);
      _pointer(web.document, 'pointermove', 280, y, id: 1);
      await _frame();
      _pointer(_content('b'), 'pointerdown', 300, y + 60, id: 2);
      _pointer(web.document, 'pointerup', 300, y + 60, id: 2);
      // A frame apart, so the release speed comes from real time.
      for (final x in [260, 230, 210, 200]) {
        _pointer(web.document, 'pointermove', x, y, id: 1);
        await _frame();
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
      _pointer(web.document, 'pointerup', 200, y, id: 1);
      expect((c.open?.key, c.open?.side), ('a', SwipeSide.end));
      expect(c.draft, isNull);
    },
  );

  testClient(
    "a second finger outside an open row leaves the first finger's swipe of it where it is",
    (tester) async {
      final c = rows(tester);
      await settle();
      final y = _content('a').getBoundingClientRect().top.round() + 30;
      c.show('a', SwipeSide.end);
      await settle();
      _pointer(_content('a'), 'pointerdown', 100, y, id: 1);
      _pointer(web.document, 'pointermove', 120, y, id: 1);
      await _frame();
      final offset = c.offset('a');
      _pointer(_content('b'), 'pointerdown', 300, y + 60, id: 2);
      expect(c.offset('a'), offset);
      expect((c.open?.key, c.open?.side), ('a', SwipeSide.end));
      _pointer(web.document, 'pointercancel', 120, y, id: 1);
    },
  );

  testClient('a press anywhere but the open row closes it', (tester) async {
    final c = rows(tester);
    await settle();
    c.show('a', SwipeSide.end);
    await settle();
    final flag = web.document.getElementById('flag-a')!;
    _pointer(flag, 'pointerdown', 250, 30, kind: 'mouse');
    _pointer(web.document, 'pointerup', 250, 30, kind: 'mouse');
    expect((c.open?.key, c.open?.side), ('a', SwipeSide.end));
    _pointer(web.document.body!, 'pointerdown', 600, 300, kind: 'mouse');
    expect(c.open, isNull);
    _pointer(web.document, 'pointerup', 600, 300, kind: 'mouse');
  });
}
