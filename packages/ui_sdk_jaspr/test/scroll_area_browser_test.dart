@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('a scroller around a live region stays out of a modal tab order', (
    tester,
  ) async {
    final dialog = DialogController<void, void>();
    tester.pumpComponent(
      div([
        SdkScrollArea(
          id: 'updates',
          label: 'Updates',
          controller: ScrollAreaController(),
          height: 100,
          content: div(
            attributes: {'style': 'height:150px'},
            [
              button(id: 'behind', [.text('Read')]),
              div(attributes: {'role': 'status'}, [.text('Updated')]),
            ],
          ),
        ),
        SdkDialog<void, void>(
          id: 'review',
          title: 'Review',
          controller: dialog,
          content: (_) => div([]),
        ),
      ]),
    );
    await pumpEventQueue();
    final viewport = web.document.querySelector(
      '#updates [data-slot=scroll-area-viewport]',
    )!;
    final behind = web.document.getElementById('behind')!;
    expect(viewport.getAttribute('tabindex'), isNull);
    dialog.open();
    await pumpEventQueue();
    expect(behind.closest('[inert]'), isNotNull);
    expect(viewport.getAttribute('tabindex'), '-1');
    dialog.close();
    await pumpEventQueue();
    expect(viewport.getAttribute('tabindex'), isNull);
  });

  testClient(
    'a held track press stops paging once the thumb reaches the pointer',
    (tester) async {
      final c = ScrollAreaController(
        type: ScrollAreaType.always,
        stickToEnd: true,
      );
      tester.pumpComponent(
        SdkScrollArea(
          id: 'paging',
          label: 'Pages',
          controller: c,
          height: 100,
          content: div(attributes: {'style': 'height:1000px'}, []),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final track = web.document.querySelector(
        '[data-slot="scroll-area-scrollbar"][data-orientation="vertical"]',
      )!;
      final r = track.getBoundingClientRect();
      final offset = c.metrics(ScrollAreaAxis.y).before;
      final y = r.top.round() + 60;
      void pointer(String type) => track.dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            pointerType: 'mouse',
            isPrimary: true,
            pointerId: 23,
            clientX: r.left.round() + 1,
            clientY: y,
            buttons: type == 'pointerup' ? 0 : 1,
          ),
        ),
      );
      pointer('pointerdown');
      expect(c.sticking, false);
      await Future<void>.delayed(const Duration(milliseconds: 850));
      final stopped = c.metrics(ScrollAreaAxis.y);
      expect(stopped.before, lessThan(offset - stopped.page));
      expect(stopped.pageDirection(60, r.height), 0);
      // Scrolling elsewhere during the same press must not restart the repeat.
      c.scrollTo(ScrollAreaAxis.y, 0);
      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(c.metrics(ScrollAreaAxis.y).before, 0);
      pointer('pointerup');
      expect(c.dragging, isNull);
    },
  );

  testClient('viewport tab order follows overflow and live focusable content', (
    tester,
  ) async {
    tester.pumpComponent(
      div([
        SdkScrollArea(
          id: 'log',
          label: 'Log',
          controller: ScrollAreaController(),
          height: 100,
          content: div(id: 'entries', attributes: {'style': 'height:20px'}, []),
        ),
        SdkScrollArea(
          id: 'custom',
          label: 'Custom',
          controller: ScrollAreaController(),
          height: 100,
          viewportTabIndex: 2,
          content: div([]),
        ),
      ]),
    );
    await pumpEventQueue();
    final viewport = web.document.getElementById('log-viewport')!;
    final entries = web.document.getElementById('entries') as web.HTMLElement;
    expect(viewport.getAttribute('tabindex'), '-1');
    expect(
      web.document.getElementById('custom-viewport')!.getAttribute('tabindex'),
      '2',
    );
    entries.style.height = '300px';
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(viewport.getAttribute('tabindex'), '0');
    final control =
        web.document.createElement('button') as web.HTMLButtonElement;
    entries.appendChild(control);
    await pumpEventQueue();
    expect(viewport.hasAttribute('tabindex'), isFalse);
    control.disabled = true;
    await pumpEventQueue();
    expect(viewport.getAttribute('tabindex'), '0');
    control.disabled = false;
    entries.setAttribute('inert', '');
    await pumpEventQueue();
    expect(viewport.getAttribute('tabindex'), '0');
    entries.removeAttribute('inert');
    await pumpEventQueue();
    expect(viewport.hasAttribute('tabindex'), isFalse);
    control.remove();
    await pumpEventQueue();
    expect(viewport.getAttribute('tabindex'), '0');
    entries.style.height = '20px';
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(viewport.getAttribute('tabindex'), '-1');
  });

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
