@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

@JS('Object.defineProperty')
external JSObject _defineEventProperty(
  JSObject obj,
  String key,
  JSObject descriptor,
);

bool send(
  String id,
  String type,
  int y, {
  int x = 25,
  bool cancelable = true,
  double? time,
}) {
  final e = web.Event(
    type,
    web.EventInit(bubbles: true, cancelable: cancelable, composed: true),
  );
  if (time != null) {
    _defineEventProperty(e, 'timeStamp', {'value': time}.jsify()! as JSObject);
  }
  final point = {'clientX': x, 'clientY': y, 'identifier': 9}.jsify();
  JSObject touches(int length) => JSObject()
    ..setProperty('length'.toJS, length.toJS)
    ..setProperty('item'.toJS, ((int i) => point).toJS);
  e.setProperty('changedTouches'.toJS, touches(1));
  e.setProperty(
    'touches'.toJS,
    touches(type == 'touchend' || type == 'touchcancel' ? 0 : 1),
  );
  web.document.getElementById(id)!.dispatchEvent(e);
  return e.defaultPrevented;
}

const _rovingRoles = [
  'checkbox',
  'menuitem',
  'menuitemcheckbox',
  'menuitemradio',
  'option',
  'radio',
  'switch',
  'tab',
  'treeitem',
];

void main() {
  for (final device in ['mouse', 'pen']) {
    testClient(
      'drawer body follows a $device outside the panel and keeps controls and text selectable until the drag',
      (tester) async {
        const low = DrawerSnap.pixels(250), high = DrawerSnap.pixels(400);
        final c = DrawerController<void, void>(points: [low, high]);
        var clicks = 0;
        tester.pumpComponent(
          SdkDrawer(
            id: 'sheet',
            title: 'Files',
            trigger: 'Open',
            driver: DrawerDriver.pointer,
            controller: c,
            content: (_) => div([
              span(id: 'copy', [.text('Drag or select this text')]),
              button(id: 'action', onClick: () => clicks++, [
                span(id: 'caption', [.text('Save')]),
              ]),
              div(id: 'edit', attributes: {'contenteditable': 'true'}, []),
              div(id: 'no-drag', attributes: {'data-drawer-no-drag': ''}, []),
              div(id: 'focusable', attributes: {'tabindex': '0'}, []),
              div(id: 'slider', attributes: {'role': 'slider'}, []),
              for (final role in _rovingRoles)
                div(
                  id: role,
                  attributes: {'role': role, 'tabindex': '-1'},
                  [
                    span(id: '$role-text', [.text(role)]),
                  ],
                ),
            ]),
          ),
        );
        c.open();
        await pumpEventQueue();
        final doc = web.document;
        final sheet = doc.getElementById('sheet')! as web.HTMLElement;
        final copy = doc.getElementById('copy')!;
        void pointer(
          String type,
          web.EventTarget target,
          int y, {
          int x = 25,
          int id = 12,
        }) {
          target.dispatchEvent(
            web.PointerEvent(
              type,
              web.PointerEventInit(
                bubbles: true,
                cancelable: true,
                pointerType: device,
                pointerId: id,
                isPrimary: true,
                button: 0,
                buttons: type == 'pointerup' ? 0 : 1,
                clientX: x,
                clientY: y,
              ),
            ),
          );
        }

        void selectCopy() {
          final range = doc.createRange()..selectNodeContents(copy);
          doc.getSelection()!.removeAllRanges();
          doc.getSelection()!.addRange(range);
        }

        for (final id in [
          'caption',
          'edit',
          'no-drag',
          'focusable',
          'slider',
          // A roving item, like a menu item or an option, still takes the
          // press.
          for (final role in _rovingRoles) '$role-text',
        ]) {
          final el = doc.getElementById(id)!;
          pointer('pointerdown', el, 200);
          pointer('pointermove', doc, 125);
          expect(c.dragging, isFalse, reason: id);
          pointer('pointerup', doc, 125);
        }
        (doc.getElementById('action')! as web.HTMLElement).click();
        expect(clicks, 1);
        selectCopy();
        pointer('pointerdown', copy, 200);
        pointer('pointermove', doc, 198, x: 60);
        pointer('pointermove', doc, 125);
        expect(c.dragging, isFalse);
        expect(doc.getSelection()!.isCollapsed, isFalse);
        pointer('pointerup', doc, 125);

        pointer('pointerdown', copy, 200);
        pointer('pointermove', doc, 140, id: 13);
        pointer('pointermove', doc, 198);
        expect(c.dragging, isFalse);
        expect(doc.getSelection()!.isCollapsed, isFalse);
        pointer('pointermove', doc, 185);
        expect(c.extent, device == 'mouse' ? 261 : 257);
        expect(doc.getSelection()!.isCollapsed, isTrue);
        await pumpEventQueue();
        expect(web.window.getComputedStyle(sheet).userSelect, 'none');
        pointer('pointermove', doc, 62);
        await Future<void>.delayed(const Duration(milliseconds: 65));
        pointer('pointerup', doc, 62);
        expect(c.snap, high);
        expect(sheet.hasAttribute('data-sheet-pointer-drag'), isFalse);
        final click = web.PointerEvent(
          'click',
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            pointerId: 12,
            pointerType: device,
          ),
        );
        expect(copy.dispatchEvent(click), isFalse);
        expect(
          copy.dispatchEvent(
            web.MouseEvent(
              'click',
              web.MouseEventInit(bubbles: true, cancelable: true),
            ),
          ),
          isTrue,
        );
        c.close();
      },
    );
  }
  for (final device in ['mouse', 'touch']) {
    testClient(
      'a $device tap that catches a settling drawer lets it go on to where it '
      'was heading, and a drag past the slop can still dismiss it',
      (tester) async {
        const low = DrawerSnap.pixels(120), high = DrawerSnap.pixels(300);
        final reasons = <DrawerSnapReason>[];
        final c = DrawerController<void, void>(
          points: [low, high],
          onSnapChange: (change) => reasons.add(change.reason),
        );
        tester.pumpComponent(
          SdkDrawer<void, void>(
            id: 'settling',
            title: 'Files',
            trigger: 'Open',
            driver: DrawerDriver.pointer,
            controller: c,
            content: (_) => div([
              span(id: 'settling-text', [.text('Body')]),
            ]),
          ),
        );
        c.open();
        await pumpEventQueue();
        final panel = web.document.getElementById('settling')!;
        final text = web.document.getElementById('settling-text')!;
        final y = text.getBoundingClientRect().top.round() + 4;
        // A flick up from the low snap point: the spring heads for the high
        // one, and the tap lands early, nearer the low one.
        Future<double> flick() async {
          c.startDrag();
          c.dragBy(-20);
          c.endDrag(velocity: -3);
          expect(c.snap, high);
          await pumpEventQueue();
          final spring = panel.getAnimations().toDart.single;
          spring.pause();
          spring.currentTime = 16.toJS;
          reasons.clear();
          return panel.getBoundingClientRect().height;
        }

        void press(String type, int at) {
          if (device == 'touch') {
            send('settling-text', switch (type) {
              'down' => 'touchstart',
              'move' => 'touchmove',
              _ => 'touchend',
            }, at);
            return;
          }
          (type == 'down' ? text : web.document).dispatchEvent(
            web.PointerEvent(
              switch (type) {
                'down' => 'pointerdown',
                'move' => 'pointermove',
                _ => 'pointerup',
              },
              web.PointerEventInit(
                bubbles: true,
                cancelable: true,
                pointerType: 'mouse',
                pointerId: 21,
                isPrimary: true,
                button: 0,
                buttons: type == 'up' ? 0 : 1,
                clientX: 25,
                clientY: at,
              ),
            ),
          );
        }

        final shown = await flick();
        expect(shown, lessThan(210));
        press('down', y);
        expect(c.dragging, isTrue);
        press('move', y + 2);
        press('up', y + 2);
        expect((c.isOpen, c.snap, c.dragging), (true, high, false));
        expect(c.motion?.to, 300);
        expect(reasons, isEmpty);

        await flick();
        press('down', y);
        press('move', y + 40);
        press('up', y + 40);
        // A quick drag down past the slop dismisses it.
        expect(c.isOpen, isFalse);
      },
    );
  }
  for (final expand in [true, false]) {
    testClient(
      'pointer drawer hands a body touch between its sheet and list (expand=$expand)',
      (tester) async {
        const low = DrawerSnap.pixels(180), high = DrawerSnap.pixels(300);
        final c = DrawerController<void, void>(
          points: [low, high],
          expandOnScroll: expand,
        );
        tester.pumpComponent(
          SdkDrawer(
            id: 'body-sheet',
            title: 'Files',
            trigger: 'Open',
            driver: DrawerDriver.pointer,
            controller: c,
            content: (_) => div([
              div(id: 'plain', [.text('Drag here')]),
              div(id: 'ignored', attributes: {'data-drawer-no-drag': ''}, []),
              div(
                id: 'files',
                attributes: {
                  'style':
                      'height:45px;overflow:auto;overscroll-behavior:contain',
                },
                [
                  div(attributes: {'style': 'height:800px'}, []),
                ],
              ),
            ]),
          ),
        );
        c.open();
        await pumpEventQueue();
        // Only the list scrolls in this fixture.
        (web.document.getElementById('body-sheet')! as web.HTMLElement)
                .style
                .overflow =
            'hidden';
        final list = web.document.getElementById('files')! as web.HTMLElement;
        send('ignored', 'touchstart', 180);
        send('ignored', 'touchmove', 120);
        expect(c.dragging, isFalse);
        send('ignored', 'touchend', 120);
        send('plain', 'touchstart', 180);
        send('plain', 'touchmove', 176, x: 65);
        send('plain', 'touchmove', 120);
        expect(c.dragging, isFalse);
        send('plain', 'touchend', 120);
        send('plain', 'touchstart', 180);
        send('plain', 'touchmove', 150);
        expect(c.extent, 202);
        send('plain', 'touchcancel', 150);
        expect(c.snap, low);
        await Future<void>.delayed(const Duration(milliseconds: 600));

        send('files', 'touchstart', 200);
        expect(send('files', 'touchmove', 198), expand);
        expect(c.dragging, isFalse);
        send('files', 'touchmove', 170);
        expect(c.dragging, expand);
        if (expand) {
          expect(c.extent, 202);
          send('files', 'touchmove', 40);
          expect(c.extent, 300);
          expect(list.scrollTop, 32);
          send('files', 'touchmove', 35);
          expect(list.scrollTop, 37);
          await Future<void>.delayed(const Duration(milliseconds: 70));
          send('files', 'touchend', 35);
          expect(c.snap, high);
        } else {
          expect(c.extent, 180);
          send('files', 'touchend', 170);
          c.setSnap(high);
        }
        list.scrollTop = 55;
        send('files', 'touchstart', 100);
        expect(send('files', 'touchmove', 120), isFalse);
        expect(c.dragging, isFalse);
        list.scrollTop = 0;
        send('files', 'touchmove', 140, cancelable: false);
        expect(c.dragging, isTrue);
        expect(list.style.overscrollBehaviorY, 'none');
        send('files', 'touchmove', 190, cancelable: false);
        expect(c.extent, 250);
        send('files', 'touchcancel', 190);
        expect(c.snap, high);
        expect(list.style.overscrollBehavior, 'contain');
        c.close();
      },
    );
  }

  testClient(
    'logical start drawer transfers travel into an RTL list and coasts after release',
    (tester) async {
      const low = DrawerSnap.pixels(150), high = DrawerSnap.pixels(250);
      final c = DrawerController<void, void>(
        side: DrawerSide.start,
        points: [low, high],
      );
      tester.pumpComponent(
        div(
          attributes: {'dir': 'rtl'},
          [
            SdkDrawer(
              id: 'side',
              title: 'Files',
              trigger: 'Open',
              driver: DrawerDriver.pointer,
              controller: c,
              content: (_) => div(
                id: 'strip',
                attributes: {
                  'style': 'width:90px;overflow-x:auto;direction:rtl',
                },
                [
                  div(attributes: {'style': 'width:1800px;height:5px'}, []),
                ],
              ),
            ),
          ],
        ),
      );
      c.open();
      await pumpEventQueue();
      final sheet = web.document.getElementById('side')! as web.HTMLElement;
      sheet.dir = 'rtl';
      final strip = web.document.getElementById('strip')! as web.HTMLElement;
      strip.scrollLeft = -400;
      send('strip', 'touchstart', 50, x: 210, time: 0);
      send('strip', 'touchmove', 50, x: 150, time: 16);
      expect(c.extent, 202);
      send('strip', 'touchmove', 50, x: 70, time: 32);
      expect(c.extent, 250);
      expect(strip.scrollLeft, -432);
      send('strip', 'touchmove', 50, x: 45, time: 48);
      send('strip', 'touchend', 50, x: 45, time: 49);
      expect(c.snap, high);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(strip.scrollLeft, lessThan(-457));
      send('strip', 'touchstart', 50, x: 45);
      final stopped = strip.scrollLeft;
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(strip.scrollLeft, stopped);
      send('strip', 'touchcancel', 50, x: 45);
      c.close();
    },
  );

  testClient(
    'a drag inside a popup opened from a drawer leaves the drawer where it is',
    (tester) async {
      final c = DrawerController<void, void>();
      tester.pumpComponent(
        SdkDrawer<void, void>(
          id: 'around',
          title: 'Files',
          trigger: 'Open',
          driver: DrawerDriver.pointer,
          controller: c,
          content: (_) => div([
            span(id: 'body', [.text('Body')]),
            div(
              attributes: {'popover': 'manual'},
              id: 'nested',
              [
                span(id: 'notes', [.text('Notes')]),
              ],
            ),
          ]),
        ),
      );
      c.open();
      await pumpEventQueue();
      (web.document.getElementById('nested')! as web.HTMLElement).showPopover();
      send('notes', 'touchstart', 100);
      send('notes', 'touchmove', 200);
      expect(c.dragging, isFalse);
      send('notes', 'touchend', 200);
      send('body', 'touchstart', 100);
      send('body', 'touchmove', 200);
      expect(c.dragging, isTrue);
      send('body', 'touchcancel', 200);
    },
  );
}
