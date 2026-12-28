@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

web.HTMLElement row(String key) =>
    web.document.querySelector('[data-reorder-item="$key"]')!
        as web.HTMLElement;
bool press(web.Element el, String key) => el.dispatchEvent(
  web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
  ),
);
void pointer(web.EventTarget el, String type, int x, int y, {int? buttons}) =>
    el.dispatchEvent(
      web.PointerEvent(
        type,
        web.PointerEventInit(
          clientX: x,
          clientY: y,
          pointerId: 22,
          pointerType: 'mouse',
          isPrimary: true,
          buttons: buttons ?? (type == 'pointerup' ? 0 : 1),
          bubbles: true,
          cancelable: true,
        ),
      ),
    );

Future<void> nextFrame() {
  final frame = Completer<void>();
  web.window.requestAnimationFrame(((num _) => frame.complete()).toJS);
  return frame.future;
}

void main() {
  for (final usePointer in [false, true]) {
    testClient(
      'outline supports nesting a branch below a collapsed row (pointer=$usePointer)',
      (tester) async {
        final changes = <TreeReorderChange>[];
        final c = TreeReorderController(
          initial: [
            (key: 'parent', depth: 0),
            (key: 'hidden', depth: 1),
            (key: 'branch', depth: 0),
            (key: 'child', depth: 1),
          ],
          visible: (k) => k != 'hidden',
          onChange: changes.add,
        );
        tester.pumpComponent(
          SdkReorderTree(
            id: 'outline',
            label: 'Outline',
            controller: c,
            preview: usePointer,
            itemBuilder: (k) =>
                div(attributes: {'style': 'height:40px'}, [.text(k)]),
          ),
        );
        await nextFrame();
        expect(row('parent').getAttribute('aria-expanded'), 'false');
        expect(
          web.document.querySelector('[data-reorder-item="hidden"]'),
          isNull,
        );
        final el = row('branch')..focus();
        if (usePointer) {
          final r = el.getBoundingClientRect();
          final x = r.left.round() + 4, y = r.top.round() + 8;
          pointer(el, 'pointerdown', x, y);
          pointer(web.document, 'pointermove', x + 26, y);
          await nextFrame();
          expect(
            web.document
                .querySelector('[data-drag-preview]')
                ?.getAttribute('data-drag-count'),
            '2',
          );
          pointer(web.document, 'pointerup', x + 26, y);
        } else {
          press(el, ' ');
          press(el, 'ArrowRight');
          press(el, 'Enter');
        }
        await nextFrame();
        expect(changes.single.place, (parent: 'parent', index: 1));
        expect(row('branch').getAttribute('aria-level'), '2');
        expect(row('child').getAttribute('aria-level'), '3');
        expect(row('branch').getAttribute('aria-setsize'), '2');
        expect(row('branch').getAttribute('aria-posinset'), '2');
        expect(row('branch').style.paddingInlineStart, '24px');
        expect(web.document.activeElement, row('branch'));
      },
    );
  }
  testClient(
    'keyboard and imperative group moves retain focus on their originating control',
    (tester) async {
      final changes = <ReorderChange>[];
      final c = ReorderController(
        initial: ['a', 'b', 'c', 'd'],
        group: (_) => ['b', 'd'],
        onChange: changes.add,
      );
      tester.pumpComponent(
        SdkReorderList(
          id: 'list',
          label: 'Files',
          controller: c,
          itemBuilder: (key) => div([
            span([.text('File $key')]),
            button(id: 'up-$key', onClick: () => c.move(key, 0), [
              .text('To top'),
            ]),
          ]),
        ),
      );
      await pumpEventQueue();
      row('a').focus();
      press(row('a'), 'ArrowDown');
      expect(web.document.activeElement, row('b'));
      press(row('b'), ' ');
      press(row('b'), 'End');
      expect(c.order, ['a', 'c', 'b', 'd']);
      expect(press(row('b'), 'x'), false);
      press(row('b'), 'Enter');
      await nextFrame();
      expect(web.document.activeElement, row('b'));
      expect(changes.single.reason, ReorderReason.moveKey);
      expect(row('b').hasAttribute('data-moving'), false);
      final control =
          web.document.getElementById('up-d') as web.HTMLButtonElement;
      control.focus();
      control.click();
      await nextFrame();
      expect(c.order.first, 'd');
      expect(web.document.activeElement, web.document.getElementById('up-d'));
      final held = row('a')..focus();
      press(held, ' ');
      expect(press(held, 'Tab'), true);
      expect(c.draft, isNull);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(
        web.document.querySelector('[aria-live="assertive"]')?.textContent,
        contains('Moved 3 items back'),
      );
    },
  );

  testClient(
    'a stationary preview drag keeps finding new rows as the list scrolls',
    (tester) async {
      final c = ReorderController(initial: [for (var i = 0; i < 30; i++) '$i']);
      tester.pumpComponent(
        div(
          id: 'viewport',
          attributes: {'style': 'height:150px;overflow:auto'},
          [
            SdkReorderList(
              id: 'list',
              label: 'Files',
              controller: c,
              preview: true,
              itemBuilder: (key) =>
                  div(attributes: {'style': 'height:40px'}, [.text(key)]),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final list = web.document.getElementById('viewport')!;
      final r = list.getBoundingClientRect();
      final x = r.left.round() + 24, y = r.top.round() + 145;
      pointer(row('0'), 'pointerdown', x, r.top.round() + 10);
      pointer(web.document, 'pointermove', x, y);
      final limit = Stopwatch()..start();
      while (c.order.indexOf('0') < 6 &&
          limit.elapsed < const Duration(seconds: 3)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(list.scrollTop, greaterThan(80));
      expect(c.order.indexOf('0'), greaterThanOrEqualTo(6));
      pointer(web.document, 'pointerup', x, y);
      final offset = list.scrollTop;
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(list.scrollTop, offset);
      expect(c.value.indexOf('0'), greaterThanOrEqualTo(6));
    },
  );

  for (final preview in [false, true]) {
    testClient(
      'a pointer drag reorders real rows and clears its preview or translation (preview=$preview)',
      (tester) async {
        final changes = <ReorderChange>[];
        final c = ReorderController(
          initial: ['a', 'b', 'c'],
          onChange: changes.add,
        );
        tester.pumpComponent(
          SdkReorderList(
            id: 'list',
            label: 'Files',
            controller: c,
            preview: preview,
            itemBuilder: (key) =>
                div(attributes: {'style': 'height:40px'}, [.text(key)]),
          ),
        );
        await pumpEventQueue();
        final first = row('a'), box = first.getBoundingClientRect();
        final x = box.left.round() + 10, y = box.top.round() + 10;
        pointer(first, 'pointerdown', x, y);
        pointer(web.document, 'pointermove', x + 1, y + 1);
        expect(c.draft, isNull);
        expect(press(first, 'Escape'), true);
        pointer(web.document, 'pointermove', x, y + 96);
        await Future<void>.delayed(const Duration(milliseconds: 75));
        expect(c.order, ['b', 'c', 'a']);
        expect(c.value, ['a', 'b', 'c']);
        expect(
          web.document.querySelector('[data-drag-preview]') != null,
          preview,
        );
        if (!preview) {
          expect(row('a').style.getPropertyValue('--drag-y'), isNotEmpty);
        }
        pointer(
          web.document,
          preview ? 'pointerup' : 'pointermove',
          x,
          y + 96,
          buttons: 0,
        );
        expect(changes.single.reason, ReorderReason.drag);
        expect(changes.single.details.input.event, isA<web.PointerEvent>());
        expect(c.value, ['b', 'c', 'a']);
        expect(web.document.querySelector('[data-drag-preview]'), isNull);
        expect(row('a').style.getPropertyValue('--drag-y'), isEmpty);
        final last = row('a').getBoundingClientRect();
        pointer(row('a'), 'pointerdown', x, last.top.round() + 8);
        pointer(web.document, 'pointermove', x, y);
        press(row('a'), 'Escape');
        expect(c.draft, isNull);
        expect(changes, hasLength(1));
        pointer(web.document, 'pointerup', x, y);
      },
    );
  }

  testClient(
    "a dragged row takes the next row's place once its edge passes the middle",
    (tester) async {
      final c = ReorderController(initial: ['a', 'b', 'c']);
      tester.pumpComponent(
        SdkReorderList(
          id: 'list',
          label: 'Files',
          controller: c,
          itemBuilder: (key) =>
              div(attributes: {'style': 'height:40px'}, [.text(key)]),
        ),
      );
      await pumpEventQueue();
      final box = row('a').getBoundingClientRect();
      final x = box.left.round() + 10, top = box.top.round();
      final height = box.height;
      // Held near its top, the pointer is still inside the row's own place.
      pointer(row('a'), 'pointerdown', x, top + 2);
      pointer(web.document, 'pointermove', x, top + 2 + (height * .4).round());
      await nextFrame();
      expect(c.order, ['a', 'b', 'c']);
      pointer(web.document, 'pointermove', x, top + 2 + (height * .6).round());
      await nextFrame();
      expect(c.order, ['b', 'a', 'c']);
      pointer(web.document, 'pointerup', x, top + 2 + (height * .6).round());
      expect(c.value, ['b', 'a', 'c']);
    },
  );
}
