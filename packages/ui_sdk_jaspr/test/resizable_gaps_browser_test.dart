@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream resizable.test.ts and resizable-props.test.ts handle
// cases on SdkResizable.
void main() {
  late ResizableController c;
  late List<List<double>> commits;

  Future<web.HTMLElement> mount(ClientTester tester) async {
    commits = [];
    c = ResizableController(
      const [ResizablePanel('a'), ResizablePanel('b')],
      initial: [30, 70],
      onCommit: (e) => commits.add(e.value),
    );
    tester.pumpComponent(
      div(
        attributes: {'style': 'width:208px;display:flex'},
        [
          SdkResizable(
            id: 'g',
            label: 'Columns',
            controller: c,
            panelBuilder: (p) => .text(p.id),
          ),
        ],
      ),
    );
    await pumpEventQueue();
    return web.document.querySelector('#g > [role=separator]')!
        as web.HTMLElement;
  }

  testClient(
    'arrows move a handle, and leave Alt, Control and Meta to the browser',
    (tester) async {
      final handle = await mount(tester);
      handle.focus();
      bool press({bool alt = false, bool ctrl = false, bool meta = false}) =>
          handle.dispatchEvent(
            web.KeyboardEvent(
              'keydown',
              web.KeyboardEventInit(
                key: 'ArrowRight',
                altKey: alt,
                ctrlKey: ctrl,
                metaKey: meta,
                bubbles: true,
                cancelable: true,
              ),
            ),
          );
      expect(press(alt: true), true, reason: 'Alt');
      expect(press(ctrl: true), true, reason: 'Control');
      expect(press(meta: true), true, reason: 'Meta');
      expect(c.layout, [30, 70]);
      expect(press(), false);
      expect(c.layout, [31, 69]);
    },
  );

  testClient(
    'a handle disabled mid-drag stops following the pointer, like a disabled group',
    (tester) async {
      final handle = await mount(tester);
      final r = handle.getBoundingClientRect();
      final x = r.left.round() + 1, y = r.top.round() + 1;
      void send(String type, int dx) => handle.dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            pointerId: 1,
            pointerType: 'mouse',
            isPrimary: true,
            button: 0,
            buttons: type == 'pointerup' ? 0 : 1,
            clientX: x + dx,
            clientY: y,
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      send('pointerdown', 0);
      send('pointermove', 20);
      await pumpEventQueue();
      final moved = c.layout;
      expect(moved.first, greaterThan(30));
      c.setHandleDisabled(0, true);
      await pumpEventQueue();
      expect(commits, [moved]);
      expect(c.dragging, isNull);
      expect(handle.getAttribute('aria-disabled'), 'true');
      send('pointermove', 60);
      await pumpEventQueue();
      expect(c.layout, moved);
      send('pointerup', 60);
      expect(commits, hasLength(1));
    },
  );
}
