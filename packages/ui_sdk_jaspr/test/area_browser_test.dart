@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('pointer and logical keys move the same accessible thumb', (
    tester,
  ) async {
    final commits = <AreaChange>[];
    final c = AreaController(onCommit: commits.add);
    tester.pumpComponent(
      div(
        attributes: {'dir': 'rtl', 'style': 'width:200px'},
        [
          SdkArea(
            id: 'pad',
            label: 'Pan and level',
            controller: c,
            child: div(attributes: {'style': 'height:100px'}, []),
            thumb: .text('•'),
          ),
        ],
      ),
    );
    await pumpEventQueue();
    final surface = web.document.getElementById('pad')!;
    final thumb =
        surface.querySelector('[data-area-thumb]')! as web.HTMLElement;
    final rect = surface.getBoundingClientRect();
    void send(String type, double x, double y) =>
        (type == 'pointerdown' ? surface : web.document).dispatchEvent(
          web.PointerEvent(
            type,
            {
                  'pointerId': 4,
                  'pointerType': 'pen',
                  'isPrimary': true,
                  'buttons': type == 'pointerup' ? 0 : 1,
                  'clientX': rect.left + x,
                  'clientY': rect.top + y,
                  'bubbles': true,
                  'cancelable': true,
                }.jsify()
                as web.PointerEventInit,
          ),
        );
    send('pointerdown', 50.25, 25.25);
    expect(web.document.activeElement, thumb);
    expect(c.value, (x: .75, y: .75));
    send('pointermove', 150, 80);
    send('pointerup', 150, 80);
    await pumpEventQueue();
    expect(c.value, (x: .25, y: .2));
    expect(commits.single.reason, AreaReason.drag);
    expect((commits.single.event as web.Event).type, 'pointerup');
    expect(thumb.style.getPropertyValue('--area-x'), '0.25');
    expect(thumb.getAttribute('aria-valuetext'), 'X 25%, Y 20%');
    bool key(String name, {bool alt = false}) => thumb.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(
          key: name,
          altKey: alt,
          bubbles: true,
          cancelable: true,
        ),
      ),
    );
    expect(key('ArrowLeft'), false);
    expect(c.value.x, .26);
    expect(key('ArrowUp', alt: true), true);
    send('pointerdown', 0, 0);
    c.disabled = true;
    send('pointerup', 0, 0);
    await pumpEventQueue();
    expect(commits.length, 3);
    expect(thumb.tabIndex, -1);
    expect(key('End'), true);
  });
}
