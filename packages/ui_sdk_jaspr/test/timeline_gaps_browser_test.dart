@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream timeline.test.ts renderer cases.
void main() {
  const a = TimelineItem('a', 'Build', status: TimelineStatus.complete);

  testClient('a list ignores busy', (tester) async {
    tester.pumpComponent(
      SdkTimeline(
        id: 'c',
        label: 'History',
        controller: TimelineController([a], busy: true),
      ),
    );
    await pumpEventQueue();
    final root = web.document.getElementById('c')!;
    expect(root.getAttribute('role'), 'list');
    expect(root.hasAttribute('aria-busy'), false);
    expect(root.hasAttribute('data-busy'), false);
  });

  testClient('items are list items in a list and articles in a feed', (
    tester,
  ) async {
    final c = TimelineController([a]);
    tester.pumpComponent(SdkTimeline(id: 'c', label: 'History', controller: c));
    await pumpEventQueue();
    expect(
      web.document.getElementById('c-item-a')!.getAttribute('role'),
      'listitem',
    );
    c.configure(feed: true);
    await pumpEventQueue();
    expect(
      web.document.getElementById('c-item-a')!.getAttribute('role'),
      'article',
    );
  });

  testClient('markers and connectors are hidden from assistive technology', (
    tester,
  ) async {
    tester.pumpComponent(
      SdkTimeline(
        id: 'c',
        label: 'History',
        controller: TimelineController([a]),
      ),
    );
    await pumpEventQueue();
    final item = web.document.getElementById('c-item-a')!;
    for (final slot in ['marker', 'connector']) {
      final part = item.querySelector('[data-slot="timeline-$slot"]')!;
      expect(part.getAttribute('aria-hidden'), 'true', reason: slot);
      expect(part.hasAttribute('data-complete'), true, reason: slot);
    }
  });
}
