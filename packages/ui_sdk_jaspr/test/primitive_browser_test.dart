@TestOn('browser')
library;

import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:ui_sdk_jaspr/src/observation_names.dart'
    show nativeAccessibleName;
import 'package:universal_web/web.dart' as web;

class _Trigger extends StatelessComponent {
  const _Trigger(this.bind);
  final void Function()? Function(web.Element) bind;
  @override
  Component build(BuildContext context) {
    final root = togglePrimitive.of(context).parts.root.resolve(null);
    return SdkDomPart(
      slot: 'trigger',
      tag: 'button',
      id: 'part',
      bind: bind,
      attributes: {'aria-pressed': '${root.pressed}'},
      events: {'click': (_) => root.press()},
    );
  }
}

void main() {
  testClient(
    'individual Toggle observation checks the rendered button again after confirmation',
    (tester) async {
      final registry = ObservationRegistry();
      final c = ToggleController();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: Component.element(
            tag: 'div',
            id: 'wrapper',
            children: [
              SdkToggle(
                id: 'back',
                label: 'Back',
                controller: c,
                child: const Component.text('Back'),
              ),
            ],
          ),
        ),
      );
      await pumpEventQueue();
      final el = web.document.getElementById('back')!,
          wrapper = web.document.getElementById('wrapper')!;
      Future<AgentStatus> press({void Function()? pending}) async =>
          (await registry.act(
            [
              AgentStep('Back', 'setPressed', [true]),
            ],
            allow: (_, _) {
              pending?.call();
              return true;
            },
          )).status;
      expect(
        await press(pending: () => el.setAttribute('aria-disabled', 'true')),
        AgentStatus.unavailable,
      );
      expect(c.isPressed, false);
      el.removeAttribute('aria-disabled');
      wrapper.setAttribute('inert', '');
      // Inert content is behind what is open, as upstream reports it.
      expect(await press(), AgentStatus.covered);
      wrapper.removeAttribute('inert');
      expect(await press(), AgentStatus.completed);
      expect(c.isPressed, true);
    },
  );

  testClient(
    'portalled group privacy follows its mounted slot and redacts separately mounted toggles',
    (tester) async {
      final registry = ObservationRegistry();
      final history = SdkHistory(registry);
      addTearDown(history.dispose);
      final c = ToggleGroupController([], initial: ['private']);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: Component.element(
            tag: 'main',
            children: [
              const Component.element(
                tag: 'div',
                id: 'remote',
                attributes: {'data-agent-secret': ''},
              ),
              SdkPrimitive(
                definition: toggleGroupPrimitive,
                options: ToggleGroupOptions(controller: c),
                observationLabel: 'Format',
                builder: (_) => const SdkPortal(
                  container: '#remote',
                  child: SdkDomPart(
                    slot: 'group',
                    tag: 'div',
                    children: [
                      SdkToggle(
                        value: 'private',
                        label: 'Private option',
                        child: Component.text('Private option'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await pumpEventQueue();
      final group = registry.snapshot(component: 'toggle-group').single,
          item = registry.snapshot(component: 'toggle').single;
      expect(group.state, {'value': '[redacted]'});
      expect(group.items, isEmpty);
      expect(item.state, {'value': '[redacted]'});
      expect(item.label, isNull);
      expect(item.actions, isEmpty);
      expect(c.toggle('private'), true);
      expect(history.entries.last.redacted, true);
      web.document
          .getElementById('remote')!
          .removeAttribute('data-agent-secret');
      expect(registry.snapshot(component: 'toggle-group').single.state, {
        'value': [],
      });
      expect(
        registry.snapshot(component: 'toggle').single.label,
        'Private option',
      );
    },
  );

  testClient(
    'custom group observation reads live names and rechecks member availability after approval',
    (tester) async {
      final registry = ObservationRegistry();
      final c = ToggleGroupController([], multiple: true);
      tester.pumpComponent(
        SdkPrimitive(
          definition: toggleGroupPrimitive,
          options: ToggleGroupOptions(controller: c),
          observer: registry,
          observationLabel: 'Format',
          builder: (_) => const SdkDomPart(
            slot: 'group',
            tag: 'div',
            id: 'format',
            children: [
              SdkToggle(
                id: 'first',
                value: 'a',
                child: Component.fragment([
                  SdkToggleIcon(child: Component.text('Decoration')),
                  Component.text('Align'),
                ]),
              ),
              SdkToggle(
                id: 'second',
                value: 'b',
                child: Component.text('Bold'),
              ),
            ],
          ),
        ),
      );
      await pumpEventQueue();
      final first = web.document.getElementById('first')!,
          second = web.document.getElementById('second')!;
      List<String> labels() => registry
          .query(within: 'Format')
          .single
          .items
          .map((item) => item.label)
          .toList();
      expect(labels(), ['Align', 'Bold']);
      second.setAttribute('aria-label', 'Italic');
      first.setAttribute('hidden', '');
      expect(labels(), ['Italic']);
      Future<AgentStatus> select(
        String key, {
        void Function()? approve,
      }) async => (await registry.act(
        [
          AgentStep('Format', 'setValue', [
            [key],
          ]),
        ],
        allow: (_, _) {
          approve?.call();
          return true;
        },
      )).status;
      expect(await select('a'), AgentStatus.refused);
      expect(
        await select(
          'b',
          approve: () => second.setAttribute('aria-disabled', 'true'),
        ),
        AgentStatus.refused,
      );
      expect(c.value, isEmpty);
      first.removeAttribute('hidden');
      second.removeAttribute('aria-disabled');
      expect(await select('b'), AgentStatus.completed);
      await pumpEventQueue();
      web.document
          .getElementById('format')!
          .setAttribute('data-agent-secret', '');
      expect(registry.snapshot().single.state, {'value': '[redacted]'});
      expect(
        await select(
          'a',
          approve: () => second.setAttribute('aria-disabled', 'true'),
        ),
        AgentStatus.refused,
      );
      second.removeAttribute('aria-disabled');
      expect(await select('a'), AgentStatus.completed);
    },
  );

  testClient(
    'separately authored toggles join their group, rove in DOM order and release membership',
    (tester) async {
      final c = ToggleGroupController([], multiple: true);
      final events = <ToggleChange>[];
      final italic = ToggleController();
      late void Function(void Function()) update;
      var show = true, veto = true;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkPrimitive(
              definition: toggleGroupPrimitive,
              options: ToggleGroupOptions(controller: c),
              builder: (_) => SdkDomPart(
                slot: 'group',
                tag: 'div',
                dataSlot: 'toggle-group',
                id: 'custom',
                attributes: const {'role': 'group'},
                children: [
                  const SdkToggle(
                    id: 'first',
                    value: 'a',
                    child: Component.text('Align'),
                  ),
                  if (show)
                    SdkToggle(
                      id: 'italic',
                      tag: 'span',
                      value: 'i',
                      label: 'Italic',
                      controller: italic,
                      onChange: (change) {
                        events.add(change);
                        if (veto) change.cancel();
                      },
                      child: const Component.text('Italic'),
                    ),
                  const SdkToggle(
                    id: 'last',
                    value: 'b',
                    disabled: true,
                    child: Component.text('Bold'),
                  ),
                ],
              ),
            );
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      void key(web.HTMLElement node, String key) => node.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true),
        ),
      );
      expect(el('first').tabIndex, 0);
      expect(el('italic').tabIndex, -1);
      el('italic').click();
      expect(web.document.activeElement, el('italic'));
      expect(c.value, isEmpty);
      expect(events.single.event, isA<web.MouseEvent>());
      veto = false;
      expect(italic.setPressed(true), true);
      expect(italic.isPressed, true);
      el('custom').insertBefore(el('italic'), el('first'));
      c.setValue(['a', 'i']);
      expect(c.value, ['i', 'a']);
      c.focus('i');
      key(el('italic'), 'ArrowRight');
      expect(web.document.activeElement, el('first'));
      key(el('first'), 'End');
      expect(web.document.activeElement, el('last'));
      expect(el('last').getAttribute('aria-disabled'), 'true');
      update(() => show = false);
      await pumpEventQueue();
      expect(c.items.map((item) => item.value), ['a', 'b']);
      expect(c.value, ['i', 'a']);
      expect(italic.setPressed(false), false);
      update(() => show = true);
      await pumpEventQueue();
      expect(italic.isPressed, true);
      expect(el('italic').getAttribute('aria-pressed'), 'true');
    },
  );

  testClient(
    'portalled typed toggle group inherits the fieldset around its group slot',
    (tester) async {
      final c = ToggleGroupController(const [ToggleItem('a', 'Align')]);
      tester.pumpComponent(
        Component.element(
          tag: 'main',
          children: [
            const Component.element(
              tag: 'fieldset',
              attributes: {'disabled': ''},
              children: [
                Component.element(tag: 'legend', id: 'exempt'),
                Component.element(tag: 'div', id: 'inside'),
              ],
            ),
            SdkPrimitive(
              definition: toggleGroupPrimitive,
              options: ToggleGroupOptions(controller: c),
              builder: (instance) {
                final group = instance.parts.group.resolve(null);
                return SdkPortal(
                  container: '#inside',
                  child: SdkDomPart(
                    slot: 'group',
                    tag: 'section',
                    id: 'typed',
                    attributes: {
                      'role': 'group',
                      'aria-label': 'Format',
                      if (group.disabled) 'data-disabled': '',
                      'data-value': group.value.join(','),
                    },
                  ),
                );
              },
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final group = web.document.getElementById('typed')!;
      expect(group.hasAttribute('data-disabled'), true);
      expect(c.toggle('a'), false);
      web.document
          .getElementById('exempt')!
          .appendChild(web.document.getElementById('inside')!);
      await pumpEventQueue();
      expect(group.hasAttribute('data-disabled'), false);
      expect(c.toggle('a'), true);
      await pumpEventQueue();
      expect(group.getAttribute('data-value'), 'a');
    },
  );

  testClient('toggle icons keep a stable authored slot and follow direction', (
    tester,
  ) async {
    late PrimitiveContext<ToggleOptions, bool> owner;
    late void Function(void Function()) update;
    var mirror = true;
    tester.pumpComponent(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return SdkPrimitive(
            definition: togglePrimitive,
            options: const ToggleOptions(),
            builder: (instance) {
              owner = instance.context;
              return SdkDomPart(
                slot: 'root',
                tag: 'button',
                id: 'authored',
                attributes: const {'dir': 'rtl', 'aria-pressed': 'false'},
                children: [
                  SdkToggleIcon(
                    mirror: mirror,
                    child: const Component.text('Arrow'),
                  ),
                  const Component.text('Back'),
                ],
              );
            },
          );
        },
      ),
    );
    await pumpEventQueue();
    final button = web.document.getElementById('authored') as web.HTMLElement;
    final part = elements(owner, 'icon').single;
    expect(part.key, isNotEmpty);
    expect(part.el.getAttribute('data-slot'), 'toggle-icon');
    expect(part.el.getAttribute('aria-hidden'), 'true');
    expect(part.props['mirror'], true);
    expect(nativeAccessibleName(button), 'Back');
    String scale() =>
        web.window.getComputedStyle(part.el).getPropertyValue('scale');
    expect(scale(), '-1 1');
    button.setAttribute('dir', 'ltr');
    expect(scale(), 'none');
    button.setAttribute('dir', 'rtl');
    update(() => mirror = false);
    await pumpEventQueue();
    final updated = elements(owner, 'icon').single;
    expect(updated.key, part.key);
    expect(updated.el, part.el);
    expect(updated.props['mirror'], false);
    expect(part.el.hasAttribute('data-mirror'), false);
    expect(scale(), 'none');
  });

  testClient('toggle group icon markers last until the final icon unmounts', (
    tester,
  ) async {
    final controller = ToggleGroupController(const [
      ToggleItem('a', 'Align'),
      ToggleItem('b', 'Bold'),
    ]);
    late void Function(void Function()) update;
    int count = 3;
    tester.pumpComponent(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return SdkToggleGroup(
            id: 'format',
            controller: controller,
            builder: (item, _) => Component.fragment([
              Component.text(item.label),
              if (item.value == 'a' && count >= 2)
                const SdkToggleIcon(child: Component.text('One')),
              if (item.value == 'a' && count >= 3)
                const SdkToggleIcon(child: Component.text('Two')),
              if (item.value == 'b' && count >= 1)
                const SdkToggleIcon(child: Component.text('Three')),
            ]),
          );
        },
      ),
    );
    await pumpEventQueue();
    final a = web.document.getElementById('format-a')!;
    final b = web.document.getElementById('format-b')!;
    final icon = b.querySelector('[data-slot=toggle-icon]')!;
    a.appendChild(icon);
    await pumpEventQueue();
    expect(b.hasAttribute('data-has-icon'), false);
    expect(a.hasAttribute('data-has-icon'), true);
    b.appendChild(icon);
    await pumpEventQueue();
    expect(b.hasAttribute('data-has-icon'), true);
    for (final n in [3, 2, 1, 0]) {
      update(() => count = n);
      await pumpEventQueue();
      final group = web.document.getElementById('format')!;
      expect(group.querySelectorAll('[data-slot=toggle-icon]').length, n);
      expect(
        group.hasAttribute('data-has-icons'),
        n > 0,
        reason: 'group with $n icons',
      );
      expect(
        web.document.getElementById('format-a')!.hasAttribute('data-has-icon'),
        n >= 2,
        reason: 'first item with $n icons',
      );
      expect(
        web.document.getElementById('format-b')!.hasAttribute('data-has-icon'),
        n >= 1,
        reason: 'second item with $n icons',
      );
    }
  });

  testClient(
    'custom Toggle root supplies focus and follows its fieldset on controller writes',
    (tester) async {
      final c = ToggleController(), registry = ObservationRegistry();
      tester.pumpComponent(
        Component.element(
          tag: 'fieldset',
          id: 'toggles',
          attributes: const {'disabled': ''},
          children: [
            const Component.element(tag: 'legend', id: 'exempt'),
            SdkPrimitive(
              definition: togglePrimitive,
              observer: registry,
              observationLabel: 'Mute',
              options: ToggleOptions(controller: c),
              builder: (instance) {
                final root = instance.parts.root.resolve(null);
                return SdkDomPart(
                  slot: 'root',
                  tag: 'div',
                  id: 'mute',
                  attributes: {
                    'tabindex': '0',
                    'aria-disabled': '${root.disabled}',
                    'aria-pressed': '${root.pressed}',
                  },
                  events: {'click': (_) => root.press()},
                );
              },
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final mute = web.document.getElementById('mute') as web.HTMLElement;
      expect(mute.getAttribute('aria-disabled'), 'true');
      mute.click();
      expect(c.toggle(), false);
      expect(registry.snapshot().single.actions, isEmpty);
      c.focus();
      expect(web.document.activeElement, mute);
      web.document.getElementById('exempt')!.appendChild(mute);
      await pumpEventQueue();
      expect(mute.getAttribute('aria-disabled'), 'false');
      expect(c.toggle(), true);
      await pumpEventQueue();
      expect(mute.getAttribute('aria-pressed'), 'true');
    },
  );

  testClient(
    'Collapsible focus finds the current portalled trigger and respects an authored callback',
    (tester) async {
      final controller = CollapsibleController();
      final explicit = <bool>[];
      bool custom = false, mounted = true;
      late void Function(void Function()) update;
      late CollapsibleApi api;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return Component.element(
              tag: 'main',
              children: [
                const Component.element(tag: 'button', id: 'outside'),
                const Component.element(tag: 'div', id: 'focus-portal'),
                if (mounted)
                  SdkPrimitive(
                    definition: collapsiblePrimitive,
                    options: CollapsibleOptions(
                      controller: controller,
                      onFocus: custom ? () => explicit.add(true) : null,
                    ),
                    builder: (instance) {
                      api = instance.api;
                      return SdkPortal(
                        container: '#focus-portal',
                        child: const SdkDomPart(
                          slot: 'trigger',
                          tag: 'button',
                          id: 'remote-trigger',
                        ),
                      );
                    },
                  ),
              ],
            );
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement node(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      node('outside').focus();
      controller.focus();
      expect(web.document.activeElement, node('remote-trigger'));
      update(() => custom = true);
      await pumpEventQueue();
      node('outside').focus();
      controller.focus();
      expect(explicit, [true]);
      expect(web.document.activeElement, node('outside'));
      update(() => mounted = false);
      await pumpEventQueue();
      node('outside').focus();
      api.focus();
      controller.focus();
      expect(explicit, [true]);
      expect(web.document.activeElement, node('outside'));
    },
  );

  testClient(
    'custom Collapsible slots inherit the rendered fieldset and still reveal a match',
    (tester) async {
      final controller = CollapsibleController(),
          registry = ObservationRegistry();
      final changes = <CollapsibleChange>[];
      tester.pumpComponent(
        Component.element(
          tag: 'main',
          children: [
            const Component.element(
              tag: 'fieldset',
              id: 'group',
              attributes: {'disabled': ''},
              children: [
                Component.element(tag: 'legend', id: 'legend'),
                Component.element(tag: 'div', id: 'destination'),
              ],
            ),
            SdkPrimitive(
              definition: collapsiblePrimitive,
              observer: registry,
              observationLabel: 'Details',
              options: CollapsibleOptions(
                controller: controller,
                onChange: changes.add,
              ),
              builder: (instance) {
                final root = instance.parts.root.resolve(null);
                final trigger = instance.parts.trigger.resolve(null);
                final panel = instance.parts.panel.resolve(
                  const CollapsiblePanelProps(hiddenUntilFound: true),
                );
                return SdkPortal(
                  container: '#destination',
                  child: SdkDomPart(
                    slot: 'root',
                    tag: 'section',
                    id: 'root',
                    attributes: {'aria-disabled': '${root.disabled}'},
                    children: [
                      SdkDomPart(
                        slot: 'trigger',
                        tag: 'div',
                        id: 'press',
                        attributes: {
                          'role': 'button',
                          'aria-disabled': '${trigger.disabled}',
                        },
                        events: {'click': (event) => trigger.press(event)},
                      ),
                      SdkDomPart(
                        slot: 'panel',
                        tag: 'div',
                        id: 'panel',
                        attributes: {
                          'aria-disabled': '${panel.disabled}',
                          'data-opening': panel.opening.name,
                          if (!panel.open) 'hidden': 'until-found',
                        },
                        events: {'beforematch': (event) => panel.reveal(event)},
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      );
      await pumpEventQueue();
      web.HTMLElement node(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      for (final id in ['press', 'root', 'panel']) {
        expect(node(id).getAttribute('aria-disabled'), 'true');
      }
      node('press').click();
      expect(changes, isEmpty);
      expect(registry.snapshot().single.actions, isNot(contains('setOpen')));
      final event = web.Event('beforematch');
      node('panel').dispatchEvent(event);
      await pumpEventQueue();
      expect(controller.isOpen, true);
      expect(changes.single.event, event);
      expect(changes.single.reason, DisclosureReason.findInPage);
      expect(node('panel').getAttribute('data-opening'), 'instant');
      expect(controller.close(), true);
      expect(controller.open(), true);
      node('legend').appendChild(node('destination'));
      await pumpEventQueue();
      expect(node('press').getAttribute('aria-disabled'), 'false');
      expect(registry.snapshot().single.actions, contains('setOpen'));
      node('press').click();
      expect(controller.isOpen, false);
      expect(changes.last.reason, DisclosureReason.triggerPress);
    },
  );

  testClient(
    'nested authored parts with the same slot retain their own elements and keys',
    (tester) async {
      late PrimitiveContext<AccordionOptions, List<String>> owner;
      tester.pumpComponent(
        SdkPrimitive(
          definition: accordionPrimitive,
          options: const AccordionOptions.declarative(),
          builder: (instance) {
            owner = instance.context;
            return SdkPrimitivePart(
              slot: 'item',
              properties: const {'value': 'outer'},
              builder: (_) => Component.element(
                tag: 'section',
                id: 'outer',
                children: [
                  SdkPrimitivePart(
                    slot: 'item',
                    properties: const {'value': 'inner'},
                    builder: (_) => SdkPrimitivePart(
                      slot: 'item',
                      properties: const {'value': 'shared'},
                      builder: (_) => const SdkDomPart(
                        slot: 'item',
                        tag: 'section',
                        id: 'inner',
                      ),
                    ),
                  ),
                  const Component.element(tag: 'div', id: 'nested-destination'),
                  SdkPrimitivePart(
                    slot: 'item',
                    properties: const {'value': 'remote'},
                    builder: (_) => const SdkPortal(
                      container: '#nested-destination',
                      child: Component.element(
                        tag: 'article',
                        id: 'remote-element',
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
      await pumpEventQueue();
      expect(elements(owner, 'item').map((part) => (part.key, part.el.id)), [
        ('outer', 'outer'),
        ('inner', 'inner'),
        ('shared', 'inner'),
        ('remote', 'remote-element'),
      ]);
    },
  );

  testClient(
    'custom Accordion actions resolve live visible trigger labels and availability',
    (tester) async {
      final registry = ObservationRegistry();
      final sections = AccordionController([
        'a',
        'b',
        'c',
        'd',
        'unmounted',
      ], multiple: true);
      tester.pumpComponent(
        SdkPrimitive(
          definition: accordionPrimitive,
          options: AccordionOptions(controller: sections),
          observer: registry,
          observationLabel: 'Help',
          builder: (_) => Component.element(
            tag: 'section',
            id: 'help-root',
            children: [
              for (final (key, name) in [
                ('a', 'Billing'),
                ('b', 'Help desk'),
                ('c', 'Returns'),
                ('d', 'Private'),
              ])
                SdkPrimitivePart(
                  slot: 'trigger',
                  properties: {'value': key, 'disabled': key == 'c'},
                  builder: (_) => SdkDomPart(
                    slot: 'trigger',
                    tag: 'button',
                    id: 'press-$key',
                    attributes: {if (key == 'd') 'data-agent-secret': ''},
                    children: [Component.text(name)],
                  ),
                ),
            ],
          ),
        ),
      );
      await pumpEventQueue();
      web.Element node(String id) => web.document.getElementById(id)!;
      final b = node('press-b');
      node('help-root').insertBefore(b, node('press-a'));
      final items = registry.query(within: 'Help').single.items;
      expect(items.map((item) => item.label), [
        'Help desk',
        'Billing',
        'Returns',
      ]);
      expect(items.last.disabled, true);
      Future<AgentStatus> act(String method, List<Object?> args) async =>
          (await registry.act([AgentStep('Help', method, args)])).status;
      expect(await act('open', ['Returns']), AgentStatus.refused);
      expect(await act('open', ['unmounted']), AgentStatus.refused);
      b.setAttribute('aria-label', 'Billing');
      expect(await act('open', ['Billing']), AgentStatus.refused);
      b.setAttribute('hidden', '');
      expect(await act('open', ['Billing']), AgentStatus.completed);
      expect(sections.value, ['a']);
      b.removeAttribute('hidden');
      b.setAttribute('aria-label', 'Support');
      expect(await act('openAll', []), AgentStatus.completed);
      expect(sections.value, ['a', 'b']);
    },
  );

  testClient(
    'custom Accordion follows the fieldsets around its portalled root',
    (tester) async {
      final sections = AccordionController(['a'], multiple: true);
      late AccordionParts parts;
      Component tag(String name, String id, List<Component> children) =>
          Component.element(tag: name, id: id, children: children);
      tester.pumpComponent(
        tag('main', 'form-layout', [
          tag('fieldset', 'outer-set', [
            tag('legend', 'outer-legend', []),
            tag('fieldset', 'inner-set', [
              tag('legend', 'first-legend', []),
              tag('legend', 'second-legend', [tag('div', 'destination', [])]),
            ]),
          ]),
          SdkPrimitive(
            definition: accordionPrimitive,
            options: AccordionOptions(controller: sections),
            builder: (instance) {
              parts = instance.parts;
              final trigger = parts.trigger.resolve(
                const AccordionTriggerProps('a'),
              );
              return tag('aside', 'host', [
                SdkPortal(
                  container: '#destination',
                  child: SdkDomPart(
                    slot: 'root',
                    tag: 'section',
                    attributes: {
                      'aria-disabled': '${parts.root.resolve(null).disabled}',
                    },
                    children: [
                      SdkDomPart(
                        slot: 'trigger',
                        tag: 'div',
                        id: 'authored-press',
                        attributes: {
                          'role': 'button',
                          'aria-disabled': '${trigger.disabled}',
                        },
                        events: {'click': (event) => trigger.press(event)},
                      ),
                    ],
                  ),
                ),
              ]);
            },
          ),
        ]),
      );
      await pumpEventQueue();
      web.HTMLElement node(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final press = node('authored-press');
      node('inner-set').setAttribute('disabled', '');
      await pumpEventQueue();
      expect(press.getAttribute('aria-disabled'), 'true');
      expect(press.parentElement!.getAttribute('aria-disabled'), 'true');
      expect(parts.item.resolve('a').disabled, true);
      expect(parts.header.resolve('a').disabled, true);
      final panel = parts.panel.resolve(const AccordionPanelProps('a'));
      expect(panel.disabled, true);
      press.click();
      expect(sections.value, isEmpty);
      expect(sections.openAll(), false);
      expect(panel.reveal(), true);
      expect(sections.closeAll(), false);
      node('inner-set')
          .insertBefore(node('second-legend'), node('first-legend'));
      await pumpEventQueue();
      expect(press.getAttribute('aria-disabled'), 'false');
      press.click();
      expect(sections.value, isEmpty);
      node('outer-set').setAttribute('disabled', '');
      await pumpEventQueue();
      expect(sections.openAll(), false);
      node('outer-legend').appendChild(node('inner-set'));
      await pumpEventQueue();
      expect(sections.openAll(), true);
      node('inner-set').appendChild(node('destination'));
      await pumpEventQueue();
      expect(sections.closeAll(), false);
      node('inner-set').removeAttribute('disabled');
      await pumpEventQueue();
      expect(sections.closeAll(), true);
    },
  );

  testClient(
    'custom item indexes and bulk opening follow DOM moves across portals',
    (tester) async {
      final controller = AccordionController(['unmounted'], multiple: true);
      tester.pumpComponent(
        Component.element(
          tag: 'main',
          id: 'list',
          children: [
            const Component.element(tag: 'div', id: 'portal'),
            SdkPrimitive(
              definition: accordionPrimitive,
              options: AccordionOptions(controller: controller),
              builder: (instance) {
                Component row(String key) => SdkPrimitivePart(
                  slot: 'item',
                  properties: {'value': key, 'disabled': key == 'locked'},
                  builder: (_) => SdkDomPart(
                    slot: 'item',
                    tag: 'section',
                    id: 'row-$key',
                    attributes: {
                      'data-index': '${instance.parts.item.resolve(key).index}',
                    },
                  ),
                );
                return Component.element(
                  tag: 'div',
                  id: 'local',
                  children: [
                    row('a'),
                    row('locked'),
                    row('b'),
                    SdkPortal(container: '#portal', child: row('ported')),
                    const SdkDomPart(
                      slot: 'item',
                      tag: 'div',
                      attributes: {'value': 'unregistered'},
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      );
      await pumpEventQueue();
      web.Element node(String id) => web.document.getElementById(id)!;
      String? index(String key) => node('row-$key').getAttribute('data-index');
      expect(index('ported'), '0');
      expect(index('b'), '3');
      controller.open('a');
      node('local').insertBefore(node('row-b'), node('row-a'));
      node('list').appendChild(node('portal'));
      await pumpEventQueue();
      expect(index('b'), '0');
      expect(index('a'), '1');
      expect(index('ported'), '3');
      expect(controller.openAll(), true);
      expect(controller.value, ['a', 'b', 'ported', 'unmounted']);
    },
  );

  testClient(
    'authored accordion focuses connected triggers in document order',
    (tester) async {
      final initial = AccordionController(['absent', 'a', 'b']);
      final replacement = AccordionController(['a', 'b']);
      var controller = initial;
      var visible = true;
      late void Function(void Function()) update;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return Component.element(
              tag: 'main',
              children: [
                const Component.element(tag: 'button', id: 'outside'),
                if (visible)
                  SdkPrimitive(
                    definition: accordionPrimitive,
                    options: AccordionOptions(controller: controller),
                    builder: (_) => Component.element(
                      tag: 'section',
                      id: 'triggers',
                      children: [
                        for (final key in ['a', 'b'])
                          SdkDomPart(
                            slot: 'trigger',
                            tag: 'button',
                            id: key,
                            attributes: {'value': key},
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement node(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      initial.focus();
      expect(web.document.activeElement, node('a'));
      node('triggers').insertBefore(node('b'), node('a'));
      initial.focus();
      expect(web.document.activeElement, node('b'));
      initial.focus('a');
      expect(web.document.activeElement, node('a'));
      update(() => controller = replacement);
      await pumpEventQueue();
      node('outside').focus();
      initial.focus('a');
      expect(web.document.activeElement, node('outside'));
      replacement.focus('b');
      expect(web.document.activeElement, node('b'));
      update(() => visible = false);
      await pumpEventQueue();
      node('outside').focus();
      replacement.focus();
      expect(web.document.activeElement, node('outside'));
    },
  );

  testClient(
    'elements orders large collections of bound leaves after their containers move',
    (tester) async {
      late PrimitiveContext<AccordionOptions, List<String>> owner;
      tester.pumpComponent(
        SdkPrimitive(
          definition: accordionPrimitive,
          options: const AccordionOptions.declarative(),
          builder: (instance) {
            owner = instance.context;
            return Component.element(
              tag: 'main',
              id: 'groups',
              children: [
                for (var group = 0; group < 3; group++)
                  Component.element(
                    tag: 'section',
                    id: 'block-$group',
                    children: [
                      for (var row = 0; row < 12; row++)
                        SdkDomPart(
                          slot: 'item',
                          tag: 'div',
                          attributes: {'value': '$group-$row'},
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('groups')!;
      root.insertBefore(
        web.document.getElementById('block-2')!,
        root.firstElementChild,
      );
      expect(elements(owner, 'item').map((part) => part.key), [
        for (final group in [2, 0, 1])
          for (var row = 0; row < 12; row++) '$group-$row',
      ]);
    },
  );

  testClient(
    'elements returns live connected parts in DOM order within one primitive',
    (tester) async {
      late PrimitiveContext<AccordionOptions, List<String>> owner;
      late void Function(void Function()) update;
      var disabled = false, mounted = true;
      final options = const AccordionOptions.declarative();
      Component row(String key) => SdkPrimitivePart(
        slot: 'item',
        properties: {'value': key, 'disabled': disabled},
        builder: (_) => SdkDomPart(
          slot: 'item',
          tag: 'section',
          id: 'row-$key',
          children: [
            SdkDomPart(slot: 'trigger', tag: 'button', id: 'press-$key'),
          ],
        ),
      );
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return Component.element(
              tag: 'main',
              children: [
                const Component.element(tag: 'div', id: 'remote-rows'),
                if (mounted)
                  SdkPrimitive(
                    definition: accordionPrimitive,
                    options: options,
                    builder: (instance) {
                      owner = instance.context;
                      return Component.element(
                        tag: 'div',
                        id: 'rows',
                        children: [
                          row('a'),
                          row('b'),
                          SdkPrimitivePart(
                            slot: 'item',
                            properties: {
                              'value': 'ported',
                              'disabled': disabled,
                            },
                            builder: (_) => SdkPortal(
                              container: '#remote-rows',
                              child: const SdkDomPart(
                                slot: 'item',
                                tag: 'section',
                                id: 'row-ported',
                                children: [
                                  SdkDomPart(slot: 'trigger', tag: 'button'),
                                ],
                              ),
                            ),
                          ),
                          SdkPrimitive(
                            definition: accordionPrimitive,
                            options: options,
                            builder: (_) => row('nested'),
                          ),
                        ],
                      );
                    },
                  ),
              ],
            );
          },
        ),
      );
      await pumpEventQueue();
      List<String> keys(String slot) =>
          elements(owner, slot).map((part) => part.key).toList();
      expect(keys('item'), ['ported', 'a', 'b']);
      expect(keys('trigger'), ['ported', 'a', 'b']);
      expect(elements(owner, 'item').first.el.id, 'row-ported');
      expect(elements(owner, 'item').first.props['disabled'], false);
      update(() => disabled = true);
      await pumpEventQueue();
      expect(elements(owner, 'item').last.props['disabled'], true);
      final rows = web.document.getElementById('rows')!;
      final a = web.document.getElementById('row-a')!,
          b = web.document.getElementById('row-b')!;
      rows.insertBefore(b, a);
      expect(keys('item'), ['ported', 'b', 'a']);
      b.remove();
      try {
        expect(keys('trigger'), ['ported', 'a']);
      } finally {
        rows.insertBefore(b, a);
      }
      update(() => mounted = false);
      await pumpEventQueue();
      expect(keys('item'), isEmpty);
    },
  );

  testClient(
    'composed accordion items register inherited values across edits and removal',
    (tester) async {
      bool visible = true, disabled = true;
      String? value;
      late AccordionController controller;
      late void Function(void Function()) update;
      final heard = <bool>[];
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkPrimitive(
              definition: accordionPrimitive,
              options: const AccordionOptions.declarative(multiple: true),
              builder: (instance) {
                controller = instance.api.controller;
                return Component.fragment([
                  if (visible)
                    SdkPrimitivePart(
                      slot: 'item',
                      properties: {
                        if (value != null) 'value': value,
                        'disabled': disabled,
                        'onOpenChange': (AccordionChange<bool> e) =>
                            heard.add(e.value),
                      },
                      builder: (_) => SdkPrimitivePart(
                        slot: 'trigger',
                        builder: (props) {
                          final id = props['value'] as String;
                          final trigger = instance.parts.trigger.resolve(
                            AccordionTriggerProps(id),
                          );
                          return Component.element(
                            tag: 'button',
                            id: 'authored-trigger',
                            attributes: {
                              'data-value': id,
                              'aria-expanded': '${trigger.open}',
                            },
                            events: {'click': (e) => trigger.press(e)},
                            children: [Component.text('Details')],
                          );
                        },
                      ),
                    ),
                ]);
              },
            );
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement button() =>
          web.document.getElementById('authored-trigger') as web.HTMLElement;
      final generated = button().getAttribute('data-value')!;
      expect(generated, isNotEmpty);
      expect(controller.items, [generated]);
      button().click();
      expect(heard, isEmpty);
      update(() => disabled = false);
      await pumpEventQueue();
      expect(button().getAttribute('data-value'), generated);
      button().click();
      await pumpEventQueue();
      expect(controller.value, [generated]);
      expect(button().getAttribute('aria-expanded'), 'true');
      update(() => value = 'renamed');
      await pumpEventQueue();
      expect(controller.items, ['renamed']);
      expect(controller.openAll(), true);
      expect(heard, [true, true]);
      update(() => visible = false);
      await pumpEventQueue();
      expect(controller.items, isEmpty);
      expect(web.document.getElementById('authored-trigger'), isNull);
    },
  );
  testClient(
    'a tinted popover backdrop covers the viewport and accepts authored bounds',
    (tester) async {
      tester.pumpComponent(
        Component.element(
          tag: 'div',
          children: [
            const SdkDomPart(
              slot: 'tint-backdrop',
              tag: 'div',
              id: 'tint',
              attributes: {
                'popover': 'manual',
                'style': 'background: rgba(0,0,0,.3)',
              },
            ),
            const SdkDomPart(
              slot: 'backdrop',
              tag: 'div',
              id: 'second-tint',
              attributes: {'popover': 'manual'},
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final doc = web.document;
      final tint = doc.getElementById('tint') as web.HTMLElement;
      tint.showPopover();
      final viewport = doc.documentElement!;
      final rect = tint.getBoundingClientRect();
      expect(
        [rect.x, rect.y, rect.width, rect.height],
        [0, 0, viewport.clientWidth, viewport.clientHeight],
      );
      expect(
        web.window.getComputedStyle(tint).backgroundColor,
        'rgba(0, 0, 0, 0.3)',
      );
      expect(
        doc.head!.querySelectorAll('style[data-ui-sdk-backdrop-reset]').length,
        1,
      );
      final override = doc.createElement('style')
        ..textContent = '#tint { inset: 12px }';
      doc.head!.appendChild(override);
      try {
        final smaller = tint.getBoundingClientRect();
        expect(
          [smaller.x, smaller.y, smaller.width, smaller.height],
          [12, 12, viewport.clientWidth - 24, viewport.clientHeight - 24],
        );
      } finally {
        override.remove();
        tint.hidePopover();
      }
    },
  );

  testClient(
    'composed item parts inherit a map-backed key from the nearest item',
    (tester) async {
      final def = PrimitiveDefinition<int, int, int, int>(
        name: 'cards',
        schema: const PrimitiveSchema({}, {
          'item': {'value': SchemaField('key')},
          'label': {'value': SchemaField('string', from: 'item')},
        }),
        initial: (v) => v,
        api: (_) => 0,
        parts: (_, _) => 0,
      );
      final item = {'id': 42};
      final host = SdkPrimitive(
        definition: def,
        options: 0,
        builder: (_) => SdkPrimitivePart(
          slot: 'item',
          properties: {'value': item},
          builder: (own) {
            expect(own['value'], same(item));
            expect(own['id'], '42');
            return SdkPrimitivePart(
              slot: 'label',
              builder: (props) => Component.element(
                tag: 'span',
                id: 'item-key',
                children: [Component.text("${props['value']}")],
              ),
            );
          },
        ),
      );
      tester.pumpComponent(host);
      await pumpEventQueue();
      expect(web.document.getElementById('item-key')!.textContent, '42');
    },
  );

  testClient(
    'only the primitive that renders a root inherits its accessible name',
    (tester) async {
      final registry = ObservationRegistry();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkPrimitive(
            definition: togglePrimitive,
            options: const ToggleOptions(),
            builder: (_) => SdkPrimitive(
              definition: togglePrimitive,
              options: const ToggleOptions(),
              builder: (_) => const Component.element(
                tag: 'div',
                attributes: {'aria-label': 'Inner'},
              ),
            ),
          ),
        ),
      );
      await pumpEventQueue();
      expect(
        registry.snapshot().map((entry) => entry.label),
        unorderedEquals([null, 'Inner']),
      );
    },
  );

  testClient(
    'a wizard keeps its navigation name when its active step changes',
    (tester) async {
      final registry = ObservationRegistry();
      final wizard =
          PrimitiveDefinition<String, String, bool Function(String), int>(
            name: 'wizard',
            observedKey: 'value',
            initial: (initial) => initial,
            api: (context) =>
                (step) => context.change(step, 'step'),
            parts: (_, __) => 0,
            agentActions: (_, change) => {
              'setValue': (args) => change(args.single as String),
            },
          );
      tester.pumpComponent(
        SdkPrimitive(
          definition: wizard,
          options: 'source',
          observer: registry,
          builder: (instance) => Component.element(
            tag: 'div',
            children: [
              SdkPrimitivePart(
                slot: 'nav',
                builder: (_) => const Component.element(
                  tag: 'nav',
                  attributes: {'aria-label': 'Connection setup'},
                  children: [
                    Component.element(
                      tag: 'button',
                      id: 'step-source',
                      children: [Component.text('Source')],
                    ),
                    Component.element(
                      tag: 'button',
                      id: 'step-destination',
                      children: [Component.text('Destination')],
                    ),
                  ],
                ),
              ),
              for (final step in ['source', 'destination'])
                SdkDomPart(
                  slot: 'content',
                  tag: 'section',
                  attributes: {
                    'aria-labelledby': 'step-$step',
                    if (instance.context.state != step) 'hidden': '',
                  },
                ),
            ],
          ),
        ),
      );
      await pumpEventQueue();
      final ref = registry.query(within: 'Connection setup').single.ref;
      final result = await registry.act([
        AgentStep('Connection setup', 'setValue', ['destination']),
      ]);
      await pumpEventQueue();
      expect(result.status, AgentStatus.completed);
      expect(registry.query(within: 'Connection setup').single.ref, ref);
      expect(registry.query(within: 'Destination'), isEmpty);
      web.document
          .querySelector('nav')!
          .setAttribute('aria-label', 'Configure');
      expect(registry.query(within: 'Configure').single.ref, ref);
    },
  );

  testClient('a popup with an unnamed trigger can use its hidden panel name', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    tester.pumpComponent(
      SdkPrimitive(
        definition: togglePrimitive,
        options: const ToggleOptions(),
        observer: registry,
        builder: (_) => const Component.element(
          tag: 'div',
          children: [
            SdkDomPart(slot: 'trigger', tag: 'button'),
            SdkDomPart(
              slot: 'content',
              tag: 'section',
              id: 'panel',
              attributes: {'hidden': '', 'aria-label': 'Details'},
              children: [
                SdkDomPart(
                  slot: 'close',
                  tag: 'button',
                  attributes: {'aria-label': 'Dismiss'},
                ),
              ],
            ),
          ],
        ),
      ),
    );
    await pumpEventQueue();
    final ref = registry.query(within: 'Details').single.ref;
    final panel = web.document.getElementById('panel')!;
    panel.removeAttribute('hidden');
    expect(registry.query(within: 'Details').single.ref, ref);
    expect(registry.query(within: 'Dismiss'), isEmpty);
    panel.setAttribute('data-agent-secret', '');
    expect(registry.snapshot().single.label, isNull);
  });
  testClient(
    'separately composed slot props follow nearest groups and explicit overrides',
    (tester) async {
      final def = PrimitiveDefinition<int, int, int, int>(
        name: 'select',
        initial: (o) => o,
        api: (ctx) => 0,
        parts: (ctx, api) => 0,
      );
      SdkPrimitivePart part(String id, {bool override = false}) =>
          SdkPrimitivePart(
            slot: 'group',
            attributes: {'id': id},
            builder: (_) => SdkPrimitivePart(
              slot: 'group-label',
              properties: {if (override) 'group': 'override'},
              builder: (props) => Component.element(
                tag: 'span',
                id: id,
                children: [Component.text('${props['group']}')],
              ),
            ),
          );
      tester.pumpComponent(
        SdkPrimitive(
          definition: def,
          options: 0,
          builder: (_) => Component.element(
            tag: 'div',
            children: [part('a'), part('b', override: true)],
          ),
        ),
      );
      await pumpEventQueue();
      expect(web.document.getElementById('a')!.textContent, 'a');
      expect(web.document.getElementById('b')!.textContent, 'override');
    },
  );
  testClient(
    'a separately composed part reads the live scope and releases its DOM binding',
    (tester) async {
      int mounts = 0, releases = 0;
      final trigger = _Trigger((el) {
        mounts++;
        expect(el.getAttribute('data-slot'), 'trigger');
        return () {
          releases++;
        };
      });
      var hide = false;
      tester.pumpComponent(
        SdkPrimitive(
          definition: togglePrimitive,
          options: const ToggleOptions(),
          builder: (_) => hide ? const Component.element(tag: 'div') : trigger,
        ),
      );
      await pumpEventQueue();
      final button =
          web.document.getElementById('part') as web.HTMLButtonElement;
      expect(button.getAttribute('aria-pressed'), 'false');
      button.click();
      await pumpEventQueue();
      expect(button.getAttribute('aria-pressed'), 'true');
      expect(mounts, 1);
      hide = true;
      button.click();
      await pumpEventQueue();
      expect(releases, 1);
    },
  );

  testClient(
    'an agent leaves a display: contents component alone while its controls are inert',
    (tester) async {
      final registry = ObservationRegistry();
      final c = ToggleGroupController([], initial: ['a']);
      tester.pumpComponent(
        SdkPrimitive(
          definition: toggleGroupPrimitive,
          options: ToggleGroupOptions(controller: c),
          observer: registry,
          observationLabel: 'Format',
          builder: (_) => const SdkDomPart(
            slot: 'group',
            tag: 'div',
            attributes: {'style': 'display:contents'},
            children: [
              Component.element(
                tag: 'div',
                id: 'controls',
                attributes: {'inert': ''},
                children: [
                  SdkToggle(value: 'a', child: Component.text('Align')),
                  SdkToggle(value: 'b', child: Component.text('Bold')),
                ],
              ),
              // A child that isn't a part changes nothing.
              Component.element(
                tag: 'span',
                children: [Component.text('Beside')],
              ),
            ],
          ),
        ),
      );
      await pumpEventQueue();
      Future<AgentStatus> set() async => (await registry.act([
        AgentStep('Format', 'setValue', [
          ['b'],
        ]),
      ], allow: (_, _) => true)).status;
      expect(await set(), AgentStatus.covered);
      expect(c.value, ['a']);
      web.document.getElementById('controls')!.removeAttribute('inert');
      expect(await set(), AgentStatus.completed);
      expect(c.value, ['b']);
    },
  );

  testClient(
    'an agent leaves a display: contents slider alone while its controls are inert beside its value',
    (tester) async {
      final registry = ObservationRegistry();
      final c = SliderController(initial: [20]);
      tester.pumpComponent(
        SdkPrimitive(
          definition: sliderPrimitive,
          options: SdkSliderOptions(controller: c),
          observer: registry,
          observationLabel: 'Volume',
          builder: (_) => const SdkDomPart(
            slot: 'root',
            tag: 'div',
            attributes: {'style': 'display:contents'},
            children: [
              SdkDomPart(
                slot: 'value',
                tag: 'output',
                children: [Component.text('20')],
              ),
              Component.element(
                tag: 'div',
                id: 'controls',
                attributes: {'inert': ''},
                children: [
                  SdkDomPart(
                    slot: 'control',
                    tag: 'div',
                    children: [Component.text('Track')],
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      await pumpEventQueue();
      Future<AgentStatus> set() async => (await registry.act([
        AgentStep('Volume', 'setValue', [80]),
      ])).status;
      expect(await set(), AgentStatus.covered);
      expect(c.values, [20]);
      web.document.getElementById('controls')!.removeAttribute('inert');
      expect(await set(), AgentStatus.completed);
      expect(c.values, [80]);
    },
  );
}
