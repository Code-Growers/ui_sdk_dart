@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show Component;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

web.HTMLElement element(String selector) =>
    web.document.querySelector(selector)! as web.HTMLElement;
web.HTMLElement item(String key) =>
    element('[data-reorder-item="$key"], [data-transfer-item="$key"]');
web.KeyboardEvent press(web.Element el, String key, {bool control = false}) {
  final event = web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(
      key: key,
      ctrlKey: control,
      bubbles: true,
      cancelable: true,
    ),
  );
  el.dispatchEvent(event);
  return event;
}

Future<void> frame() {
  final done = Completer<void>();
  web.window.requestAnimationFrame(((num _) => done.complete()).toJS);
  return done.future;
}

final notes = <TreeReorderRow>[
  (key: 'inbox', depth: 0),
  (key: 'projects', depth: 0),
  (key: 'site', depth: 1),
  (key: 'copy', depth: 2),
  (key: 'app', depth: 1),
  (key: 'archive', depth: 0),
];

String outline(List<TreeReorderRow> rows) =>
    rows.map((r) => '${'  ' * r.depth}${r.key}').join('\n');

Component tree(TreeReorderController c) => div([
  SdkReorderTree(
    id: 'outline',
    label: 'Outline',
    controller: c,
    itemBuilder: (k) => span([.text(k)]),
  ),
  button(id: 'elsewhere', [.text('Elsewhere')]),
]);

void main() {
  testClient("keys a picked-up row swallows don't reach the page", (
    tester,
  ) async {
    final c = TreeReorderController(initial: notes);
    tester.pumpComponent(tree(c));
    await frame();
    final heard = <String>[];
    final listen = ((web.KeyboardEvent e) => heard.add(e.key)).toJS;
    web.document.addEventListener('keydown', listen);
    addTearDown(() => web.document.removeEventListener('keydown', listen));
    final site = item('site')..focus();
    press(site, ' ');
    heard.clear();
    final undo = press(site, 'z', control: true);
    press(site, 'x');
    expect(heard, isEmpty);
    // The browser's own shortcuts still get the modified key.
    expect(undo.defaultPrevented, isFalse);
    expect(c.draft?.key, 'site');
    press(item('site'), 'Escape');
  });

  testClient('focus moving to another row puts the picked-up row back', (
    tester,
  ) async {
    final changes = <TreeReorderChange>[];
    final c = TreeReorderController(initial: notes, onChange: changes.add);
    tester.pumpComponent(tree(c));
    await frame();
    final app = item('app')..focus();
    press(app, ' ');
    press(app, 'ArrowLeft');
    await frame();
    expect(web.document.activeElement, item('app'));
    item('inbox').focus();
    await frame();
    expect(c.draft, isNull);
    expect(outline(c.rows), outline(notes));
    expect(changes, isEmpty);
    expect(web.document.activeElement, item('inbox'));
  });

  testClient(
    'focus moving to another control puts the item back, as Tab does',
    (tester) async {
      final changes = <ReorderChange>[];
      final c = ReorderController(
        initial: ['a', 'b', 'c', 'd'],
        onChange: changes.add,
      );
      tester.pumpComponent(
        div([
          SdkReorderList(
            id: 'list',
            label: 'List',
            controller: c,
            handleSelector: 'button',
            itemBuilder: (k) => button(id: 'handle-$k', [.text(k)]),
          ),
          button(id: 'elsewhere', [.text('Elsewhere')]),
        ]),
      );
      await frame();
      final handle = element('#handle-a')..focus();
      press(handle, ' ');
      press(handle, 'ArrowDown');
      await frame();
      expect(web.document.activeElement, element('#handle-a'));
      expect(c.order, ['b', 'a', 'c', 'd']);
      final elsewhere = element('#elsewhere')..focus();
      await frame();
      expect(c.draft, isNull);
      expect(c.order, ['a', 'b', 'c', 'd']);
      expect(changes, isEmpty);
      expect(web.document.activeElement, elsewhere);
    },
  );

  testClient(
    'an item picked up from code after the app removed the one the keyboard held stays picked up when focus moves',
    (tester) async {
      final c = ReorderController(
        initial: ['a', 'b', 'c', 'd'],
        controlled: true,
      );
      tester.pumpComponent(
        div([
          SdkReorderList(
            id: 'list',
            label: 'List',
            controller: c,
            itemBuilder: (k) => span([.text(k)]),
          ),
          button(id: 'elsewhere', [.text('Elsewhere')]),
        ]),
      );
      await frame();
      final a = item('a')..focus();
      press(a, ' ');
      c.syncOrder(['b', 'c', 'd']);
      await frame();
      expect(c.draft, isNull);
      c.grab('b');
      element('#elsewhere').focus();
      await frame();
      expect(c.draft?.key, 'b');
      c.cancel();
    },
  );

  testClient('focus leaving a card picked up with the keyboard puts it back', (
    tester,
  ) async {
    final changes = <TransferChange>[];
    final c = TransferController(
      initial: {
        'todo': ['a', 'b'],
        'done': [],
      },
      onChange: changes.add,
    );
    tester.pumpComponent(
      div([
        SdkTransferBoard(
          id: 'board',
          label: 'Board',
          controller: c,
          itemBuilder: (k) => span([.text(k)]),
        ),
        button(id: 'elsewhere', [.text('Elsewhere')]),
      ]),
    );
    await frame();
    final a = item('a')..focus();
    press(a, ' ');
    press(a, 'ArrowRight');
    await frame();
    expect(c.lists['done'], ['a']);
    expect(web.document.activeElement, item('a'));
    final heard = <String>[];
    final listen = ((web.KeyboardEvent e) => heard.add(e.key)).toJS;
    web.document.addEventListener('keydown', listen);
    addTearDown(() => web.document.removeEventListener('keydown', listen));
    expect(press(item('a'), 'z', control: true).defaultPrevented, isFalse);
    expect(heard, isEmpty);
    final elsewhere = element('#elsewhere')..focus();
    await frame();
    await frame();
    expect(c.draft, isNull);
    expect(c.lists['todo'], ['a', 'b']);
    expect(changes, isEmpty);
    expect(web.document.activeElement, elsewhere);
  });

  for (final disables in [false, true]) {
    testClient(
      'move() from a button inside a row keeps focus there (disabled after: $disables)',
      (tester) async {
        final c = TreeReorderController(
          initial: [
            (key: 'intro', depth: 0),
            (key: 'welcome', depth: 1),
            (key: 'goals', depth: 1),
          ],
        );
        tester.pumpComponent(
          SdkReorderTree(
            id: 'outline',
            label: 'Outline',
            controller: c,
            itemBuilder: (k) => button(
              id: 'up-$k',
              disabled: disables && c.rows.first.key == k,
              onClick: () => c.move(k, 'intro', 0),
              [.text('Move $k up')],
            ),
          ),
        );
        await frame();
        final up = element('#up-goals')..focus();
        up.click();
        await frame();
        await frame();
        expect(c.rows.first.key, 'goals');
        expect(item('goals').nextElementSibling, item('intro'));
        expect(
          web.document.activeElement,
          disables ? item('goals') : element('#up-goals'),
        );
      },
    );
  }
}
