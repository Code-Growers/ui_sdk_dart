@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show Component;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/controller_view.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream scroll-area.test.ts and drag-session.test.ts scrollbar
// cases on SdkScrollArea.
const settle = Duration(milliseconds: 100);

web.HTMLElement viewport() =>
    web.document.querySelector('[data-slot="scroll-area-viewport"]')!
        as web.HTMLElement;

web.HTMLElement scrollbar([String orientation = 'vertical']) =>
    web.document.querySelector(
          '[data-slot="scroll-area-scrollbar"][data-orientation="$orientation"]',
        )!
        as web.HTMLElement;

web.HTMLElement thumb() =>
    scrollbar().querySelector('[data-slot="scroll-area-thumb"]')!
        as web.HTMLElement;

bool escape() => web.document.dispatchEvent(
  web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
  ),
);

void main() {
  late ScrollAreaController c;

  SdkScrollArea area({bool horizontal = false, Component? content}) =>
      SdkScrollArea(
        id: 'log',
        label: 'Log',
        controller: c,
        height: 100,
        horizontal: horizontal,
        content:
            content ??
            div(
              attributes: {
                'style': horizontal
                    ? 'height:1000px;width:3000px'
                    : 'height:1000px',
              },
              [],
            ),
      );

  // Presses the thumb and drags it 40px down. Moves go to the scrollbar,
  // where pointer capture sends them in a real browser.
  ({int x, int y}) dragThumb({int id = 1}) {
    final r = thumb().getBoundingClientRect();
    final x = r.left.round() + 2, y = r.top.round() + 2;
    void send(web.Element target, String type, int to) => target.dispatchEvent(
      web.PointerEvent(
        type,
        web.PointerEventInit(
          bubbles: true,
          cancelable: true,
          pointerType: 'mouse',
          isPrimary: true,
          pointerId: id,
          clientX: x,
          clientY: to,
          buttons: 1,
        ),
      ),
    );
    send(thumb(), 'pointerdown', y);
    send(scrollbar(), 'pointermove', y + 40);
    return (x: x, y: y + 40);
  }

  bool pointer(String type, {int id = 1, int x = 0, int y = 0}) =>
      scrollbar().dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            pointerType: 'mouse',
            isPrimary: true,
            pointerId: id,
            clientX: x,
            clientY: y,
            buttons: type == 'pointerdown' || type == 'pointermove' ? 1 : 0,
          ),
        ),
      );

  setUp(() => c = ScrollAreaController(type: ScrollAreaType.always));

  testClient(
    'a Firefox wheel in lines or pages scrolls as far as one in pixels',
    (tester) async {
      tester.pumpComponent(area());
      await Future<void>.delayed(settle);
      void wheel(double delta, int mode) => scrollbar().dispatchEvent(
        web.WheelEvent(
          'wheel',
          web.WheelEventInit(
            deltaY: delta,
            deltaMode: mode,
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      wheel(3, 1);
      await Future<void>.delayed(settle);
      expect(viewport().scrollTop, 48);
      wheel(1, 2);
      await Future<void>.delayed(settle);
      expect(viewport().scrollTop, 148);
      wheel(53, 0);
      await Future<void>.delayed(settle);
      expect(viewport().scrollTop, 201);
    },
  );

  testClient('keys that scroll toward the start let go, but not while typing', (
    tester,
  ) async {
    c = ScrollAreaController(stickToEnd: true);
    tester.pumpComponent(
      area(
        content: div(
          attributes: {'style': 'height:1000px'},
          [input(id: 'note', type: InputType.text)],
        ),
      ),
    );
    await Future<void>.delayed(settle);
    bool key(web.Element target, String name, {bool shift = false}) =>
        target.dispatchEvent(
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
    final field = web.document.getElementById('note')!;
    for (final (name, shift) in [
      ('ArrowUp', false),
      ('PageUp', false),
      ('Home', false),
      (' ', true),
    ]) {
      c.scrollToEnd();
      expect(c.sticking, true);
      key(field, name, shift: shift);
      expect(c.sticking, true, reason: 'typing $name');
      key(viewport(), ' ');
      expect(c.sticking, true, reason: 'Space without Shift');
      key(viewport(), name, shift: shift);
      expect(c.sticking, false, reason: name);
    }
  });

  testClient(
    'scrollbars are hidden from assistive technology and hidden without overflow',
    (tester) async {
      c = ScrollAreaController();
      tester.pumpComponent(
        div(attributes: {'style': 'width:200px'}, [area(horizontal: true)]),
      );
      await Future<void>.delayed(settle);
      final corner = web.document.querySelector(
        '[data-slot="scroll-area-corner"]',
      )!;
      expect(corner.getAttribute('aria-hidden'), 'true');
      for (final o in ['vertical', 'horizontal']) {
        expect(scrollbar(o).getAttribute('aria-hidden'), 'true');
        expect(
          web.window.getComputedStyle(scrollbar(o)).display,
          isNot('none'),
        );
      }
      // Both scrollbars stop short of the corner.
      final root = web.document.getElementById('log')! as web.HTMLElement;
      expect(root.style.getPropertyValue('--scroll-area-corner-width'), '10px');
      expect(
        scrollbar('horizontal').getBoundingClientRect().right,
        closeTo(corner.getBoundingClientRect().left, 0.5),
      );
    },
  );

  testClient(
    'a scrollbar thumb that leaves the page mid-drag leaves the content where the drag took it',
    (tester) async {
      final view = InputController();
      tester.pumpComponent(
        ControllerView(
          controller: view,
          builder: () => view.value == 'gone' ? div([]) : area(),
        ),
      );
      await Future<void>.delayed(settle);
      dragThumb();
      await Future<void>.delayed(settle);
      final dragged = c.metrics(ScrollAreaAxis.y).before;
      expect(dragged, greaterThan(100));
      view.setValue('gone');
      await Future<void>.delayed(settle);
      expect(c.metrics(ScrollAreaAxis.y).before, dragged);
      expect(escape(), true);
      expect(c.metrics(ScrollAreaAxis.y).before, dragged);
    },
  );

  testClient(
    "Escape mid-drag still puts a scrollbar's content back where the drag began",
    (tester) async {
      tester.pumpComponent(area());
      await Future<void>.delayed(settle);
      viewport().scrollTop = 100;
      await Future<void>.delayed(settle);
      final at = dragThumb();
      await Future<void>.delayed(settle);
      expect(viewport().scrollTop, greaterThan(200));
      expect(escape(), false);
      await Future<void>.delayed(settle);
      expect(viewport().scrollTop, 100);
      expect(c.dragging, isNull);
      // Later moves and the release change nothing.
      pointer('pointermove', x: at.x, y: at.y + 20);
      pointer('pointerup', x: at.x, y: at.y + 20);
      await Future<void>.delayed(settle);
      expect(viewport().scrollTop, 100);
    },
  );

  testClient(
    "a new press on a scrollbar's thumb after a missed release leaves the content where the drag took it",
    (tester) async {
      tester.pumpComponent(area());
      await Future<void>.delayed(settle);
      dragThumb();
      await Future<void>.delayed(settle);
      final dragged = viewport().scrollTop;
      expect(dragged, greaterThan(100));
      final r = thumb().getBoundingClientRect();
      thumb().dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            pointerType: 'mouse',
            isPrimary: true,
            pointerId: 2,
            clientX: r.left.round() + 2,
            clientY: r.top.round() + 2,
            buttons: 1,
          ),
        ),
      );
      await Future<void>.delayed(settle);
      expect(viewport().scrollTop, dragged);
      // The new press owns the drag now.
      pointer(
        'pointermove',
        id: 2,
        x: r.left.round() + 2,
        y: r.top.round() + 12,
      );
      await Future<void>.delayed(settle);
      expect(viewport().scrollTop, greaterThan(dragged));
      pointer('pointerup', id: 2);
    },
  );

  testClient(
    'a scrollbar drag the browser cancels leaves the content where the drag took it',
    (tester) async {
      tester.pumpComponent(area());
      await Future<void>.delayed(settle);
      dragThumb();
      await Future<void>.delayed(settle);
      final dragged = viewport().scrollTop;
      expect(dragged, greaterThan(100));
      pointer('pointercancel');
      await Future<void>.delayed(settle);
      expect(viewport().scrollTop, dragged);
      expect(c.dragging, isNull);
    },
  );
}
