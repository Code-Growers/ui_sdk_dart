@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'feed traversal from nested controls, reorder and live orientation',
    (tester) async {
      const a = TimelineItem('a', 'Build'),
          b = TimelineItem(
            'b',
            'Test',
            time: '12:45',
            status: TimelineStatus.current,
          );
      final c = TimelineController([a, b], feed: true, busy: true);
      tester.pumpComponent(
        SdkTimeline(
          id: 'history',
          label: 'Release',
          controller: c,
          descriptionBuilder: (e) =>
              button(id: 'act-${e.value}', [.text('Details')]),
        ),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('history')!,
          current = web.document.getElementById('history-item-b')!;
      expect(root.getAttribute('aria-busy'), 'true');
      expect(
        current.getAttribute('aria-describedby'),
        'history-time-b history-description-b',
      );
      expect(current.getAttribute('aria-current'), 'step');
      final nested = web.document.getElementById('act-b') as web.HTMLElement;
      nested.focus();
      void key(web.Element target, String name) => target.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: name, bubbles: true),
        ),
      );
      key(nested, 'ArrowUp');
      await pumpEventQueue();
      expect(web.document.activeElement, nested);
      key(nested, 'PageUp');
      await pumpEventQueue();
      expect(web.document.activeElement?.id, 'history-item-a');
      c.replaceItems([b, a]);
      await pumpEventQueue();
      expect(current.getAttribute('aria-posinset'), '1');
      c.configure(feed: false, horizontal: true, busy: false, loop: false);
      await pumpEventQueue();
      expect(root.getAttribute('role'), 'list');
      expect(current.hasAttribute('aria-posinset'), false);
      key(web.document.activeElement!, 'ArrowLeft');
      await pumpEventQueue();
      expect(web.document.activeElement, current);
    },
  );
}
