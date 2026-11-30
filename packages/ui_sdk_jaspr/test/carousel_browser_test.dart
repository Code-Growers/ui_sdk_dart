@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  for (final free in [false, true])
    testClient(
      'variable slide widths can wrap without duplicating any slide (free drag $free)',
      (tester) async {
        final c = CarouselController(
          slideCount: 5,
          dragFree: free,
          variableSize: true,
          loop: true,
        );
        tester.pumpComponent(
          div(
            attributes: {'style': 'width:120px'},
            [
              SdkCarousel(
                id: 'variable-loop',
                label: 'Slides',
                controller: c,
                slideExtent: (i) => [100.0, 110, 120, 90, 110][i].toDouble(),
                slideBuilder: (i) => span([.text('$i')]),
              ),
            ],
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 180));
        final v =
            web.document.getElementById('variable-loop-viewport')
                as web.HTMLElement;
        expect(c.rotatesMeasuredTrack, true);
        expect(v.scrollLeft, closeTo(c.offsetFor(120), 1));
        v.scrollLeft -= free ? 90 : 110;
        await Future<void>.delayed(const Duration(milliseconds: 240));
        expect(c.page, 4);
        expect(v.querySelectorAll('[data-slot=carousel-item]').length, 5);
        final last = web.document.getElementById('variable-loop-slide-4')!;
        expect(
          last.getBoundingClientRect().left,
          closeTo(v.getBoundingClientRect().left - (free ? 20 : 0), 1),
        );
      },
    );
  testClient(
    'looping a native track keeps the original slide nodes during a backwards swipe from the beginning',
    (tester) async {
      final c = CarouselController(slideCount: 4, loop: true);
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:240px'},
          [
            SdkCarousel(
              id: 'loop',
              label: 'Slides',
              controller: c,
              slideBuilder: (i) => span([.text('$i')]),
            ),
          ],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));
      final v = web.document.getElementById('loop-viewport') as web.HTMLElement;
      final last = web.document.getElementById('loop-slide-3')!;
      expect(v.scrollLeft, closeTo(240, 1));
      v.scrollLeft = 0;
      await Future<void>.delayed(const Duration(milliseconds: 220));
      expect(c.page, 3);
      expect(v.scrollLeft, closeTo(240, 1));
      expect(web.document.getElementById('loop-slide-3'), last);
      expect(
        last.getBoundingClientRect().left,
        closeTo(v.getBoundingClientRect().left, 1),
      );
      v.scrollLeft = 480;
      await Future<void>.delayed(const Duration(milliseconds: 220));
      expect(c.page, 0);
    },
  );
  testClient(
    'unequal slides regroup on resize and indicators focus the measured page',
    (tester) async {
      final c = CarouselController(slideCount: 4, perPage: null);
      tester.pumpComponent(
        div(
          id: 'wrap',
          attributes: {'style': 'width:250px'},
          [
            SdkCarousel(
              id: 'art',
              controller: c,
              label: 'Slides',
              slideExtent: (i) => [80.0, 130, 140, 110][i].toDouble(),
              slideBuilder: (i) => span([.text('$i')]),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(c.pageCount, 2);
      final button =
          web.document.getElementById('art-indicator-0') as web.HTMLElement;
      button.focus();
      button.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'End', bubbles: true),
        ),
      );
      await pumpEventQueue();
      expect(c.page, 1);
      expect(web.document.activeElement?.id, 'art-indicator-1');
      expect(
        (web.document.getElementById('art-viewport') as web.HTMLElement)
            .scrollLeft,
        closeTo(210, 1),
      );
      (web.document.getElementById('wrap') as web.HTMLElement).style.width =
          '150px';
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(c.pageCount, 4);
    },
  );
}
