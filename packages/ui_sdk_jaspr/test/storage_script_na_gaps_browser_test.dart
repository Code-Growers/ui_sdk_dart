@TestOn('browser')
library;

// Ports of upstream storage-script.test.ts cases that run the inline script
// a root renders after it, once marked N/A: here a real browser runs it as
// its parser would, with each script element as currentScript.
import 'dart:js_interop';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

const values = ['system', 'light', 'dark'];
const options = StorageScriptOptions(
  attribute: 'data-color-scheme',
  values: values,
);

@JS('eval')
external JSAny? _eval(String code);

// Server HTML: each root, followed by its script, inserted in order.
List<web.HTMLElement> load(List<String?> scripts) {
  for (final script in scripts) {
    if (script == null) {
      web.document.body!.append(
        web.document.createElement('p')..textContent = 'Between',
      );
      continue;
    }
    final root = web.document.createElement('div')
      ..setAttribute('data-color-scheme', 'system');
    web.document.body!.append(root);
    web.document.body!.append(
      web.document.createElement('script')..textContent = script,
    );
  }
  final found = web.document.body!.querySelectorAll('[data-color-scheme]');
  return [
    for (var i = 0; i < found.length; i++) found.item(i)! as web.HTMLElement,
  ];
}

String? scheme(web.HTMLElement root) => root.getAttribute('data-color-scheme');

void main() {
  tearDown(() {
    web.window.localStorage.clear();
    web.window.sessionStorage.clear();
    _eval('delete window.__uiSdkStorage');
    web.document.body!.innerHTML = ''.toJS;
  });

  test('puts the saved value on the root right before it', () {
    web.window.localStorage.setItem('color-scheme', 'dark');
    final script = ValueStorage.local('color-scheme').script(options)!;
    expect(scheme(load([script]).single), 'dark');
  });

  test(
    'scripts with the same ID read the storage once and patch their own roots',
    () {
      web.window.localStorage.setItem('color-scheme', 'light');
      final script = ValueStorage.local('color-scheme').script(options)!;
      expect(ValueStorage.local('color-scheme').script(options), script);
      _eval(
        'window.__reads = 0; window.__getItem = Storage.prototype.getItem;'
        'Storage.prototype.getItem = function (key) { window.__reads++;'
        ' return window.__getItem.call(this, key) }',
      );
      try {
        final roots = load([script, null, script]);
        expect(roots.map(scheme), ['light', 'light']);
        expect((_eval('window.__reads') as JSNumber).toDartInt, 1);
      } finally {
        _eval('Storage.prototype.getItem = window.__getItem');
      }
    },
  );

  test(
    "leaves the root alone for a value it doesn't allow, or nothing saved",
    () {
      final script = ValueStorage.local('color-scheme').script(options)!;
      expect(scheme(load([script]).single), 'system');
      _eval('delete window.__uiSdkStorage');
      web.document.body!.innerHTML = ''.toJS;
      web.window.localStorage.setItem(
        'color-scheme',
        '"><img src=x onerror=alert(1)>',
      );
      expect(scheme(load([script]).single), 'system');
    },
  );

  test('reads sessionStorage for a session storage', () {
    web.window.localStorage.setItem('color-scheme', 'light');
    web.window.sessionStorage.setItem('color-scheme', 'dark');
    final script = ValueStorage.session('color-scheme').script(options)!;
    expect(scheme(load([script]).single), 'dark');
  });

  test('keeps going when storage is blocked', () {
    _eval(
      'window.__real = Object.getOwnPropertyDescriptor(window, "localStorage");'
      'Object.defineProperty(window, "localStorage", { configurable: true,'
      ' get: () => { throw new DOMException("Blocked", "SecurityError") } })',
    );
    try {
      final script = ValueStorage.local('color-scheme').script(options)!;
      expect(scheme(load([script]).single), 'system');
    } finally {
      _eval('Object.defineProperty(window, "localStorage", window.__real)');
    }
  });
}
