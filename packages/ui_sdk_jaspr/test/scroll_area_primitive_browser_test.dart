@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  testClient('an authored scroll area measures its viewport and scrolls it', (
    tester,
  ) async {
    tester.pumpComponent(
      SdkPrimitive(
        definition: scrollAreaPrimitive,
        options: const SdkScrollAreaOptions(type: ScrollAreaType.auto),
        builder: (instance) {
          final parts = instance.parts;
          final bar = parts.scrollbar.resolve('vertical');
          final thumb = parts.thumb.resolve('vertical').geometry(100);
          final toEnd = parts.scrollToEnd.resolve(null);
          return SdkDomPart(
            slot: 'root',
            tag: 'div',
            children: [
              SdkDomPart(
                slot: 'viewport',
                tag: 'div',
                id: 'viewport',
                attributes: const {'style': 'height:100px;overflow:auto'},
                children: [
                  div(
                    attributes: const {'style': 'height:400px'},
                    [Component.text('Rows')],
                  ),
                ],
              ),
              if (bar.visible)
                SdkDomPart(
                  slot: 'scrollbar',
                  tag: 'div',
                  id: 'bar',
                  attributes: {'data-thumb': '${thumb.size}'},
                ),
              if (toEnd.visible)
                SdkDomPart(
                  slot: 'scroll-to-end',
                  tag: 'button',
                  id: 'end',
                  attributes: const {'type': 'button'},
                  events: {'click': (_) => toEnd.press()},
                ),
            ],
          );
        },
      ),
    );
    await _until(() => web.document.getElementById('bar') != null);
    final viewport = web.document.getElementById('viewport') as web.HTMLElement;
    final bar = web.document.getElementById('bar') as web.HTMLElement;
    expect(bar.getAttribute('data-thumb'), '25');

    viewport.scrollTop = 150;
    await _until(() => viewport.scrollTop == 150);
    viewport.dispatchEvent(web.Event('scroll'));
    await pumpEventQueue();

    (web.document.getElementById('end') as web.HTMLElement).click();
    await _until(() => web.document.getElementById('end') == null);
    expect(viewport.scrollTop, closeTo(300, 1));
    expect(web.document.getElementById('end'), isNull);
  });
}
