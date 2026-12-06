@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/modal_touch_guard.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

@JS('Object.defineProperty')
external JSObject _define(JSObject obj, JSString key, JSObject descriptor);
@JS('Reflect.deleteProperty')
external bool _remove(JSObject obj, JSString key);

void main() {
  testClient(
    'modal contains page drags but allows scrollable content, sliders, pinch and tap activation on iOS',
    (tester) async {
      final nav = web.window.navigator;
      _define(
        nav,
        'platform'.toJS,
        {'configurable': true, 'value': 'iPhone'}.jsify()! as JSObject,
      );
      addTearDown(() => _remove(nav, 'platform'.toJS));
      var clicks = 0;
      final parent = DialogController<void, void>();
      final child = DialogController<void, void>();
      final drawer = DrawerController<void, void>(
        points: const [DrawerSnap.pixels(250)],
      );
      tester.pumpComponent(
        div([
          SdkDrawer<void, void>(
            id: 'drawer',
            title: 'Files',
            trigger: 'Open',
            controller: drawer,
            driver: DrawerDriver.scrollSnap,
            content: (_) => span([]),
          ),
          SdkDialog<void, void>(
            id: 'parent',
            title: 'Parent',
            controller: parent,
            keepMounted: true,
            content: (_) => div([
              button(id: 'action', onClick: () => clicks++, [.text('Action')]),
              input(id: 'slider', type: InputType.range),
              div(
                id: 'scroller',
                attributes: {'style': 'height:40px;overflow:auto'},
                [
                  div(id: 'long', attributes: {'style': 'height:160px'}, []),
                ],
              ),
              SdkDialog<void, void>(
                id: 'child',
                title: 'Child',
                controller: child,
                content: (_) => span([]),
              ),
            ]),
          ),
        ]),
      );
      parent.open();
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      bool send(String id, String type, int y, {int fingers = 1}) {
        final e = web.Event(
          type,
          web.EventInit(bubbles: true, cancelable: true, composed: true),
        );
        final point = {'clientX': 0, 'clientY': y}.jsify();
        final touches = JSObject()
          ..setProperty('length'.toJS, fingers.toJS)
          ..setProperty('item'.toJS, ((int i) => point).toJS);
        e.setProperty('touches'.toJS, touches);
        el(id).dispatchEvent(e);
        return e.defaultPrevented;
      }

      expect(el('parent').hasAttribute('data-scroll-guard'), isTrue);
      expect(
        web.window.getComputedStyle(el('long')).overscrollBehaviorY,
        'contain',
      );
      send('action', 'touchstart', 0);
      expect(send('action', 'touchmove', 4), isTrue);
      expect(send('action', 'touchend', 4), isTrue);
      expect(clicks, 1);
      send('action', 'touchstart', 0);
      expect(send('action', 'touchmove', 20), isTrue);
      expect(send('action', 'touchend', 20), isFalse);
      expect(clicks, 1);
      for (final id in ['long', 'slider']) {
        send(id, 'touchstart', 0);
        expect(send(id, 'touchmove', 20), isFalse);
      }
      send('action', 'touchstart', 0, fingers: 2);
      expect(send('action', 'touchmove', 20, fingers: 2), isFalse);
      child.open();
      await pumpEventQueue();
      expect(el('child').hasAttribute('data-scroll-guard'), isTrue);
      child.close();
      await pumpEventQueue();
      send('action', 'touchstart', 0);
      expect(send('action', 'touchmove', 20), isTrue);
      parent.close();
      await pumpEventQueue();
      expect(el('parent').hasAttribute('data-scroll-guard'), isFalse);
      send('parent', 'touchstart', 0);
      expect(send('parent', 'touchmove', 20), isFalse);
      drawer.open();
      await pumpEventQueue();
      expect(el('drawer').hasAttribute('data-scroll-guard'), isTrue);
      expect(
        web.window.getComputedStyle(el('drawer-surface')).overscrollBehaviorY,
        'auto',
      );
      expect(
        web.window
            .getComputedStyle(
              el('drawer').querySelector('[data-slot=drawer-viewport]')!,
            )
            .overscrollBehaviorY,
        'contain',
      );
      drawer.close();
    },
  );

  // Port of upstream scroll-lock-tap.test.ts "on iOS, a modal in a shadow root
  // scrolls by touch and its wobbling taps click": the guard reads the touched
  // element through the shadow boundary, not the host.
  test(
    'a modal in a shadow root scrolls by touch and its wobbling taps click',
    () {
      final host = web.document.createElement('div');
      web.document.body!.append(host);
      addTearDown(() => host.remove());
      final root = host.attachShadow(web.ShadowRootInit(mode: 'open'));
      final dialog = web.document.createElement('dialog') as web.HTMLElement;
      root.append(dialog);
      final scroller = web.document.createElement('div') as web.HTMLElement
        ..setAttribute('style', 'height:40px;overflow-y:auto');
      dialog.append(scroller);
      final text = web.document.createElement('p') as web.HTMLElement
        ..setAttribute('style', 'height:160px;margin:0');
      scroller.append(text);
      final close = web.document.createElement('button') as web.HTMLElement;
      dialog.append(close);
      var clicks = 0;
      close.addEventListener('click', ((web.Event _) => clicks++).toJS);
      (dialog as web.HTMLDialogElement).show();
      final guard = ModalTouchGuard()..update(dialog);
      addTearDown(() => guard.update(null));
      bool send(web.Element target, String type, int y) {
        final e = web.Event(
          type,
          web.EventInit(bubbles: true, cancelable: true, composed: true),
        );
        final point = {'clientX': 10, 'clientY': y}.jsify();
        final touches = JSObject()
          ..setProperty('length'.toJS, (type == 'touchend' ? 0 : 1).toJS)
          ..setProperty('item'.toJS, ((int i) => point).toJS);
        e.setProperty('touches'.toJS, touches);
        target.dispatchEvent(e);
        return e.defaultPrevented;
      }

      send(text, 'touchstart', 10);
      expect(send(text, 'touchmove', 40), isFalse);
      send(text, 'touchend', 40);
      send(close, 'touchstart', 10);
      send(close, 'touchmove', 12);
      expect(send(close, 'touchend', 12), isTrue);
      expect(clicks, 1);
    },
  );
}
