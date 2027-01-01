@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'radio discovery follows rendered order and selects typed choices',
    (tester) async {
      final registry = ObservationRegistry();
      final radio = RadioController<int>(
        [1, 2, 3, 4],
        initial: 1,
        disabledItems: {3},
      );
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkRadioGroup<int>(
            controller: radio,
            label: 'Shipping',
            id: 'shipping',
            serialize: (value) => value == 4 ? 'express' : 'option-$value',
            layoutBuilder: (choice) => [
              choice(4),
              choice(3),
              choice(2),
              choice(1),
            ],
            keepIndicatorMounted: true,
            indicatorBuilder: (_, _) => .text('tick'),
            itemBuilder: (value, _) => .text(
              const {
                1: 'Post',
                2: 'Courier',
                3: 'Pickup',
                4: 'Courier',
              }[value]!,
            ),
          ),
        ),
      );
      await pumpEventQueue();
      Future<AgentStatus> select(Object? input) async => (await registry.act([
        AgentStep('Shipping', 'setValue', [input]),
      ])).status;
      final items = registry.query(within: 'Shipping').single.items;
      expect(items.map((item) => item.value), [
        'express',
        'option-3',
        'option-2',
        'option-1',
      ]);
      expect(items.map((item) => item.label), [
        'Courier',
        'Pickup',
        'Courier',
        'Post',
      ]);
      expect(items[1].disabled, isTrue);
      expect(await select('Courier'), AgentStatus.refused);
      expect(await select(3), AgentStatus.refused);
      expect(await select('express'), AgentStatus.completed);
      expect(radio.value, 4);
      web.document
          .getElementById('shipping-radio-3')!
          .parentElement!
          .setAttribute('hidden', '');
      expect(await select(4), AgentStatus.refused);
      expect(await select('express'), AgentStatus.refused);
      expect(await select('Courier'), AgentStatus.completed);
      expect(radio.value, 2);
      expect(await select(1), AgentStatus.completed);
      expect(radio.value, 1);
    },
  );

  testClient(
    'agent tab choices follow rendered names, order and availability',
    (tester) async {
      final registry = ObservationRegistry();
      final tabs = TabsController(
        ['home', 'b', 'c', 'locked'],
        disabled: {'locked'},
      );
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkTabs(
            id: 'choices',
            label: 'Pages',
            controller: tabs,
            tabIcon: (_) => .text('Decorative'),
            tabLabel: (value) => value,
            tabBuilder: (value, _) =>
                span([.text(value == 'home' ? 'Overview' : 'Résumé')]),
            panel: (value) => .text('Panel $value'),
          ),
        ),
      );
      await pumpEventQueue();
      AgentComponent snapshot() => registry.query(within: 'Pages').single;
      // Only the step itself, which names the tab by its value: a refused
      // step's look behind the other tabs would select them, and rendering
      // them puts back the attributes this test changes by hand.
      Future<AgentStatus> select(String name, [String? value]) async {
        final step = AgentStep('Pages', 'setValue', [name]);
        return (await registry.act(
          [step],
          allow: (_, asked) => asked.arguments.single == (value ?? name),
        )).status;
      }

      final ref = snapshot().ref;
      expect(snapshot().items.map((item) => item.label), [
        'Overview',
        'Résumé',
        'Résumé',
        'Résumé',
      ]);
      expect(await select('resume'), AgentStatus.refused);
      final b = web.document.getElementById('choices-tab-b')!;
      final c = web.document.getElementById('choices-tab-c')!;
      c.setAttribute('hidden', '');
      final locked = web.document.getElementById('choices-tab-locked')!;
      locked.setAttribute('aria-label', 'Locked');
      b.parentElement!.insertBefore(
        b,
        b.parentElement!.querySelector('[role=tab]'),
      );
      expect(snapshot().items.map((item) => item.value), [
        'b',
        'home',
        'locked',
      ]);
      expect(snapshot().items.last.disabled, isTrue);
      expect(await select('c'), AgentStatus.refused);
      expect(await select('Locked'), AgentStatus.refused);
      expect(await select('resume', 'b'), AgentStatus.completed);
      expect(tabs.selected, 'b');
      expect(
        (await registry.act(
          [
            AgentStep('Pages', 'setValue', ['Overview']),
          ],
          allow: (_, _) {
            web.document
                .getElementById('choices-tab-home')!
                .setAttribute('aria-disabled', 'true');
            return true;
          },
        )).status,
        AgentStatus.refused,
      );
      await pumpEventQueue();
      final privateTab = web.document.getElementById('choices-tab-b')!;
      privateTab.setAttribute('aria-label', 'Internal reports');
      expect(registry.query(text: 'Internal reports').single.ref, ref);
      privateTab.setAttribute('data-agent-secret', '');
      expect(registry.query(text: 'Internal reports'), isEmpty);
      expect(await select('b'), AgentStatus.refused);
      expect(snapshot().ref, ref);
    },
  );

  testClient(
    'an external form restores the segment its controlled owner accepts',
    (tester) async {
      var accept = false;
      final reasons = <RadioReason>[];
      late RadioController<String> segments;
      segments = RadioController(
        ['day', 'week'],
        controlled: true,
        initial: 'week',
        defaultValue: 'day',
        onChange: (event) {
          reasons.add(event.reason);
          if (accept) segments.syncValue(event.value);
        },
      );
      tester.pumpComponent(
        div([
          form(id: 'report-form', []),
          SdkSegmentedControl(
            id: 'report-period',
            label: 'Period',
            name: 'period',
            form: 'report-form',
            controller: segments,
            itemBuilder: (value, _) => .text(value),
          ),
        ]),
      );
      await pumpEventQueue();
      final owner =
          web.document.getElementById('report-form') as web.HTMLFormElement;
      String submitted() =>
          (web.FormData(owner).get('period') as JSString).toDart;
      expect(submitted(), 'week');
      owner.reset();
      await pumpEventQueue();
      expect(submitted(), 'week');
      accept = true;
      owner.reset();
      await pumpEventQueue();
      expect(segments.value, 'day');
      expect(submitted(), 'day');
      expect(reasons, [RadioReason.reset, RadioReason.reset]);
    },
  );
  testClient(
    'a tab indicator retains its last box while its list is hidden or the pointer passes a disabled tab',
    (tester) async {
      final tabs = TabsController(['a', 'b', 'c'], disabled: {'c'});
      tester.pumpComponent(
        div(id: 'tab-container', [
          SdkTabs(
            id: 'hover',
            label: 'Pages',
            controller: tabs,
            followHover: true,
            tabLabel: (value) => value,
            panel: (value) => .text(value),
          ),
        ]),
      );
      await pumpEventQueue();
      final indicator =
          web.document.getElementById('hover-indicator') as web.HTMLElement;
      String left() => indicator.style.getPropertyValue('--active-tab-left');
      void over(String id) => web.document
          .getElementById(id)!
          .dispatchEvent(
            web.PointerEvent(
              'pointerover',
              web.PointerEventInit(bubbles: true, pointerType: 'mouse'),
            ),
          );
      final selected = left();
      over('hover-tab-b');
      final hovered = left();
      expect(hovered, isNot(selected));
      over('hover-tab-c');
      expect(left(), hovered);
      indicator.parentElement!.dispatchEvent(web.PointerEvent('pointerleave'));
      expect(left(), selected);
      final container = web.document.getElementById('tab-container')!;
      container.setAttribute('hidden', '');
      tabs.select('b');
      await pumpEventQueue();
      expect(indicator.hasAttribute('data-visible'), isTrue);
      expect(left(), selected);
      container.removeAttribute('hidden');
      for (var i = 0; i < 10 && left() == selected; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(left(), hovered);
    },
  );

  testClient('Alt-arrow leaves tabs and radio choices with the browser', (
    tester,
  ) async {
    final tabs = TabsController(['first', 'second']);
    final radio = RadioController(['first', 'second'], initial: 'first');
    tester.pumpComponent(
      div([
        SdkTabs(
          id: 'alt-tabs',
          label: 'Pages',
          controller: tabs,
          tabLabel: (value) => value,
          panel: (value) => .text(value),
        ),
        SdkRadioGroup(
          id: 'alt-radio',
          controller: radio,
          itemBuilder: (value, _) => .text(value),
        ),
      ]),
    );
    await pumpEventQueue();
    for (final (id, value) in [
      ('alt-tabs-tab-first', () => tabs.focused),
      ('alt-radio-radio-0', () => radio.value),
    ]) {
      final node = web.document.getElementById(id) as web.HTMLElement;
      node.focus();
      bool right(bool alt) => node.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 'ArrowRight',
            bubbles: true,
            cancelable: true,
            altKey: alt,
          ),
        ),
      );
      expect(right(true), isTrue);
      expect(value(), 'first');
      expect(right(false), isFalse);
      expect(value(), 'second');
    }
  });

  testClient(
    'tab icons mirror in RTL and panels can opt into retained content',
    (tester) async {
      final c = TabsController(['a', 'b', 'c']);
      tester.pumpComponent(
        div(
          attributes: {'dir': 'rtl'},
          [
            SdkTabs(
              id: 'parts',
              label: 'Parts',
              controller: c,
              tabLabel: (v) => v,
              panel: (v) => span(id: 'content-$v', [.text(v)]),
              keepMounted: false,
              keepPanelMounted: (v) => v == 'b',
              tabIcon: (v) => v == 'a' ? span([.text('Icon')]) : null,
              mirrorTabIcon: (v) => v == 'a',
              indicator: span(id: 'custom-indicator', []),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final icon = web.document.querySelector('[data-slot=tabs-tab-icon]')!;
      expect(icon.getAttribute('aria-hidden'), 'true');
      expect(
        web.window.getComputedStyle(icon).getPropertyValue('scale'),
        '-1 1',
      );
      expect(icon.closest('[role=tab]')!.hasAttribute('data-has-icon'), isTrue);
      expect(web.document.getElementById('custom-indicator'), isNotNull);
      final retained = web.document.getElementById('content-b');
      expect(retained, isNotNull);
      expect(web.document.getElementById('content-c'), isNull);
      c.select('b');
      await pumpEventQueue();
      expect(web.document.getElementById('content-b'), retained);
    },
  );

  testClient(
    'tab indicator measures scaled layout and follows collection changes',
    (tester) async {
      final c = TabsController(['a', 'b', 'c']);
      tester.pumpComponent(
        div(
          attributes: {
            'style': 'transform:scale(.75);transform-origin:top left',
          },
          [
            SdkTabs(
              id: 'scaled',
              label: 'Letters',
              controller: c,
              tabLabel: (v) => v,
              panel: (v) => span([.text(v)]),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final indicator =
          web.document.getElementById('scaled-indicator') as web.HTMLElement;
      final first =
          web.document.getElementById('scaled-tab-a') as web.HTMLElement;
      expect(indicator.hasAttribute('data-visible'), true);
      final width = double.parse(
        indicator.style
            .getPropertyValue('--active-tab-width')
            .replaceAll('px', ''),
      );
      expect(width, closeTo(first.offsetWidth, 1));
      c.select('b');
      await pumpEventQueue();
      expect(indicator.getAttribute('data-activation-direction'), 'right');
      c.replaceTabs(['a', 'c']);
      await pumpEventQueue();
      expect(c.selected, 'c');
      expect(web.document.getElementById('scaled-tab-b'), isNull);
      expect(indicator.hasAttribute('data-visible'), true);
    },
  );

  testClient(
    'the indicator follows the selected tab when the tabs\' padding changes in a list of fixed width',
    (tester) async {
      final c = TabsController(['a', 'b'], initial: 'b');
      tester.pumpComponent(
        SdkTabs(
          id: 'padded',
          label: 'Letters',
          controller: c,
          tabLabel: (v) => 'Letter $v',
          panel: (v) => span([.text(v)]),
        ),
      );
      await pumpEventQueue();
      final tabs = [
        for (final v in ['a', 'b'])
          web.document.getElementById('padded-tab-$v') as web.HTMLElement,
      ];
      tabs.first.parentElement!.setAttribute('style', 'width:600px');
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final indicator =
          web.document.getElementById('padded-indicator') as web.HTMLElement;
      double side(String name) => double.parse(
        indicator.style
            .getPropertyValue('--active-tab-$name')
            .replaceAll('px', ''),
      );
      final before = side('left');
      for (final tab in tabs) {
        tab.style.paddingInline = '20px';
      }
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(side('left'), greaterThan(before + 10));
      expect(side('width'), closeTo(tabs.last.offsetWidth, 1));
    },
  );

  testClient(
    'search stays focused through empty results and restores the trigger after selection',
    (tester) async {
      final c = SelectController([
        const SelectOption('a', 'Álpha'),
        const SelectOption('b', 'Beta'),
      ]);
      tester.pumpComponent(
        SdkSelect(
          id: 'searchable',
          label: 'Letter',
          placeholder: 'Pick',
          searchLabel: 'Filter letters',
          controller: c,
        ),
      );
      await pumpEventQueue();
      final trigger = web.document.getElementById(
        'searchable-trigger',
      ) as web.HTMLButtonElement;
      trigger.focus();
      trigger.click();
      await pumpEventQueue();
      final search = web.document.getElementById(
        'searchable-search',
      ) as web.HTMLInputElement;
      expect(web.document.activeElement?.id, search.id);
      search.value = 'missing';
      search.dispatchEvent(web.InputEvent('input'));
      await pumpEventQueue();
      expect(c.isOpen, true);
      expect(c.visible, isEmpty);
      search.value = 'alp';
      search.dispatchEvent(web.InputEvent('input'));
      await pumpEventQueue();
      search.dispatchEvent(
        web.KeyboardEvent('keydown', web.KeyboardEventInit(key: 'Enter')),
      );
      await pumpEventQueue();
      expect(c.selected, 'a');
      expect(web.document.activeElement?.id, trigger.id);
    },
  );

  testClient(
    'multiple select validates, submits repeated names to its owner and resets',
    (tester) async {
      final c = SelectController(
        const [SelectOption('a', 'A'), SelectOption('b', 'B')],
        multiple: true,
        required: true,
      );
      tester.pumpComponent(
        div([
          form(id: 'owner', []),
          SdkSelect(
            id: 'many',
            label: 'Many',
            placeholder: 'Choose',
            controller: c,
            name: 'item',
            form: 'owner',
          ),
        ]),
      );
      await pumpEventQueue();
      final formNode =
          web.document.getElementById('owner') as web.HTMLFormElement;
      expect(formNode.checkValidity(), false);
      c.open();
      c.choose('b');
      c.choose('a');
      await pumpEventQueue();
      expect(c.isOpen, true);
      expect(web.document.getElementById('many-trigger')!.textContent, 'B, A');
      expect(formNode.checkValidity(), true);
      expect(
        web.FormData(formNode)
            .getAll('item')
            .toDart
            .map((value) => (value as JSString).toDart),
        ['a', 'b'],
      );
      formNode.reset();
      await pumpEventQueue();
      expect(c.selectedValues, isEmpty);
      expect(formNode.checkValidity(), false);
    },
  );
  testClient('external changes update tab panels, selection and popup', (
    tester,
  ) async {
    final tabs = TabsController(
      ['a', 'b'],
      orientation: TabsOrientation.vertical,
      activation: TabsActivation.automatic,
      loop: false,
    );
    final select = SelectController(const [
      SelectOption('a', 'First'),
      SelectOption('b', 'Second'),
    ]);
    tester.pumpComponent(
      div([
        SdkTabs(
          id: 'tabs',
          label: 'Tabs',
          controller: tabs,
          tabLabel: (v) => v,
          panel: (v) => .text(v),
        ),
        SdkSelect(
          id: 'pick',
          label: 'Pick',
          placeholder: 'Choose',
          controller: select,
        ),
      ]),
    );
    await pumpEventQueue();
    tabs.move(TabMove.next);
    tabs.move(TabMove.next);
    select.boundary(last: true);
    await pumpEventQueue();
    final trigger = web.document.getElementById('pick-trigger')!;
    expect(
      web.document.getElementById('tabs-panel-b')!.hasAttribute('hidden'),
      false,
    );
    expect(trigger.getAttribute('aria-activedescendant'), 'pick-option-b');
    select.choose('b');
    await pumpEventQueue();
    expect(trigger.textContent, 'Second');
    expect(trigger.getAttribute('aria-expanded'), 'false');
  });
}
