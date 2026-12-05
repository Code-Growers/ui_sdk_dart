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
}
