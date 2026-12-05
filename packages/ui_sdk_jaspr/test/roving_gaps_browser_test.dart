@TestOn('browser')
library;

import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'focus_fixture.dart';

// roving-rebind.test.ts: an item element reused under a new key keeps focus
// where it belongs.
void main() {
  tearDown(() => web.document.body!.innerHTML = ''.toJS);

  Future<void> tick() => Future<void>.delayed(Duration.zero);

  ({
    RovingFocus<void, web.HTMLElement> roving,
    ({web.HTMLElement el, void Function() leave}) Function(
      String key, [
      web.HTMLElement? el,
    ])
    add,
  })
  group() {
    final roving = RovingFocus<void, web.HTMLElement>(
      reportsBlur: true,
      focusElement: (el) {
        el.focus();
        return web.document.activeElement == el;
      },
      activeElement: () {
        final active = web.document.activeElement;
        return active == null || active == web.document.body
            ? null
            : active as web.HTMLElement;
      },
    );
    ({web.HTMLElement el, void Function() leave}) add(
      String key, [
      web.HTMLElement? el,
    ]) {
      final element =
          el ??
          web.document.body!.appendChild(web.document.createElement('button'))
              as web.HTMLElement;
      final onFocus = ((web.Event _) => roving.focused(key)).toJS;
      // Chrome blurs an element as it leaves the page: report the blur a
      // microtask later, after the item has left.
      final onBlur = ((web.Event _) {
        scheduleMicrotask(() => roving.blurred(key));
      }).toJS;
      element.addEventListener('focus', onFocus);
      element.addEventListener('blur', onBlur);
      final leave = roving.bind(element, key, null);
      return (
        el: element,
        leave: () {
          element.removeEventListener('focus', onFocus);
          element.removeEventListener('blur', onBlur);
          leave();
        },
      );
    }

    return (roving: roving, add: add);
  }

  test('a move waiting for its item ignores the element it left rebinding under another key', () async {
    final (:roving, :add) = group();
    final source = add('1');
    focusOn(source.el);
    roving.focus('next');
    source.leave();
    add('2', source.el);
    final next = add('next');
    await tick();
    expect(roving.stop, 'next');
    expect(web.document.activeElement, next.el);
  });

  test('a focused item removed and rebound under a new key in the same task takes focus back', () async {
    final (:roving, :add) = group();
    final item = add('a');
    focusOn(item.el);
    item.el.remove();
    item.leave();
    web.document.body!.append(item.el);
    add('b', item.el);
    await tick();
    expect(roving.stop, 'b');
    expect(web.document.activeElement, item.el);
  });
}
