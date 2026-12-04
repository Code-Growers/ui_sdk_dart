import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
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
