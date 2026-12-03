@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

@JS('Object.defineProperty')
external JSObject _define(JSObject obj, String key, JSObject descriptor);

@JS('Proxy')
extension type _Proxy._(JSObject _) implements JSObject {
  external _Proxy(JSFunction target, JSObject handler);
}

void main() {
  testClient(
    'Android Back retries vetoed dialogs and releases the parent watcher',
    (tester) async {
      final nav = web.window.navigator;
      _define(
        nav,
        'userAgent',
        {'configurable': true, 'value': 'Android'}.jsify()! as JSObject,
      );
      final original = globalContext.getProperty<JSAny?>('CloseWatcher'.toJS);
      final watchers = <web.EventTarget>[];
      final handler = JSObject()
        ..setProperty(
          'construct'.toJS,
          (() {
            final watcher = web.EventTarget();
            watchers.add(watcher);
            watcher.setProperty(
              'destroy'.toJS,
              (() => watchers.remove(watcher)).toJS,
            );
            return watcher;
          }).toJS,
        );
      globalContext.setProperty(
        'CloseWatcher'.toJS,
        _Proxy(
          globalContext.getProperty<JSFunction>('EventTarget'.toJS),
          handler,
        ),
      );
      addTearDown(() {
        nav.delete('userAgent'.toJS);
        if (original == null) {
          globalContext.delete('CloseWatcher'.toJS);
        } else {
          globalContext.setProperty('CloseWatcher'.toJS, original);
        }
      });
      final reasons = <PopupReason>[];
      final parent = DialogController<void, void>();
      final child = DialogController<void, void>(
        onOpenChange: (event) {
          if (!event.value) {
            reasons.add(event.reason);
            if (reasons.length == 1) event.cancel();
          }
        },
      );
      tester.pumpComponent(
        SdkDialog<void, void>(
          id: 'parent',
          title: 'Parent',
          controller: parent,
          content: (_) => SdkDialog<void, void>(
            id: 'child',
            title: 'Child',
            controller: child,
            modal: false,
            content: (_) => span([]),
          ),
        ),
      );
      await pumpEventQueue();
      parent.open();
      await pumpEventQueue();
      child.open();
      await pumpEventQueue();
      Future<void> back() async {
        final current = watchers.single;
        watchers.remove(current); // Native watchers are one-shot.
        current.dispatchEvent(web.Event('close'));
        await pumpEventQueue();
      }

      await back();
      expect(child.isOpen, isTrue);
      await back();
      expect(child.isOpen, isFalse);
      expect(parent.isOpen, isTrue);
      expect(reasons, [PopupReason.back, PopupReason.back]);
      await back();
      expect(parent.isOpen, isFalse);
      expect(watchers, isEmpty);
    },
  );
}
