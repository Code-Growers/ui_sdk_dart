@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored carousel scrolls to pages and follows scrolling', (
    tester,
  ) async {
    tester.pumpComponent(
      SdkPrimitive(
        definition: carouselPrimitive,
        options: const SdkCarouselOptions.declarative(id: 'news'),
        builder: (instance) {
          final parts = instance.parts;
          final previous = parts.previous.resolve(null);
          final next = parts.next.resolve(null);
          return SdkDomPart(
            slot: 'root',
            tag: 'section',
            attributes: const {'aria-roledescription': 'carousel'},
            children: [
              SdkDomPart(
                slot: 'viewport',
                tag: 'div',
                id: 'viewport',
                attributes: const {
                  'style':
                      'width:200px;overflow:auto;scroll-snap-type:x mandatory',
                },
                events: {
                  'keydown': (e) {
                    if (parts.viewport
                        .resolve(null)
                        .key((e as web.KeyboardEvent).key)) {
                      e.preventDefault();
                    }
                  },
                },
                children: [
                  div(
                    id: parts.content.resolve(null).id,
                    styles: Styles(raw: {'display': 'flex'}),
                    [
                      for (var i = 0; i < 3; i++)
                        SdkPrimitivePart(
                          slot: 'item',
                          builder: (_) {
                            final item = parts.item.resolve(i);
                            return div(
                              id: 'slide-$i',
                              attributes: {
                                'aria-label': item.label,
                                if (item.active) 'data-active': '',
                                'style': 'flex:0 0 200px;height:50px;scroll-snap-align:start',
                              },
                              [Component.text('Slide $i')],
                            );
                          },
                        ),
                    ],
                  ),
                ],
              ),
              button(
                id: 'prev',
                attributes: {
                  'type': 'button',
                  'aria-controls': previous.controls,
                  if (previous.disabled) 'aria-disabled': 'true',
                },
                onClick: () => parts.previous.resolve(null).press(),
                [Component.text('Previous')],
              ),
              button(
                id: 'next',
                attributes: {
                  'type': 'button',
                  if (next.disabled) 'aria-disabled': 'true',
                },
                onClick: () => parts.next.resolve(null).press(),
                [Component.text('Next')],
              ),
            ],
          );
        },
      ),
    );
    await pumpEventQueue();
    await pumpEventQueue();
    web.HTMLElement el(String id) =>
        web.document.getElementById(id) as web.HTMLElement;
    Future<void> settle() async {
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }

    expect(el('slide-0').hasAttribute('data-active'), isTrue);
    expect(el('slide-1').getAttribute('aria-label'), '2 of 3');
    expect(el('prev').getAttribute('aria-disabled'), 'true');
    expect(el('prev').getAttribute('aria-controls'), 'news-content');

    el('next').click();
    await settle();
    expect(el('slide-1').hasAttribute('data-active'), isTrue);
    expect(el('viewport').scrollLeft, closeTo(200, 1));

    el('viewport')
        .scrollTo(web.ScrollToOptions(left: 400, behavior: 'instant'));
    await settle();
    expect(el('slide-2').hasAttribute('data-active'), isTrue);
    expect(el('next').getAttribute('aria-disabled'), 'true');
  });
}
