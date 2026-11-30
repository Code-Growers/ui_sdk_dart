@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'nested scrollers keep independent axis metrics and CSS variables',
    (tester) async {
      final outer = ScrollAreaController(type: ScrollAreaType.always),
          inner = ScrollAreaController(type: ScrollAreaType.auto);
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:200px'},
          [
            SdkScrollArea(
              id: 'outer',
              label: 'Grid',
              height: 100,
              horizontal: true,
              controller: outer,
              content: div(
                attributes: {'style': 'width:500px;height:400px'},
                [
                  SdkScrollArea(
                    id: 'inner',
                    label: 'Log',
                    height: 50,
                    controller: inner,
                    content: div(attributes: {'style': 'height:200px'}, []),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 80));
      outer.scrollTo(ScrollAreaAxis.x, 100);
      inner.scrollToEnd();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final el = web.document.getElementById('outer') as web.HTMLElement;
      expect(el.getAttribute('data-overflow-y'), '');
      expect(
        double.parse(
          el.style
              .getPropertyValue('--scroll-area-overflow-x-start')
              .replaceAll('px', ''),
        ),
        100,
      );
      expect(el.hasAttribute('data-at-x-start'), false);
      expect(outer.metrics(ScrollAreaAxis.y).before, 0);
      expect(inner.metrics(ScrollAreaAxis.y).before, 150);
      outer.configure(stickToEnd: true);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(outer.atEnd, true);
      expect(inner.atEnd, true);
    },
  );
}
