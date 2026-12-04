@TestOn('browser')
library;

import 'dart:js_interop_unsafe';

import 'package:universal_web/js_interop.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  group('Firefox page search', () {
    for (final accordion in [false, true]) {
      testClient(
        'finding hidden text opens its disclosure (accordion=$accordion)',
        (tester) async {
          const needle = 'Maple receipts are kept here';
          final collapse = CollapsibleController();
          final reasons = <Object>[];
          final sections = AccordionController([
            'data',
            'other',
          ], onChange: (change) => reasons.add(change.reason));
          tester.pumpComponent(
            accordion
                ? SdkAccordion(
                    id: 'browser-find',
                    controller: sections,
                    hiddenUntilFound: true,
                    triggerBuilder: (v, _) => .text(v),
                    panelBuilder: (v) =>
                        .text(v == 'data' ? needle : 'Unrelated content'),
                  )
                : SdkCollapsible(
                    id: 'browser-find',
                    controller: collapse,
                    hiddenUntilFound: true,
                    onChange: (change) => reasons.add(change.reason),
                    trigger: .text('Records'),
                    content: .text(needle),
                  ),
          );
          await pumpEventQueue();
          final panel = web.document.getElementById(
            accordion ? 'browser-find-data-panel' : 'browser-find',
          )!;
          expect(panel.getAttribute('hidden'), 'until-found');
          expect(
            web.window.callMethod<JSBoolean>('find'.toJS, needle.toJS).toDart,
            true,
          );
          for (var i = 0; i < 80 && panel.hasAttribute('hidden'); i++) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
          expect(panel.hasAttribute('hidden'), false);
          expect(
            web.document
                .querySelector('[aria-expanded]')!
                .getAttribute('aria-expanded'),
            'true',
          );
          expect(reasons, [
            accordion
                ? AccordionReason.findInPage
                : DisclosureReason.findInPage,
          ]);
          if (accordion) expect(sections.value, ['data']);
        },
      );
    }
  }, testOn: 'firefox');

  testClient('a display utility cannot expose a hidden accordion panel', (
    tester,
  ) async {
    final css = web.HTMLStyleElement()
      ..textContent = '[data-slot="accordion-panel"] { display:flex }';
    web.document.head!.append(css);
    addTearDown(() => css.remove());
    final c = AccordionController(['a', 'b', 'find']);
    tester.pumpComponent(
      SdkAccordion(
        id: 'styled',
        controller: c,
        keepMounted: true,
        findItemInPage: (v) => v == 'find',
        triggerBuilder: (v, _) => .text(v),
        panelBuilder: (v) => .text('Details for $v'),
      ),
    );
    await pumpEventQueue();
    web.Element panel(String v) =>
        web.document.getElementById('styled-$v-panel')!;
    String display(String v) => web.window.getComputedStyle(panel(v)).display;
    expect(display('a'), 'none');
    expect(display('b'), 'none');
    expect(display('find'), 'flex');
    expect(panel('find').getAttribute('hidden'), 'until-found');
    c.open('a');
    await pumpEventQueue();
    expect(display('a'), 'flex');
    expect(display('b'), 'none');
    expect(
      web.document.head!.querySelectorAll('style[data-ui-sdk-hidden]').length,
      1,
    );
  });

  testClient(
    'accordion choices follow trigger labels, order, and availability',
    (tester) async {
      final registry = ObservationRegistry();
      final sections = AccordionController(
        ['a', 'b', 'c', 'd'],
        multiple: true,
        initial: ['d'],
      );
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkAccordion(
            id: 'help',
            observationLabel: 'Help',
            controller: sections,
            keepMounted: true,
            triggerDisabled: (value) => value == 'd',
            triggerBuilder: (value, _) => span([
              .text(
                const {
                  'a': 'Billing',
                  'b': 'Returns',
                  'c': 'Returns',
                  'd': 'Staff',
                }[value]!,
              ),
            ]),
            panelBuilder: (value) => span([.text('Panel for $value')]),
          ),
        ),
      );
      await pumpEventQueue();
      Future<AgentStatus> act(
        String name, [
        List<Object?> args = const [],
      ]) async => (await registry.act([AgentStep('Help', name, args)])).status;
      final root = web.document.getElementById('help')!;
      final b = web.document
          .getElementById('help-b-trigger')!
          .closest('[data-slot=accordion-item]')!;
      root.insertBefore(b, root.firstElementChild);
      final items = registry.query(within: 'Help').single.items;
      expect(items.map((item) => item.label), [
        'Returns',
        'Billing',
        'Returns',
        'Staff',
      ]);
      expect(items.last.disabled, isTrue);
      expect(await act('open', ['Returns']), AgentStatus.refused);
      expect(
        await act('setValue', [
          ['d', 'Billing', 'Missing'],
        ]),
        AgentStatus.refused,
      );
      expect(sections.value, ['d']);
      web.document
          .getElementById('help-c-trigger')!
          .setAttribute('data-agent-hidden', '');
      expect(
        await act('setValue', [
          ['d', 'Returns', 'Billing'],
        ]),
        AgentStatus.completed,
      );
      expect(sections.value, ['d', 'b', 'a']);
      expect(await act('close', ['Staff']), AgentStatus.refused);
      expect(await act('closeAll'), AgentStatus.completed);
      expect(sections.value, ['d']);
      expect(await act('toggle', ['Billing']), AgentStatus.completed);
      expect(sections.value, ['d', 'a']);
    },
  );

  testClient(
    'controller focus and openAll follow mounted item order within the accordion',
    (tester) async {
      final sections = AccordionController(['a', 'b', 'c'], multiple: true);
      tester.pumpComponent(
        SdkAccordion(
          id: 'ordered',
          controller: sections,
          triggerBuilder: (key, _) => .text(key),
          panelBuilder: (key) => .text(key),
        ),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('ordered')!;
      final b = web.document.getElementById('ordered-b-trigger')!;
      final item = b.closest('[data-slot=accordion-item]')!;
      root.insertBefore(item, root.firstElementChild);
      sections.focus();
      expect(web.document.activeElement?.id, 'ordered-b-trigger');
      expect(sections.openAll(), isTrue);
      expect(sections.value, ['b', 'a', 'c']);
      await pumpEventQueue();
      final host = web.HTMLDivElement();
      final parent = root.parentNode!;
      parent.appendChild(host);
      final shadow = host.attachShadow(web.ShadowRootInit(mode: 'open'));
      shadow.appendChild(root);
      try {
        sections.focus('c');
        expect(shadow.activeElement?.id, 'ordered-c-trigger');
        sections.focus();
        expect(shadow.activeElement, b);
      } finally {
        parent.insertBefore(root, host);
        host.remove();
      }
    },
  );

  testClient(
    'accordion respects per-trigger disabling, inherited state, mounted panels and imperative focus',
    (tester) async {
      final c = AccordionController(['a', 'b'], multiple: true);
      tester.pumpComponent(
        fieldset(id: 'set', [
          SdkAccordion(
            id: 'sections',
            controller: c,
            triggerBuilder: (key, _) => span([.text(key)]),
            panelBuilder: (key) => span([.text('body $key')]),
            triggerDisabled: (v) => v == 'a',
            findItemInPage: (v) => v == 'a',
          ),
        ]),
      );
      await pumpEventQueue();
      final a = web.document.getElementById(
        'sections-a-trigger',
      ) as web.HTMLButtonElement;
      final b = web.document.getElementById(
        'sections-b-trigger',
      ) as web.HTMLButtonElement;
      c.focus('a');
      expect(web.document.activeElement, a);
      a.click();
      expect(c.value, isEmpty);
      web.document
          .getElementById('sections-a-panel')!
          .dispatchEvent(web.Event('beforematch'));
      await pumpEventQueue();
      expect(c.value, ['a']);
      expect(web.document.getElementById('sections-b-panel'), isNull);
      (web.document.getElementById('set') as web.HTMLFieldSetElement).disabled =
          true;
      await pumpEventQueue();
      expect(b.getAttribute('aria-disabled'), 'true');
      b.click();
      expect(c.openAll(), false);
      expect(c.closeAll(), false);
      expect(c.value, ['a']);
      web.document.getElementById('set')!.removeAttribute('disabled');
      await pumpEventQueue();
      expect(c.openAll(), true);
    },
  );
}
