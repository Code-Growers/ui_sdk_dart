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

/// Ports of the upstream popover, menu, select, combobox and date picker
/// specs for Android's back gesture: it closes the open popup with the reason
/// `back`, the top one of nested popups only, and a popup that isn't
/// dismissible stays open and hears the attempt.
final watchers = <web.EventTarget>[];

void _fakeAndroid() {
  final nav = web.window.navigator;
  _define(
    nav,
    'userAgent',
    {'configurable': true, 'value': 'Android'}.jsify()! as JSObject,
  );
  final original = globalContext.getProperty<JSAny?>('CloseWatcher'.toJS);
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
    _Proxy(globalContext.getProperty<JSFunction>('EventTarget'.toJS), handler),
  );
  addTearDown(() {
    watchers.clear();
    nav.delete('userAgent'.toJS);
    if (original == null) {
      globalContext.delete('CloseWatcher'.toJS);
    } else {
      globalContext.setProperty('CloseWatcher'.toJS, original);
    }
  });
}

Future<void> _settle() async {
  for (var i = 0; i < 3; i++) {
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }
}

/// A back gesture with a user activation: the newest watcher hears cancel.
Future<void> _back() async {
  final watcher = watchers.last;
  final cancel = web.Event('cancel', web.EventInit(cancelable: true));
  watcher.dispatchEvent(cancel);
  if (!cancel.defaultPrevented) {
    watchers.remove(watcher);
    watcher.dispatchEvent(web.Event('close'));
  }
  await _settle();
}

void main() {
  testClient('Back closes an open popover with the reason back', (
    tester,
  ) async {
    _fakeAndroid();
    final reasons = <PopupReason>[];
    final c = PopoverController<void, void>(
      onOpenChange: (e) => reasons.add(e.reason),
    );
    tester.pumpComponent(
      SdkPopover<void, void>(
        id: 'pop',
        label: 'Details',
        trigger: 'Details',
        controller: c,
        content: (_) => span([.text('Body')]),
      ),
    );
    c.open();
    await _settle();
    expect(watchers, hasLength(1));
    await _back();
    expect(c.isOpen, isFalse);
    expect(reasons.last, PopupReason.back);
    expect(watchers, isEmpty);
  });

  testClient('a popover that is not dismissible hears Back and stays open', (
    tester,
  ) async {
    _fakeAndroid();
    final attempts = <PopupReason>[];
    final c = PopoverController<void, void>(
      dismissible: false,
      onDismissAttempt: attempts.add,
    );
    tester.pumpComponent(
      SdkPopover<void, void>(
        id: 'kept',
        label: 'Details',
        trigger: 'Details',
        controller: c,
        content: (_) => span([.text('Body')]),
      ),
    );
    c.open();
    await _settle();
    await _back();
    expect(c.isOpen, isTrue);
    expect(attempts, [PopupReason.back]);
    expect(watchers, hasLength(1), reason: 'It keeps holding Back.');
    c.close();
    await _settle();
  });

  testClient('Back closes an open submenu first, then its menu', (
    tester,
  ) async {
    _fakeAndroid();
    final c = SdkMenuController(const [
      MenuEntry(
        'more',
        'More',
        kind: MenuEntryKind.submenu,
        children: [MenuEntry('copy', 'Copy')],
      ),
      MenuEntry('edit', 'Edit'),
    ]);
    tester.pumpComponent(SdkMenu(id: 'm', label: 'Actions', controller: c));
    c.show();
    await _settle();
    c.enter('more');
    await _settle();
    expect(c.path, ['more']);
    await _back();
    expect(c.open, isTrue);
    expect(c.path, isEmpty);
    await _back();
    expect(c.open, isFalse);
  });

  testClient('Back closes an open select list', (tester) async {
    _fakeAndroid();
    final c = SelectController(const [
      SelectOption('a', 'Alpha'),
      SelectOption('b', 'Beta'),
    ]);
    tester.pumpComponent(
      SdkSelect(
        id: 'letter',
        label: 'Letter',
        placeholder: 'Pick',
        controller: c,
      ),
    );
    final result = c.open();
    await _settle();
    expect(c.isOpen, isTrue);
    await _back();
    expect(c.isOpen, isFalse);
    expect((await result).reason, PopupReason.back);
  });

  testClient('Back over a dialog closes only the popover open in it', (
    tester,
  ) async {
    _fakeAndroid();
    final dialog = DialogController<void, void>();
    final popover = PopoverController<void, void>();
    tester.pumpComponent(
      SdkDialog<void, void>(
        id: 'd',
        title: 'Settings',
        controller: dialog,
        content: (_) => SdkPopover<void, void>(
          id: 'inner',
          label: 'Details',
          trigger: 'Details',
          controller: popover,
          content: (_) => span([.text('Body')]),
        ),
      ),
    );
    dialog.open();
    await _settle();
    popover.open();
    await _settle();
    // One gesture asks both watchers, newest first.
    final [older, newer] = watchers.toList();
    final cancel = web.Event('cancel', web.EventInit(cancelable: true));
    newer.dispatchEvent(cancel);
    older.dispatchEvent(web.Event('cancel', web.EventInit(cancelable: true)));
    older.dispatchEvent(web.Event('close'));
    await _settle();
    expect(popover.isOpen, isFalse);
    expect(dialog.isOpen, isTrue);
    dialog.close();
    await _settle();
  });
}
