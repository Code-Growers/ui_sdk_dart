@TestOn('browser')
library;

import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

Component _pagination(PaginationParts parts, List<bool> followed) {
  Component control(String slot, PaginationLinkState view, String text) =>
      SdkDomPart(
        slot: slot,
        tag: 'a',
        id: slot == 'link' ? 'page-${view.page}' : slot,
        attributes: {
          'aria-label': view.label,
          if (view.href case final href? when !view.disabled) 'href': href,
          if (view.current) 'aria-current': 'page',
          if (view.disabled) 'aria-disabled': 'true',
        },
        events: {
          'click': (event) {
            followed.add(view.press());
            // The test stays on its page.
            event.preventDefault();
          },
        },
        children: [Component.text(text)],
      );
  final range = parts.list.resolve(null).range;
  return SdkDomPart(
    slot: 'root',
    tag: 'nav',
    children: [
      SdkDomPart(
        slot: 'list',
        tag: 'ul',
        children: [
          for (final (index, page) in range.indexed)
            SdkDomPart(
              key: ValueKey(page ?? 'gap-$index'),
              slot: 'item',
              tag: 'li',
              children: [
                if (page == null)
                  SdkDomPart(
                    slot: 'ellipsis',
                    tag: 'span',
                    attributes: const {'aria-hidden': 'true'},
                    children: [
                      Component.text(parts.ellipsis.resolve(null).text),
                    ],
                  )
                else
                  control('link', parts.link.resolve(page), '$page'),
              ],
            ),
          SdkDomPart(
            slot: 'item',
            tag: 'li',
            children: [control('next', parts.next.resolve(null), 'Next')],
          ),
        ],
      ),
    ],
  );
}

void main() {
  testClient('authored pagination links page, keep their address and refuse', (
    tester,
  ) async {
    final followed = <bool>[];
    var accept = true;
    tester.pumpComponent(
      SdkPrimitive(
        definition: paginationPrimitive,
        options: SdkPaginationOptions.declarative(
          pageCount: 12,
          getHref: (page) => '#page-$page',
          onPageChange: (change) {
            if (!accept) change.cancel();
          },
        ),
        builder: (instance) => _pagination(instance.parts, followed),
      ),
    );
    await pumpEventQueue();
    web.HTMLElement el(String id) =>
        web.document.getElementById(id) as web.HTMLElement;
    String texts() {
      final items = web.document.querySelectorAll('li');
      return [for (var i = 0; i < items.length; i++) items.item(i)!.textContent]
          .join(' ');
    }

    expect(texts(), '1 2 3 4 5 … 12 Next');
    expect(el('page-1').getAttribute('aria-current'), 'page');
    expect(el('next').getAttribute('href'), '#page-2');

    el('page-5').click();
    await pumpEventQueue();
    expect(texts(), '1 … 4 5 6 … 12 Next');
    expect(el('page-5').getAttribute('aria-current'), 'page');
    expect(el('next').getAttribute('href'), '#page-6');

    el('next').click();
    await pumpEventQueue();
    expect(el('page-6').getAttribute('aria-current'), 'page');
    expect(el('next').getAttribute('href'), '#page-7');

    accept = false;
    el('page-12').click();
    await pumpEventQueue();
    expect(el('page-6').getAttribute('aria-current'), 'page');
    expect(followed, [true, true, false], reason: 'A refusal blocks the link.');
  });
}
