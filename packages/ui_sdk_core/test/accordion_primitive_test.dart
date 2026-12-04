import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'shared controllers honor mounted fieldsets and release them on replacement',
    () {
      final c = AccordionController(['a'], multiple: true);
      final first = accordionPrimitive.create(AccordionOptions(controller: c));
      final other = accordionPrimitive.create(AccordionOptions(controller: c));
      first.api.setFormDisabled(true);
      expect(first.api.openAll(), false);
      expect(other.api.openAll(), true);
      other.dispose();
      expect(c.closeAll(), false);
      final replacement = AccordionController(['b'], multiple: true);
      first.updateOptions(AccordionOptions(controller: replacement));
      expect(c.closeAll(), true);
      expect(replacement.openAll(), false);
      first.dispose();
      expect(replacement.openAll(), true);
    },
  );

  test(
    'primitive commands follow controller replacement, causes and disposal',
    () {
      final event = Object();
      final requests = <AccordionChange<List<String>>>[];
      final initial = AccordionController(
        ['a', 'b'],
        multiple: true,
        onChange: requests.add,
      );
      final instance = accordionPrimitive.create(
        AccordionOptions(controller: initial),
      );
      final api = instance.api;
      expect(
        api.open('b', reason: AccordionReason.findInPage, event: event),
        true,
      );
      expect(requests.single.reason, AccordionReason.findInPage);
      expect(requests.single.event, same(event));
      expect(api.isOpen('b'), true);
      expect(api.openAll(), true);
      expect(api.value, ['b', 'a']);
      expect(api.toggle('a'), true);
      expect(api.close('b'), true);
      expect(api.setValue(['b', 'a']), true);
      expect(api.closeAll(), true);
      final focus = <String>[];
      final next = AccordionController([
        'x',
      ], onChange: (change) => change.cancel());
      next.addFocusHandler(focus.add);
      instance.updateOptions(AccordionOptions(controller: next));
      expect(api.open('x'), false);
      expect(api.value, isEmpty);
      api.focus();
      expect(focus, ['x']);
      instance.dispose();
      next.syncValue(['x']);
      api.focus('x');
      expect(focus, ['x']);
      expect(api.close('x'), false);
      expect(api.isOpen('x'), false);
      expect(next.isOpen('x'), true);
    },
  );

  test(
    'declarative items mount in order, change their callbacks, and detach independently',
    () async {
      final log = <String>[];
      final instance = accordionPrimitive.create(
        AccordionOptions.declarative(
          defaultValue: const ['b'],
          multiple: true,
          onValueChange: (change) => log.add('group:${change.value.join()}'),
        ),
      );
      final api = instance.api;
      final controller = api.controller;
      final parts = instance.parts;
      final a = api.registerItem(
        AccordionItemProps(
          'a',
          onOpenChange: (change) {
            log.add('veto');
            change.cancel();
          },
        ),
      );
      final b = api.registerItem(const AccordionItemProps('b', disabled: true));
      expect(controller.items, ['a', 'b']);
      expect(parts.item.resolve('b'), (open: true, index: 1, disabled: true));
      expect(controller.openAll(), isFalse);
      expect(log, ['veto']);
      a.update(
        AccordionItemProps(
          'a',
          onOpenChange: (change) => log.add('a:${change.value}'),
          onOpenChangeComplete: (open) => log.add('settled:$open'),
        ),
      );
      expect(controller.openAll(), true);
      api.settled('a', true);
      expect(log, ['veto', 'a:true', 'group:ba', 'settled:true']);
      final replacement = api.registerItem(const AccordionItemProps('b'));
      b();
      expect(parts.item.resolve('b').disabled, false);
      expect(controller.closeAll(), true);
      expect(controller.value, isEmpty);
      replacement();
      expect(parts.header.resolve('b').index, -1);
      expect(controller.items, ['a']);
      a();
      expect(controller.items, isEmpty);
      instance.dispose();
      expect(controller.open('a'), false);
      await Future<void>.delayed(Duration.zero);
    },
  );

  test(
    'controlled declarative values can precede their mount and honor a synchronous veto',
    () {
      late final PrimitiveInstance<
        AccordionOptions,
        List<String>,
        AccordionApi,
        AccordionParts
      >
      instance;
      bool veto = true;
      AccordionOptions options(List<String> value) =>
          AccordionOptions.declarative(
            value: value,
            multiple: true,
            onValueChange: (change) {
              instance.updateOptions(options(change.value));
              if (veto) change.cancel();
            },
          );
      instance = accordionPrimitive.create(options(['a']));
      final api = instance.api;
      final controller = api.controller;
      final binding = api.registerItem(const AccordionItemProps('b'));
      expect(controller.open('b'), false);
      expect(controller.value, ['a']);
      veto = false;
      expect(controller.open('b', reason: AccordionReason.findInPage), true);
      expect(instance.context.state, ['a', 'b']);
      expect(controller.opening('b'), PanelOpening.instant);
      final external = AccordionController(['z']);
      instance.updateOptions(AccordionOptions(controller: external));
      expect(controller.open('old'), false);
      expect(external.items, ['z', 'b']);
      expect(api.controller, same(external));
      binding.update(const AccordionItemProps('b', disabled: true));
      expect(external.isDisabled('b'), true);
      instance.dispose();
      binding();
      expect(external.items, ['z']);
    },
  );

  test(
    'keyed slots share selection and retain only mounted exiting panels',
    () {
      final settled = <String>[];
      final controller = AccordionController(
        ['a', 'b', 'c'],
        initial: ['a'],
        disabledItems: {'c'},
        collapsible: false,
      );
      final instance = accordionPrimitive.create(
        AccordionOptions(
          controller: controller,
          hiddenUntilFound: true,
          onItemChangeComplete: (key, open) => settled.add('$key:$open'),
        ),
      );
      addTearDown(instance.dispose);
      final parts = instance.parts;
      AccordionTrigger trigger(String key) =>
          parts.trigger.resolve(AccordionTriggerProps(key));
      AccordionPanel panel(String key) => parts.panel.resolve(
        AccordionPanelProps(key, hiddenUntilFound: false),
      );
      expect(parts.root.resolve(null).value, ['a']);
      expect(parts.item.resolve('c'), (open: false, disabled: true, index: 2));
      expect(parts.header.resolve('c'), parts.item.resolve('c'));
      expect(trigger('a').locked, true);
      expect(trigger('a').press(), false);
      expect(trigger('c').press(), false);
      expect(panel('b').present, false);
      expect(
        parts.panel.resolve(const AccordionPanelProps('b')).findable,
        true,
      );
      final detachA = instance.api.registerPanel('a');
      final detachB = instance.api.registerPanel('b');
      expect(trigger('a').panelPresent, true);
      expect(trigger('b').press(), true);
      expect(panel('a').exiting, true);
      expect(panel('a').present, true);
      expect(panel('b').opening, PanelOpening.animate);
      expect(panel('a').reveal(), true);
      expect(panel('a').exiting, false);
      expect(panel('a').opening, PanelOpening.instant);
      instance.api.settled('a', false);
      instance.api.settled('a', true);
      instance.api.exited('b');
      expect(panel('b').present, false);
      expect(trigger('b').panelPresent, true);
      detachB();
      detachB();
      expect(trigger('b').panelPresent, false);
      instance.api.settled('b', false);
      expect(settled, ['a:true', 'b:false']);
      detachA();
    },
  );

  test(
    'a controlled request waits for the owner and controller replacement detaches',
    () {
      bool veto = true;
      final old = AccordionController(
        ['a'],
        controlled: true,
        onChange: (change) {
          if (veto) change.cancel();
        },
      );
      final instance = accordionPrimitive.create(
        AccordionOptions(controller: old),
      );
      final trigger = instance.parts.trigger.resolve(
        const AccordionTriggerProps('a'),
      );
      expect(trigger.press(), false);
      veto = false;
      expect(trigger.press(), true);
      expect(instance.context.state, isEmpty);
      old.syncValue(['a']);
      expect(instance.context.state, ['a']);
      final next = AccordionController(['a', 'b']);
      instance.updateOptions(
        AccordionOptions(controller: next, disabled: true),
      );
      expect(instance.parts.root.resolve(null).disabled, true);
      expect(old.hasListeners, false);
      expect(trigger.press(), false);
      final panel = instance.parts.panel.resolve(
        const AccordionPanelProps('b'),
      );
      expect(panel.reveal(), true);
      expect(instance.context.state, ['b']);
      instance.dispose();
      expect(next.hasListeners, false);
      next.close('b');
      expect(panel.reveal(), false);
    },
  );

  test(
    'observed custom items accept names and preserve disabled selections',
    () async {
      final registry = ObservationRegistry();
      final controller = AccordionController(
        ['a', 'b'],
        initial: ['b'],
        multiple: true,
        disabledItems: {'b'},
      );
      final instance = accordionPrimitive.create(
        AccordionOptions(
          controller: controller,
          choices: () => [
            AgentItem('a', 'Billing'),
            AgentItem('b', 'Staff', disabled: true),
          ],
        ),
        observer: registry,
        label: 'Help',
      );
      addTearDown(instance.dispose);
      Future<AgentStatus> set(List<String> values) async =>
          (await registry.act([
            AgentStep('Help', 'setValue', [values]),
          ])).status;
      expect(await set(['Billing']), AgentStatus.refused);
      expect(await set(['Staff', 'Billing']), AgentStatus.completed);
      expect(controller.value, ['b', 'a']);
      expect(
        (await registry.act([AgentStep('Help', 'closeAll')])).status,
        AgentStatus.completed,
      );
      expect(controller.value, ['b']);
    },
  );
}
