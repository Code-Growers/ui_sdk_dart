@TestOn('vm')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

// Ports of upstream scroll-area.test.ts "scroll area parts" cases, on the
// server render before anything is measured.
void main() {
  SdkScrollArea area(String id, {ScrollAreaType? type}) => SdkScrollArea(
    id: id,
    label: 'Log',
    controller: type == null
        ? ScrollAreaController()
        : ScrollAreaController(type: type),
    horizontal: true,
    content: div([.text('Entries')]),
  );

  Future<String?> style(ServerTester tester, String selector) async {
    final document = (await tester.request('/')).document!;
    return document.querySelector(selector)?.attributes['style'];
  }

  testServer(
    'the server assumes custom scrollbars, so native ones never flash',
    (tester) async {
      tester.pumpComponent(area('a'));
      final viewport = await style(
        tester,
        '[data-slot="scroll-area-viewport"]',
      );
      expect(viewport, contains('scrollbar-width:none'));
      expect(viewport, contains('overflow:auto'));
    },
  );

  testServer(
    'scrollbars are hidden from assistive technology and hidden without overflow',
    (tester) async {
      tester.pumpComponent(area('a'));
      final document = (await tester.request('/')).document!;
      final bars = document.querySelectorAll(
        '[data-slot="scroll-area-scrollbar"]',
      );
      expect(bars, hasLength(2));
      for (final bar in bars) {
        expect(bar.attributes['aria-hidden'], 'true');
        expect(bar.attributes['style'], contains('display:none'));
      }
    },
  );

  testServer('type always shows the scrollbar even without overflow', (
    tester,
  ) async {
    tester.pumpComponent(area('a', type: ScrollAreaType.always));
    final bar = await style(
      tester,
      '[data-slot="scroll-area-scrollbar"][data-orientation="vertical"]',
    );
    expect(bar, isNot(contains('display:none')));
  });

  testServer(
    'a horizontal scrollbar runs along the bottom, short of the corner',
    (tester) async {
      tester.pumpComponent(area('a'));
      final bar = await style(
        tester,
        '[data-slot="scroll-area-scrollbar"][data-orientation="horizontal"]',
      );
      expect(bar, contains('bottom:0'));
      expect(
        bar,
        contains('inset-inline-end:var(--scroll-area-corner-width,0px)'),
      );
    },
  );
}
