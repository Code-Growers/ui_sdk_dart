@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/controller_view.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Port of upstream carousel-snap.test.ts.
void main() {
  testClient(
    'slides grouped into pages snap one by one again once a page holds one slide',
    (tester) async {
      final grouped = CarouselController(
        slideCount: 4,
        perPage: 2,
        variableSize: true,
      );
      final single = CarouselController(slideCount: 4, variableSize: true);
      final source = InputController();
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:200px'},
          [
            ControllerView(
              controller: source,
              builder: () => SdkCarousel(
                id: 'photos',
                label: 'Photos',
                controller: source.value == 'one' ? single : grouped,
                slideExtent: (_) => 200,
                slideBuilder: (i) => div([.text('Photo $i')]),
              ),
            ),
          ],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      List<String> aligns() => [
        for (var i = 0; i < 4; i++)
          (web.document.getElementById('photos-slide-$i') as web.HTMLElement)
              .style
              .getPropertyValue('scroll-snap-align'),
      ];
      expect(aligns(), contains('none'));
      source.setValue('one');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(aligns(), ['start', 'start', 'start', 'start']);
    },
  );
}
