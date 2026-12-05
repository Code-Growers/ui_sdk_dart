@TestOn('browser')
library;

import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Ported from upstream packages/core/test/drag-helpers.test.ts "keepFocus".
Future<void> tick() => Future<void>.delayed(Duration.zero);

web.HTMLButtonElement button() =>
    web.document.createElement('button') as web.HTMLButtonElement;

void main() {
  tearDown(() => web.document.body!.textContent = '');

  test(
    'focuses the element again once a render moves it, or replaces it',
    () async {
      final list = web.document.createElement('div');
      final first = button(), second = button();
      list
        ..append(first)
        ..append(second);
      web.document.body!.append(list);
      first.focus();
      list.append(first);
      web.HTMLElement current = first;
      keepFocus(() => current);
      scheduleMicrotask(() {
        final next = button();
        first.replaceWith(next);
        current = next;
      });
      await tick();
      expect(web.document.activeElement, current);
    },
  );

  test('moves focus off a button disabled while it has focus', () async {
    final b = button(), next = button();
    web.document.body!
      ..append(b)
      ..append(next);
    b.focus();
    b.disabled = true;
    keepFocus(() => next);
    await tick();
    expect(web.document.activeElement, next);
  });

  test('moves focus off an element made inert while it has focus', () async {
    final panel = web.document.createElement('div') as web.HTMLElement;
    final b = button(), next = button();
    panel.append(b);
    web.document.body!
      ..append(panel)
      ..append(next);
    b.focus();
    panel.setAttribute('inert', '');
    keepFocus(() => next);
    await tick();
    expect(web.document.activeElement, next);
  });

  test('takes focus from an ancestor that a click focused instead', () async {
    final main = web.document.createElement('main') as web.HTMLElement;
    main.tabIndex = -1;
    final next = button();
    main.append(next);
    web.document.body!.append(main);
    main.focus();
    keepFocus(() => next);
    await tick();
    expect(web.document.activeElement, next);
  });

  test('leaves focus that went somewhere else', () async {
    final a = button(), b = button();
    web.document.body!
      ..append(a)
      ..append(b);
    keepFocus(() => a);
    b.focus();
    await tick();
    expect(web.document.activeElement, b);
  });
}
