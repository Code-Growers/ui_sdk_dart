@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show Component;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/controller_view.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream reorder.test.ts and tree-reorder.test.ts pointer cases
// on the Jaspr sortable list and outline.
web.HTMLElement row(String key) =>
    web.document.querySelector('[data-reorder-item="$key"]')!
        as web.HTMLElement;

bool pointer(web.EventTarget el, String type, int x, int y) => el.dispatchEvent(
  web.PointerEvent(
    type,
    web.PointerEventInit(
      clientX: x,
      clientY: y,
      pointerId: 22,
      pointerType: 'mouse',
      isPrimary: true,
      buttons: type == 'pointerup' || type == 'pointercancel' ? 0 : 1,
      bubbles: true,
      cancelable: true,
    ),
  ),
);

bool escape() => web.document.dispatchEvent(
  web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
  ),
);

Future<void> nextFrame() {
  final frame = Completer<void>();
  web.window.requestAnimationFrame(((num _) => frame.complete()).toJS);
  return frame.future;
}

Component rows(String key) =>
    div(attributes: {'style': 'height:40px'}, [.text(key)]);

void main() {
  late List<ReorderChange> changes;
  late ReorderController c;

  Future<(int, int)> mountList(ClientTester tester) async {
    changes = [];
    c = ReorderController(initial: ['a', 'b', 'c', 'd'], onChange: changes.add);
    tester.pumpComponent(
      SdkReorderList(
        id: 'list',
        label: 'Files',
        controller: c,
        itemBuilder: rows,
      ),
    );
    await pumpEventQueue();
    final box = row('a').getBoundingClientRect();
    return (box.left.round() + 10, box.top.round() + 20);
  }

  testClient("a press that doesn't move is a click, and changes nothing", (
    tester,
  ) async {
    final (x, y) = await mountList(tester);
    pointer(row('a'), 'pointerdown', x, y);
    pointer(web.document, 'pointerup', x, y);
    await nextFrame();
    expect(c.draft, isNull);
    expect(c.value, ['a', 'b', 'c', 'd']);
    expect(changes, isEmpty);
  });

  testClient(
    'pointercancel, like the browser taking over for a scroll, puts the item back',
    (tester) async {
      final (x, y) = await mountList(tester);
      pointer(row('a'), 'pointerdown', x, y);
      pointer(web.document, 'pointermove', x, y + 85);
      await nextFrame();
      expect(c.draft, isNotNull);
      expect(c.order, isNot(['a', 'b', 'c', 'd']));
      pointer(web.document, 'pointercancel', x, y + 85);
      await nextFrame();
      expect(c.draft, isNull);
      expect(c.order, ['a', 'b', 'c', 'd']);
      expect(c.value, ['a', 'b', 'c', 'd']);
      expect(changes, isEmpty);
    },
  );

  testClient('destroying the list mid-drag stops following the pointer', (
    tester,
  ) async {
    changes = [];
    c = ReorderController(initial: ['a', 'b', 'c', 'd'], onChange: changes.add);
    final view = InputController();
    tester.pumpComponent(
      ControllerView(
        controller: view,
        builder: () => view.value == 'gone'
            ? div([])
            : SdkReorderList(
                id: 'list',
                label: 'Files',
                controller: c,
                itemBuilder: rows,
              ),
      ),
    );
    await pumpEventQueue();
    final box = row('a').getBoundingClientRect();
    final x = box.left.round() + 10, y = box.top.round() + 20;
    pointer(row('a'), 'pointerdown', x, y);
    pointer(web.document, 'pointermove', x, y + 85);
    await nextFrame();
    expect(c.draft, isNotNull);
    view.setValue('gone');
    await pumpEventQueue();
    expect(c.draft, isNull);
    // The document listeners are gone: a move, Escape and release reach
    // nothing of the list's.
    expect(pointer(web.document, 'pointermove', x, y + 10), true);
    expect(escape(), true);
    expect(pointer(web.document, 'pointerup', x, y + 10), true);
    await nextFrame();
    expect(c.draft, isNull);
    expect(c.value, ['a', 'b', 'c', 'd']);
    expect(changes, isEmpty);
  });

  testClient('Escape during a drag puts the rows back', (tester) async {
    final changes = <TreeReorderChange>[];
    final outline = TreeReorderController(
      initial: [
        (key: 'inbox', depth: 0),
        (key: 'projects', depth: 0),
        (key: 'site', depth: 1),
        (key: 'archive', depth: 0),
      ],
      onChange: changes.add,
    );
    final before = outline.value;
    tester.pumpComponent(
      SdkReorderTree(
        id: 'outline',
        label: 'Outline',
        controller: outline,
        itemBuilder: rows,
      ),
    );
    await nextFrame();
    final box = row('inbox').getBoundingClientRect();
    final x = box.left.round() + 4, y = box.top.round() + 10;
    pointer(row('inbox'), 'pointerdown', x, y);
    pointer(web.document, 'pointermove', x, y + 80);
    await nextFrame();
    expect(outline.draft, isNotNull);
    expect(escape(), false);
    pointer(web.document, 'pointerup', x, y + 80);
    await nextFrame();
    expect(outline.draft, isNull);
    expect(outline.value, before);
    expect(changes, isEmpty);
  });
}
