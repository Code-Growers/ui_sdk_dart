@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'step link navigates to its pressed page and a veto cancels navigation',
    (tester) async {
      final c = PaginationController(
        pageCount: 8,
        onPageChange: (e) {
          if (e.value == 3) e.cancel();
        },
      );
      tester.pumpComponent(
        SdkPagination(controller: c, getHref: (page) => '#page-$page'),
      );
      await pumpEventQueue();
      final next =
          web.document.querySelector('[data-slot=pagination-next]')
              as web.HTMLAnchorElement;
      next.focus();
      next.click();
      await pumpEventQueue();
      expect(c.page, 2);
      expect(web.window.location.hash, '#page-2');
      expect(next.getAttribute('href'), '#page-3');
      expect(web.document.activeElement, next);
      next.click();
      await pumpEventQueue();
      expect(web.window.location.hash, '#page-2');
      expect(c.page, 2);
      c.last();
      await pumpEventQueue();
      final end = web.document.querySelector('[data-slot=pagination-next]')!;
      expect(end.getAttribute('aria-disabled'), 'true');
      expect(end.hasAttribute('href'), false);
      expect(web.document.activeElement, end);
    },
  );
}
