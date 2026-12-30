@TestOn('browser')
library;

import 'package:jaspr/dom.dart' show button, div, input;
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('stepper labels, focus, disabled steps and retained panels', (
    tester,
  ) async {
    final c = StepperController(
      items: const [
        StepperItem('a', 'Address', description: 'Where it ships'),
        StepperItem('b', 'Billing'),
        StepperItem('c', 'Confirm'),
      ],
    );
    tester.pumpComponent(
      SdkStepper(
        controller: c,
        id: 'order',
        label: 'Order',
        keepMounted: true,
        panelBuilder: (i) => Component.text(i.title),
      ),
    );
    await pumpEventQueue();
    web.HTMLElement part(String id) =>
        web.document.getElementById('order-$id') as web.HTMLElement;
    final a = part('trigger-a');
    expect(a.getAttribute('aria-describedby'), 'order-description-a');
    expect(a.getAttribute('aria-current'), 'step');
    c.focus();
    expect(web.document.activeElement, a);
    a.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'End', bubbles: true),
      ),
    );
    await pumpEventQueue();
    expect(web.document.activeElement, part('trigger-c'));
    expect(part('trigger-c').tabIndex, 0);
    part('trigger-c').click();
    expect(c.current, 'a');
    part('trigger-b').click();
    await pumpEventQueue();
    expect(c.current, 'b');
    expect(part('panel-a').hasAttribute('hidden'), true);
    expect(part('trigger-a').hasAttribute('data-complete'), true);
  });

  // The finished stepper, or one made of authored parts.
  Component signUp(StepperController c, {required bool authored}) {
    Component field(String value) => input(id: 'field-$value');
    if (!authored) {
      return SdkStepper(
        id: 'sign-up',
        label: 'Sign up',
        controller: c,
        panelBuilder: (item) => field(item.value),
      );
    }
    return SdkPrimitive(
      definition: stepperPrimitive,
      options: SdkStepperOptions(controller: c),
      builder: (_) => div([
        for (final item in c.items)
          SdkPrimitivePart(
            slot: 'trigger',
            properties: {'value': item.value},
            builder: (_) => button(id: 'sign-up-trigger-${item.value}', [
              .text(item.title),
            ]),
          ),
        for (final item in c.items)
          if (c.current == item.value)
            SdkPrimitivePart(
              key: ValueKey(item.value),
              slot: 'panel',
              properties: {'value': item.value},
              builder: (_) => div([field(item.value)]),
            ),
      ]),
    );
  }

  StepperController steps() => StepperController(
    items: const [StepperItem('email', 'Email'), StepperItem('city', 'City')],
  );
  web.HTMLElement el(String id) =>
      web.document.getElementById(id) as web.HTMLElement;

  for (final authored in [false, true]) {
    testClient(
      'a field whose panel leaves with its step hands focus to the new current step (authored=$authored)',
      (tester) async {
        final c = steps();
        tester.pumpComponent(signUp(c, authored: authored));
        await pumpEventQueue();
        el('field-email').focus();
        c.next();
        await pumpEventQueue();
        expect(web.document.getElementById('field-email'), isNull);
        expect(web.document.activeElement, el('sign-up-trigger-city'));
      },
    );

    testClient(
      'a panel that leaves without focus inside leaves focus where it is (authored=$authored)',
      (tester) async {
        final c = steps();
        tester.pumpComponent(
          div([button(id: 'outside', []), signUp(c, authored: authored)]),
        );
        await pumpEventQueue();
        el('field-email').focus();
        el('outside').focus();
        c.next();
        await pumpEventQueue();
        expect(web.document.activeElement, el('outside'));
        c.previous();
        await pumpEventQueue();
        el('field-email').focus();
        el('field-email').blur();
        await pumpEventQueue();
        c.next();
        await pumpEventQueue();
        expect(web.document.activeElement, web.document.body);
      },
    );
  }

  // A hidden part says that its step has no mark. One left out says nothing.
  for (final hidden in [false, true]) {
    testClient(
      'an agent asks about steps that authored parts leave out (hidden=$hidden)',
      (tester) async {
        final registry = ObservationRegistry();
        final c = steps();
        tester.pumpComponent(
          SdkPrimitive(
            definition: stepperPrimitive,
            options: SdkStepperOptions(controller: c),
            observer: registry,
            observationLabel: 'Sign up',
            builder: (_) => div([
              for (final item in c.items)
                if (hidden || c.current == item.value)
                  SdkPrimitivePart(
                    key: ValueKey(item.value),
                    slot: 'item',
                    properties: {'value': item.value},
                    builder: (_) => div(
                      attributes: {if (c.current != item.value) 'hidden': ''},
                      [.text(item.title)],
                    ),
                  ),
            ]),
          ),
        );
        await pumpEventQueue();
        final next = AgentStep('Sign up', 'next');
        if (!hidden) {
          final asked = await registry.act([next]);
          expect(asked.status, AgentStatus.confirmationRequired);
          expect(asked.message, contains("can't be read"));
          expect(c.value, isNull);
        }
        final outcome = await registry.act([
          next,
        ], allow: hidden ? null : (_, _) => true);
        expect(outcome.ok, isTrue);
        expect(c.value, 'city');
      },
    );
  }

  for (final authored in [false, true]) {
    testClient('an agent moves a stepper without marks (authored=$authored)', (
      tester,
    ) async {
      final registry = ObservationRegistry();
      final c = steps();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: signUp(c, authored: authored),
        ),
      );
      await pumpEventQueue();
      expect((await registry.act([AgentStep('stepper', 'next')])).ok, isTrue);
      expect(c.value, 'city');
    });
  }

  testClient('an agent asks a step marked in authored parts', (tester) async {
    final registry = ObservationRegistry();
    final c = steps();
    tester.pumpComponent(
      SdkPrimitive(
        definition: stepperPrimitive,
        options: SdkStepperOptions(controller: c),
        observer: registry,
        observationLabel: 'Sign up',
        builder: (_) => div([
          for (final item in c.items)
            SdkPrimitivePart(
              slot: 'item',
              properties: {'value': item.value},
              builder: (_) => div(
                id: 'item-${item.value}',
                attributes: {
                  if (item.value == 'email') 'data-agent-confirm': 'Leaves it',
                },
                [.text(item.title)],
              ),
            ),
        ]),
      ),
    );
    await pumpEventQueue();
    Future<AgentResult> next() => registry.act([AgentStep('Sign up', 'next')]);
    final asked = await next();
    expect(asked.status, AgentStatus.confirmationRequired);
    expect(asked.message, startsWith('Needs a person: "Leaves it"'));
    expect(c.value, isNull);
    el('item-email').removeAttribute('data-agent-confirm');
    expect((await next()).ok, isTrue);
    expect(c.value, 'city');
  });
}
