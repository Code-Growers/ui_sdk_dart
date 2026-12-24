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

  testClient(
    'a pointer drag carries the group to another list, with the count on the copy, and drops once',
    (tester) async {
      final changes = <TransferChange>[];
      final c = TransferController(
        initial: {
          'todo': ['a', 'b', 'c'],
          'doing': ['d'],
        },
        group: (key) => ['a', 'c'].contains(key) ? ['a', 'c'] : [key],
        onChange: changes.add,
      );
      tester.pumpComponent(
        SdkTransferBoard(
          id: 'board',
          label: 'Board',
          controller: c,
          listBuilder: (list, items) =>
              div(attributes: {'style': 'width:120px;min-height:200px'}, items),
          itemBuilder: (key) =>
              div(attributes: {'style': 'height:40px'}, [.text(key)]),
        ),
      );
      await frame();
      final a = element('[data-transfer-item="a"]');
      final from = a.getBoundingClientRect();
      final x = from.left.round() + 5, y = from.top.round() + 5;
      pointer(a, 'pointerdown', x, y);
      pointer(web.document, 'pointermove', x + 10, y);
      await frame();
      final copy = element('[data-drag-preview]');
      expect(copy.getAttribute('data-drag-count'), '2');
      expect(copy.style.getPropertyValue('--drag-count'), '2');
      expect(
        element('[data-transfer-item="c"]').hasAttribute('data-dragging'),
        isTrue,
      );
      expect(
        element('[data-transfer-item="b"]').hasAttribute('data-moving'),
        isFalse,
      );
      expect(c.lists['todo'], ['a', 'c', 'b']);
      final doing = element('[data-transfer-list="doing"]')
          .getBoundingClientRect();
      pointer(
        web.document,
        'pointermove',
        doing.left.round() + 20,
        doing.top.round() + 60,
      );
      await frame();
      expect(c.lists, {
        'todo': ['b'],
        'doing': ['d', 'a', 'c'],
      });
      pointer(
        web.document,
        'pointerup',
        doing.left.round() + 20,
        doing.top.round() + 60,
      );
      await frame();
      final change = changes.single;
      expect(change.reason, ReorderReason.drag);
      expect(
        [change.key, change.from, change.to, change.index],
        ['a', 'todo', 'doing', 1],
      );
      expect(change.moved, [
        (key: 'a', from: 'todo'),
        (key: 'c', from: 'todo'),
      ]);
      expect(web.document.querySelector('[data-drag-preview]'), isNull);
    },
  );

  testClient(
    'a keyboard group move announces the count and keeps focus on the card picked up',
    (tester) async {
      final c = TransferController(
        initial: {
          'todo': ['a'],
          'doing': ['b', 'c'],
        },
        group: (key) => ['a', 'b'],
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
      final b = element('[data-transfer-item="b"]')..focus();
      key(b, ' ');
      await frame();
      expect(c.lists['doing'], ['a', 'b', 'c']);
      expect(
        element('[data-transfer-item="a"]').hasAttribute('data-moving'),
        isTrue,
      );
      expect(web.document.activeElement, element('[data-transfer-item="b"]'));
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(
        web.document.querySelector('[aria-live="assertive"]')?.textContent,
        contains('Picked up 2 items, doing, position 2 of 3.'),
      );
      key(element('[data-transfer-item="b"]'), 'Escape');
      await frame();
      expect(c.lists['todo'], ['a']);
    },
  );

  testClient(
    'a pointer drop lands where it points in a list that renders only the items in view',
    (tester) async {
      final c = TransferController(
        initial: {
          'todo': [for (var i = 0; i < 10; i++) 't$i'],
          'doing': ['x'],
        },
      );
      tester.pumpComponent(
        SdkTransferBoard(
          id: 'board',
          label: 'Board',
          controller: c,
          // Shows three rows from the fifth, as a scrolled virtual list does.
          listBuilder: (list, rows) => div(
            attributes: {'style': 'width:150px;height:120px'},
            list == 'todo' ? rows.skip(4).take(3).toList() : rows,
          ),
          itemBuilder: (key) =>
              div(attributes: {'style': 'height:40px'}, [.text(key)]),
        ),
      );
      await frame();
      final from = element('[data-transfer-item=x]').getBoundingClientRect();
      final to = element('[data-transfer-item=t5]').getBoundingClientRect();
      final y = to.top.round();
      pointer(
        element('[data-transfer-item=x]'),
        'pointerdown',
        from.left.round() + 5,
        from.top.round() + 5,
      );
      pointer(web.document, 'pointermove', to.left.round() + 5, y + 5);
      expect(c.lists['todo']!.indexOf('x'), 5);
      pointer(web.document, 'pointerup', to.left.round() + 5, y + 5);
      expect(c.value['todo']!.indexOf('x'), 5);
      expect(c.value['doing'], isEmpty);
    },
  );
}
