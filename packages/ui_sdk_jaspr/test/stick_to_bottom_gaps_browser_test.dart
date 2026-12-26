@TestOn('browser')
library;

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

/// Ports of the pinned upstream rebuilt-blocks.test.ts `createStickToBottom`
/// cases that need a scrolling element: connectStickToBottom finds the rows
/// inside a wrapper of their own.

void main() {
  test('rows in a wrapper, like Scroll Area\'s content, stay still when rows above them go', () async {
    final el = web.HTMLDivElement()
      ..style.cssText = 'height:100px;width:300px;overflow:auto';
    final content = web.HTMLDivElement();
    el.append(content);
    web.document.body!.append(el);
    addTearDown(() => el.remove());
    web.HTMLElement row() => web.HTMLParagraphElement()
      ..style.cssText = 'height:50px;margin:0'
      ..textContent = 'Message';
    for (var i = 0; i < 10; i++) {
      content.append(row());
    }
    final log = StickToBottom<web.Element>();
    final disconnect = connectStickToBottom(log, el);
    addTearDown(disconnect);
    expect(el.scrollTop, 400);
    el.dispatchEvent(web.WheelEvent('wheel', web.WheelEventInit(deltaY: -50)));
    el.scrollTop = 220;
    el.dispatchEvent(web.Event('scroll'));
    final first = content.children.item(4)!;
    content.children.item(0)!.remove();
    content.children.item(0)!.remove();
    content.append(row());
    await Future<void>.delayed(Duration.zero);
    expect(el.scrollTop, 120);
    expect(
      first.getBoundingClientRect().top - el.getBoundingClientRect().top,
      -20,
    );
    expect(log.state.following, isFalse);
    expect(log.state.unseen, isTrue);
  });

  ({web.HTMLElement root, web.HTMLElement el, StickToBottom<web.Element> log})
  follow() {
    final root = web.HTMLDivElement();
    final el = web.HTMLDivElement()
      ..style.cssText = 'height:100px;width:300px;overflow:auto';
    el.append(web.HTMLDivElement()..style.height = '500px');
    root.append(el);
    web.document.body!.append(root);
    addTearDown(() => root.remove());
    final log = StickToBottom<web.Element>();
    addTearDown(connectStickToBottom(log, el));
    expect(el.scrollTop, 400);
    return (root: root, el: el, log: log);
  }

  web.Event press(String type) =>
      web.PointerEvent(type, web.PointerEventInit(bubbles: true, pointerId: 1));

  test('a scroll up nobody made keeps following, and a press lets go', () {
    final (root: _, :el, :log) = follow();
    el.scrollTop = 300;
    el.dispatchEvent(web.Event('scroll'));
    expect(log.state.following, isTrue);
    expect(el.scrollTop, 400);
    el.dispatchEvent(press('pointerdown'));
    el.scrollTop = 300;
    el.dispatchEvent(web.Event('scroll'));
    expect(log.state.following, isFalse);
  });

  test('a drag on a custom scrollbar beside the scroller lets go', () {
    final (:root, :el, :log) = follow();
    final thumb = web.HTMLDivElement();
    root.append(
      web.HTMLDivElement()
        ..setAttribute('aria-hidden', 'true')
        ..append(thumb),
    );
    thumb.dispatchEvent(press('pointerdown'));
    el.scrollTop = 300;
    el.dispatchEvent(web.Event('scroll'));
    expect(log.state.following, isFalse);
  });
}
