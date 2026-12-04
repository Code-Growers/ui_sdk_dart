@TestOn('vm')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testServer('typed pagination renders its range and links', (tester) async {
    tester.pumpComponent(
      SdkPrimitive(
        definition: paginationPrimitive,
        options: SdkPaginationOptions.declarative(
          total: 95,
          pageSize: 10,
          defaultPage: 5,
          getHref: (page) => '/results?page=$page',
        ),
        builder: (instance) {
          final parts = instance.parts;
          PaginationLinkState previous = parts.previous.resolve(null);
          return ul([
            li([
              a(href: previous.href!, [.text(previous.label)]),
            ]),
            for (final page in parts.list.resolve(null).range)
              li([
                if (page == null)
                  span([.text(parts.ellipsis.resolve(null).text)])
                else
                  a(
                    href: parts.link.resolve(page).href!,
                    attributes: {
                      if (parts.link.resolve(page).current)
                        'aria-current': 'page',
                    },
                    [.text('$page')],
                  ),
              ]),
          ]);
        },
      ),
    );
    final document = (await tester.request('/')).document!;
    expect(document.querySelectorAll('li').map((e) => e.text), [
      'Previous page',
      '1',
      '…',
      '4',
      '5',
      '6',
      '…',
      '10',
    ]);
    expect(
      document.querySelector('[aria-current]')!.attributes['href'],
      '/results?page=5',
    );
    expect(document.querySelector('a')!.attributes['href'], '/results?page=4');
  });
}
