@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('authored timeline items rove focus in document order', (
    tester,
  ) async {
    tester.pumpComponent(
      SdkPrimitive(
        definition: timelinePrimitive,
        options: const SdkTimelineOptions(loop: false),
        builder: (instance) {
          final parts = instance.parts;
          Component item(String value, String status) {
            final props = TimelineItemProps(value);
            final view = parts.item.resolve(props);
            return SdkPrimitivePart(
              slot: 'item',
              properties: {'value': value, 'status': status},
              builder: (_) => li(
                id: value,
                attributes: {
                  'tabindex': view.active ? '0' : '-1',
                  'aria-posinset': '${view.position}',
                  'aria-setsize': '${view.count}',
                },
                events: {
                  'focus': (_) => parts.item.resolve(props).focused(),
                  'keydown': (event) {
                    final e = event as web.KeyboardEvent;
                    if (parts.item.resolve(props).key(e.key)) {
                      e.preventDefault();
                    }
                  },
                },
                [Component.text(value)],
              ),
            );
          }

          return SdkDomPart(
            slot: 'root',
            tag: 'ol',
            children: [
              item('first', 'complete'),
              item('second', 'current'),
              item('third', 'upcoming'),
            ],
          );
        },
      ),
    );
    await pumpEventQueue();
    web.HTMLElement el(String id) =>
        web.document.getElementById(id) as web.HTMLElement;
    expect(el('second').getAttribute('tabindex'), '0');
    expect(el('first').getAttribute('tabindex'), '-1');
    expect(el('third').getAttribute('aria-posinset'), '3');

    el('second').focus();
    final down = web.KeyboardEvent(
      'keydown',
      web.KeyboardEventInit(key: 'ArrowDown', cancelable: true),
    );
    el('second').dispatchEvent(down);
    await pumpEventQueue();
    expect(down.defaultPrevented, isTrue);
    expect(web.document.activeElement, el('third'));
    expect(el('third').getAttribute('tabindex'), '0');
    el('third').dispatchEvent(
      web.KeyboardEvent('keydown', web.KeyboardEventInit(key: 'Home')),
    );
    await pumpEventQueue();
    expect(web.document.activeElement, el('first'));
  });
}
