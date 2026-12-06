@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'agent layout text uses the same proportions as numeric array input',
    (tester) async {
      final registry = ObservationRegistry();
      final c = ResizableController(const [
        ResizablePanel('left'),
        ResizablePanel('right'),
      ]);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkResizable(
            id: 'layout',
            label: 'Columns',
            controller: c,
            panelBuilder: (p) => .text(p.id),
          ),
        ),
      );
      await pumpEventQueue();
      Future<AgentStatus> layout(Object value) async => (await registry.act([
        AgentStep('Columns', 'setLayout', [value]),
      ])).status;
      expect(await layout('60,40'), AgentStatus.completed);
      await pumpEventQueue();
      final handle = web.document.querySelector('#layout > [role=separator]')!;
      expect(handle.getAttribute('aria-valuenow'), '60');
      expect(await layout('20,no'), AgentStatus.refused);
      expect(c.layout, [60, 40]);
      expect(await layout([35, 65]), AgentStatus.completed);
      await pumpEventQueue();
      expect(handle.getAttribute('aria-valuenow'), '35');
    },
  );

  testClient(
    'nested handles address their own panels and another window can restore saved proportions',
    (tester) async {
      const panes = [ResizablePanel('left'), ResizablePanel('right')];
      final outer = ResizableController(panes, autoSaveId: 'browser-test'),
          inner = ResizableController(panes);
      final key = resizableStorageKey('browser-test');
      web.window.localStorage.removeItem(key);
      tester.pumpComponent(
        SdkResizable(
          id: 'workspace',
          controller: outer,
          panelBuilder: (p) => p.id == 'left'
              ? SdkResizable(
                  id: 'nested',
                  controller: inner,
                  panelBuilder: (x) => span([.text(x.id)]),
                )
              : span([.text('Right')]),
        ),
      );
      await pumpEventQueue();
      final handle = web.document.querySelector(
        '#nested > [role=separator]',
      ) as web.HTMLElement;
      handle.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'ArrowRight', bubbles: true),
        ),
      );
      handle.dispatchEvent(
        web.KeyboardEvent(
          'keyup',
          web.KeyboardEventInit(key: 'ArrowRight', bubbles: true),
        ),
      );
      await pumpEventQueue();
      expect(inner.layout, [51, 49]);
      expect(outer.layout, [50, 50]);
      final frame =
          web.document.createElement('iframe') as web.HTMLIFrameElement;
      web.document.body!.appendChild(frame);
      try {
        frame.contentWindow!.localStorage.setItem(
          key,
          '{"left,right":[65,35]}',
        );
        for (var i = 0; i < 20 && outer.layout.first != 65; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(outer.layout, [65, 35]);
        expect(inner.layout, [51, 49]);
      } finally {
        frame.remove();
        web.window.localStorage.removeItem(key);
      }
    },
  );
}
