@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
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
    'accordion respects per-trigger disabling, inherited state, mounted panels and imperative focus',
    (tester) async {
      final c = AccordionController(['a', 'b']);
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
      final a =
          web.document.getElementById('sections-a-trigger')
              as web.HTMLButtonElement;
      final b =
          web.document.getElementById('sections-b-trigger')
              as web.HTMLButtonElement;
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
      expect(c.value, ['a']);
    },
  );
}
