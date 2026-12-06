@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'draw, resize and move follow the document pointer and commit once per drop',
    (tester) async {
      final changes = <SpanChange<String>>[];
      final c = SpansController<String>(
        step: 5,
        create: (s) =>
            TrackSpan(id: 'a', track: s.track, start: s.start, end: s.end),
        onChange: changes.add,
      );
      tester.pumpComponent(
        SdkSpanBoard(
          label: 'Week',
          controller: c,
          tracks: ['Mon', 'Tue'],
          trackStyle: (_) => 'width:100px;height:100px',
          autoScroll: false,
          spanBuilder: (s) => div([
            SdkSpanHandle(edge: SpanEdge.start, child: .text('Resize')),
            .text(s.id),
          ]),
        ),
      );
      await pumpEventQueue();
      web.HTMLElement get(String selector) =>
          web.document.querySelector(selector)! as web.HTMLElement;
      final mon = get('[data-span-track=Mon]'),
          tue = get('[data-span-track=Tue]');
      void send(
        String type,
        web.EventTarget target,
        web.HTMLElement track,
        double x,
        double y,
      ) {
        final b = track.getBoundingClientRect();
        target.dispatchEvent(
          web.PointerEvent(
            type,
            {
                  'bubbles': true,
                  'cancelable': true,
                  'isPrimary': true,
                  'pointerType': 'pen',
                  'pointerId': 1,
                  'buttons': type == 'pointerup' ? 0 : 1,
                  'clientX': b.left + x,
                  'clientY': b.top + y,
                }.jsify()
                as web.PointerEventInit,
          ),
        );
      }

      send('pointerdown', mon, mon, 2, 12.25);
      send('pointermove', web.document, mon, 3, 33);
      await pumpEventQueue();
      expect(get('[data-span-id=a]').hasAttribute('data-drawing'), true);
      expect(changes, isEmpty);
      send('pointerup', web.document, mon, 3, 33);
      await pumpEventQueue();
      expect((c.value.single.start, c.value.single.end), (10, 35));
      final a = get('[data-span-id=a]')..focus();
      send('pointerdown', a, mon, 10, 15);
      send('pointermove', web.document, tue, 30, 45);
      await pumpEventQueue();
      expect(tue.contains(get('[data-dragging]')), true);
      send('pointerup', web.document, tue, 30, 45);
      await pumpEventQueue();
      expect(c.value.single.track, 'Tue');
      expect(web.document.activeElement, get('[data-span-id=a]'));
      final handle = get('[data-span-edge=start]');
      send('pointerdown', handle, tue, 1, 40);
      send('pointermove', web.document, tue, 1, 20);
      await pumpEventQueue();
      expect(c.spans.single.start, 20);
      web.document.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
        ),
      );
      send('pointerup', web.document, tue, 1, 20);
      expect(c.value.single.start, 40);
      expect(changes.map((e) => e.action), [SpanAction.draw, SpanAction.move]);
    },
  );

  testClient(
    'horizontal RTL spans keep nested editor keys and move focus across tracks',
    (tester) async {
      final c = SpansController<String>(
        vertical: false,
        step: 5,
        initial: [const TrackSpan(id: 'a', track: 'one', start: 10, end: 30)],
      );
      tester.pumpComponent(
        div(
          attributes: {'dir': 'rtl'},
          [
            SdkSpanBoard(
              label: 'Layers',
              controller: c,
              tracks: ['one', 'two'],
              spanBuilder: (s) => input(id: 'title'),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String selector) =>
          web.document.querySelector(selector)! as web.HTMLElement;
      bool key(web.HTMLElement el, String name, {bool shift = false}) =>
          el.dispatchEvent(
            web.KeyboardEvent(
              'keydown',
              web.KeyboardEventInit(
                key: name,
                shiftKey: shift,
                bubbles: true,
                cancelable: true,
              ),
            ),
          );
      final item = el('[data-span-id=a]')..focus();
      expect(key(el('#title'), 'Backspace'), true);
      expect(key(item, 'ArrowLeft', shift: true), false);
      expect(c.value.single.end, 35);
      expect(key(item, 'ArrowDown'), false);
      await pumpEventQueue();
      expect(
        el('[data-span-track=two]').contains(web.document.activeElement),
        true,
      );
      expect(key(el('[data-span-id=a]'), 'Delete'), false);
      await pumpEventQueue();
      expect(c.value, isEmpty);
    },
  );
}
