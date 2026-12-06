@TestOn('vm')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

// Ports of upstream carousel.test.ts cases about the server render, before
// anything is measured or hydrated.
void main() {
  SdkCarousel carousel(String id, CarouselController c) => SdkCarousel(
    id: id,
    label: 'Photos',
    controller: c,
    slideBuilder: (i) => div([.text('Photo $i')]),
  );

  testServer(
    "renders the carousel pattern's roles before anything is measured",
    (tester) async {
      tester.pumpComponent(carousel('c', CarouselController(slideCount: 3)));
      final document = (await tester.request('/')).document!;
      final root = document.getElementById('c')!;
      expect(root.attributes['role'], 'region');
      expect(root.attributes['aria-roledescription'], 'carousel');
      final item = document.getElementById('c-slide-0')!;
      expect(item.attributes['role'], 'group');
      expect(item.attributes['aria-roledescription'], 'slide');
      final content = document.querySelector('[data-slot="carousel-content"]')!;
      expect(content.attributes['id'], 'c-content');
      expect(content.attributes['aria-live'], 'polite');
    },
  );

  testServer(
    'the viewport and slides snap natively, so they page before hydration',
    (tester) async {
      tester.pumpComponent(
        div([
          carousel(
            'c',
            CarouselController(
              slideCount: 3,
              variableSize: true,
              align: CarouselAlign.center,
            ),
          ),
          carousel(
            'd',
            CarouselController(slideCount: 4, perPage: 2, skipSnaps: true),
          ),
        ]),
      );
      final document = (await tester.request('/')).document!;
      expect(
        document.getElementById('c-viewport')!.attributes['style'],
        contains('scroll-snap-type:x mandatory'),
      );
      // Jaspr writes `Styles` with spaces after colons.
      final item = document
          .getElementById('c-slide-0')!
          .attributes['style']!
          .replaceAll(' ', '');
      expect(item, contains('scroll-snap-align:center'));
      expect(item, contains('scroll-snap-stop:always'));
      // Slides grouped two to a page snap through their page, and skipSnaps
      // lets a fling pass pages.
      expect(
        document.getElementById('d-slide-0')!.attributes['style'],
        isNot(contains('scroll-snap')),
      );
      final page = document
          .querySelectorAll('[data-slot="carousel-page"]')
          .firstWhere((p) => p.querySelector('#d-slide-0') != null)
          .attributes['style']!
          .replaceAll(' ', '');
      expect(page, contains('scroll-snap-align:start'));
      expect(page, isNot(contains('scroll-snap-stop')));
    },
  );

  testServer(
    'indicators with a page select it, and the selected one holds the tab stop',
    (tester) async {
      tester.pumpComponent(
        carousel('c', CarouselController(slideCount: 3, initial: 1)),
      );
      final document = (await tester.request('/')).document!;
      final first = document.getElementById('c-indicator-0')!.attributes;
      expect(first['role'], 'tab');
      expect(first['aria-selected'], 'false');
      expect(first['tabindex'], '-1');
      final second = document.getElementById('c-indicator-1')!.attributes;
      expect(second['aria-selected'], 'true');
      expect(second['tabindex'], '0');
    },
  );
}
