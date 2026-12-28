@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'focus_fixture.dart';

// Ports of upstream hold.test.ts `bindHold` cases.
web.PointerEvent pointer(String type, {String kind = 'touch', int? buttons}) =>
    web.PointerEvent(
      type,
      web.PointerEventInit(
        bubbles: true,
        cancelable: true,
        pointerId: 1,
        pointerType: kind,
        button: 0,
        buttons: buttons ?? (type == 'pointerup' ? 0 : 1),
        isPrimary: true,
      ),
    );

web.KeyboardEvent key(String type, [String name = ' ']) => web.KeyboardEvent(
  type,
  web.KeyboardEventInit(bubbles: true, cancelable: true, key: name),
);

const delay = Duration(milliseconds: 40);
Future<void> pastDelay() => Future<void>.delayed(delay * 3);

void main() {
  late web.HTMLElement el;
  late List<int> holds;
  late List<HoldEndDetails<web.Event>> ends;

  Future<void> setup(ClientTester tester, {List<String>? keys}) async {
    tester.pumpComponent(button(id: 'target', [.text('Press')]));
    await pumpEventQueue();
    el = web.document.getElementById('target')! as web.HTMLElement;
    holds = [];
    ends = [];
    final stop = keys == null
        ? bindHold(
            el,
            delay: delay,
            onHold: (_, count) {
              holds.add(count);
              return null;
            },
            onEnd: ends.add,
          )
        : bindHold(
            el,
            delay: delay,
            keys: keys,
            onHold: (_, count) {
              holds.add(count);
              return null;
            },
            onEnd: ends.add,
          );
    addTearDown(stop);
  }

  testClient('a pointer press is canceled when the element loses focus', (
    tester,
  ) async {
    await setup(tester);
    focusOn(el);
    el.dispatchEvent(pointer('pointerdown'));
    blurFrom(el);
    await pastDelay();
    expect(holds, isEmpty);
    expect(ends.single.cancelled, true);
    expect(ends.single.input, HoldInput.touch);
  });

  testClient("a keydown another handler prevented doesn't start a press", (
    tester,
  ) async {
    await setup(tester);
    el.addEventListener(
      'keydown',
      ((web.Event e) => e.preventDefault()).toJS,
      true.toJS,
    );
    el.focus();
    el.dispatchEvent(key('keydown'));
    await pastDelay();
    expect(holds, isEmpty);
    expect(el.hasAttribute('data-holding'), false);
  });

  testClient('a mouse released outside the window ends the press', (
    tester,
  ) async {
    await setup(tester);
    el.dispatchEvent(pointer('pointerdown', kind: 'mouse'));
    expect(el.hasAttribute('data-holding'), true);
    web.document.dispatchEvent(
      pointer('pointermove', kind: 'mouse', buttons: 0),
    );
    expect(ends.single.cancelled, false);
    expect(el.hasAttribute('data-holding'), false);
    await pastDelay();
    expect(holds, isEmpty);
  });

  testClient('leaves keys alone when keys is empty', (tester) async {
    await setup(tester, keys: const []);
    el.focus();
    final down = key('keydown');
    el.dispatchEvent(down);
    await pastDelay();
    expect(down.defaultPrevented, false);
    expect(holds, isEmpty);
  });

  testClient("keeps a long press from opening the browser's context menu", (
    tester,
  ) async {
    await setup(tester);
    el.dispatchEvent(pointer('pointerdown'));
    final menu = web.MouseEvent(
      'contextmenu',
      web.MouseEventInit(bubbles: true, cancelable: true),
    );
    el.dispatchEvent(menu);
    expect(menu.defaultPrevented, true);
    web.document.dispatchEvent(pointer('pointerup'));
  });

  testClient(
    "a held touch press swallows a click sent a task after its release, and a tap after it doesn't",
    (tester) async {
      await setup(tester);
      var clicks = 0;
      el.addEventListener('click', ((web.Event _) => clicks++).toJS);
      el.dispatchEvent(pointer('pointerdown'));
      await pastDelay();
      el.dispatchEvent(pointer('pointerup'));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      el.click();
      expect(clicks, 0);
      el.dispatchEvent(pointer('pointerdown'));
      el.dispatchEvent(pointer('pointerup'));
      el.click();
      expect(clicks, 1);
    },
  );

  testClient(
    'a held mouse press lets a click a task after its release through',
    (tester) async {
      await setup(tester);
      var clicks = 0;
      el.addEventListener('click', ((web.Event _) => clicks++).toJS);
      el.dispatchEvent(pointer('pointerdown', kind: 'mouse'));
      await pastDelay();
      el.dispatchEvent(pointer('pointerup', kind: 'mouse'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      el.click();
      expect(clicks, 1);
    },
  );

  for (final type in ['pointerup', 'pointercancel']) {
    testClient(
      'a $type that a handler in the page stops still ends the press',
      (tester) async {
        await setup(tester);
        el.addEventListener(
          type,
          ((web.Event event) => event.stopPropagation()).toJS,
        );
        el.dispatchEvent(pointer('pointerdown'));
        await pastDelay();
        expect(holds, [1]);
        el.dispatchEvent(pointer(type));
        expect(ends.single.cancelled, type == 'pointercancel');
        expect(el.hasAttribute('data-holding'), false);
      },
    );
  }
}
