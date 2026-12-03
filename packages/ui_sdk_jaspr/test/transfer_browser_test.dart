@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

web.HTMLElement element(String selector) =>
    web.document.querySelector(selector)! as web.HTMLElement;
void key(web.Element target, String value) => target.dispatchEvent(
  web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(key: value, bubbles: true, cancelable: true),
  ),
);
void pointer(web.EventTarget el, String type, int x, int y) => el.dispatchEvent(
  web.PointerEvent(
    type,
    web.PointerEventInit(
      clientX: x,
      clientY: y,
      pointerId: 1,
      pointerType: 'mouse',
      isPrimary: true,
      buttons: type == 'pointerup' ? 0 : 1,
      bubbles: true,
      cancelable: true,
    ),
  ),
);
Future<void> frame() {
  final done = Completer<void>();
  web.window.requestAnimationFrame(((num _) => done.complete()).toJS);
  return done.future;
}

void main() {
  testClient('empty default columns have independent pointer targets', (
    tester,
  ) async {
    final c = TransferController(
      initial: {
        'a': ['card'],
        'b': [],
        'c': [],
      },
    );
    tester.pumpComponent(
      SdkTransferBoard(
        id: 'board',
        label: 'Board',
        controller: c,
        itemBuilder: (key) => div([.text(key)]),
      ),
    );
    await frame();
    final card = element('[data-transfer-item="card"]');
    final from = card.getBoundingClientRect();
    final to = element('[data-transfer-list="c"]').getBoundingClientRect();
    expect(to.width, greaterThan(0));
    expect(to.height, greaterThan(0));
    pointer(card, 'pointerdown', from.left.round() + 1, from.top.round() + 1);
    pointer(
      web.document,
      'pointermove',
      to.left.round() + 2,
      to.top.round() + 2,
    );
    pointer(web.document, 'pointerup', to.left.round() + 2, to.top.round() + 2);
    expect(c.value['c'], ['card']);
  });
  for (final usePointer in [false, true]) {
    testClient(
      'transferring a card into an empty list keeps its handle focused (pointer=$usePointer)',
      (tester) async {
        final changes = <TransferChange>[];
        final c = TransferController(
          initial: {
            'todo': ['a', 'b'],
            'done': [],
          },
          onChange: changes.add,
        );
        tester.pumpComponent(
          SdkTransferBoard(
            id: 'board',
            label: 'Board',
            controller: c,
            handleSelector: 'button',
            listLabel: (id) => id.toUpperCase(),
            listBuilder: (list, items) => div(
              attributes: {'style': 'width:150px;min-height:120px'},
              items,
            ),
            itemBuilder: (id) => button(id: 'handle-$id', [.text('Move $id')]),
          ),
        );
        await frame();
        final handle = element('#handle-a')..focus();
        if (usePointer) {
          final h = handle.getBoundingClientRect();
          final dst = element('[data-transfer-list="done"]')
              .getBoundingClientRect();
          pointer(handle, 'pointerdown', h.left.round() + 1, h.top.round() + 1);
          pointer(
            web.document,
            'pointermove',
            dst.left.round() + 20,
            dst.top.round() + 15,
          );
          await frame();
          expect(web.document.querySelector('[data-drag-preview]'), isNotNull);
          expect(c.value['todo'], ['a', 'b']);
          pointer(
            web.document,
            'pointerup',
            dst.left.round() + 20,
            dst.top.round() + 15,
          );
        } else {
          key(handle, ' ');
          key(handle, 'ArrowRight');
          await frame();
          expect(
            web.document.activeElement,
            element('[data-transfer-list="done"] #handle-a'),
          );
          key(element('#handle-a'), 'Enter');
        }
        await frame();
        expect(c.draft, isNull);
        expect(c.value['done'], ['a']);
        expect(web.document.querySelector('[data-drag-preview]'), isNull);
        expect(
          web.document.activeElement,
          element('[data-transfer-list="done"] #handle-a'),
        );
        expect(
          changes.single.reason,
          usePointer ? ReorderReason.drag : ReorderReason.moveKey,
        );
        expect(changes.single.details.input.event, isNotNull);
        expect(c.move('a', 'todo', 1), true);
        await frame();
        expect(
          web.document.activeElement,
          element('[data-transfer-list="todo"] #handle-a'),
        );
      },
    );
  }
}
