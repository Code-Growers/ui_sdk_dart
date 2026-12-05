import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream accordion.test.ts cases. DOM attributes map to
/// the primitive's part states; the renderers translate those to ARIA.
typedef _Accordion =
    PrimitiveInstance<
      AccordionOptions,
      List<String>,
      AccordionApi,
      AccordionParts
    >;

_Accordion _create(AccordionOptions options) {
  final instance = accordionPrimitive.create(options);
  addTearDown(instance.dispose);
  return instance;
}

void main() {
  group('values', () {
    test('single mode keeps one item open', () {
      final instance = _create(
        const AccordionOptions.declarative(defaultValue: ['a']),
      );
      instance.api.registerItem(const AccordionItemProps('b'));
      instance.api.open('b');
      expect(instance.api.value, ['b']);
      instance.api.close('b');
      expect(instance.api.value, isEmpty);
    });

    test('multiple mode adds and removes items in order', () {
      final instance = _create(
        const AccordionOptions.declarative(defaultValue: ['a'], multiple: true),
      );
      instance.api.open('b');
      expect(instance.api.value, ['a', 'b']);
      instance.api.open('a');
      expect(instance.api.value, ['a', 'b']);
      instance.api.close('a');
      expect(instance.api.value, ['b']);
    });
  });

  group('rendering', () {
    test('open items render expanded, others collapsed and hidden', () {
      final instance = _create(
        const AccordionOptions.declarative(defaultValue: ['a']),
      );
      final parts = instance.parts;
      expect(
        parts.trigger.resolve(const AccordionTriggerProps('a')).open,
        true,
      );
      expect(
        parts.trigger.resolve(const AccordionTriggerProps('b')).open,
        false,
      );
      expect(
        parts.panel.resolve(const AccordionPanelProps('a')).present,
        isTrue,
      );
      expect(
        parts.panel.resolve(const AccordionPanelProps('b')).present,
        isFalse,
      );
    });

    test('closed panels kept mounted are hidden, or hidden until found', () {
      final kept = _create(
        const AccordionOptions.declarative(keepMounted: true),
      );
      final keptPanel = kept.parts.panel.resolve(
        const AccordionPanelProps('a'),
      );
      expect(
        (keptPanel.present, keptPanel.open, keptPanel.findable),
        (true, false, false),
      );
      final findable = _create(
        const AccordionOptions.declarative(hiddenUntilFound: true),
      );
      final found = findable.parts.panel.resolve(
        const AccordionPanelProps('a'),
      );
      expect((found.present, found.findable), (true, true));
      final panel = _create(const AccordionOptions.declarative());
      final own = panel.parts.panel.resolve(
        const AccordionPanelProps('a', hiddenUntilFound: true),
      );
      expect((own.present, own.findable), (true, true));
    });

    test('a disabled item disables its trigger, header and panel', () {
      final instance = _create(const AccordionOptions.declarative());
      instance.api.registerItem(const AccordionItemProps('a', disabled: true));
      final parts = instance.parts;
      expect(
        parts.trigger.resolve(const AccordionTriggerProps('a')).disabled,
        isTrue,
      );
      expect(parts.header.resolve('a').disabled, isTrue);
      final panel = parts.panel.resolve(const AccordionPanelProps('a'));
      expect((panel.open, panel.disabled), (false, true));
    });

    test('changing an option renders the parts again', () {
      final instance = _create(const AccordionOptions.declarative());
      var renders = 0;
      instance.context.addListener(() => renders++);
      instance.updateOptions(
        const AccordionOptions.declarative(disabled: true),
      );
      expect(renders, greaterThan(0));
      expect(instance.parts.root.resolve(null).disabled, isTrue);
      expect(
        instance.parts.trigger
            .resolve(const AccordionTriggerProps('a'))
            .disabled,
        isTrue,
      );
    });
  });

  group('opening and closing', () {
    test('toggling reports the new value and a reason', () {
      final changes = <AccordionChange<List<String>>>[];
      final instance = _create(
        AccordionOptions.declarative(
          defaultValue: const ['a'],
          onValueChange: changes.add,
        ),
      );
      instance.api.toggle('b', reason: AccordionReason.triggerPress);
      expect(changes.single.value, ['b']);
      expect(changes.single.reason, AccordionReason.triggerPress);
      expect(instance.api.value, ['b']);
      instance.api.toggle('b');
      expect(instance.api.value, isEmpty);
    });

    test('multiple keeps every open item', () {
      final instance = _create(
        const AccordionOptions.declarative(defaultValue: ['a'], multiple: true),
      );
      instance.api.open('b');
      expect(instance.api.value, ['a', 'b']);
      instance.api.close('a');
      expect(instance.api.value, ['b']);
    });

    test('without collapsible, the open item stays open and says so', () {
      final instance = _create(
        const AccordionOptions.declarative(
          defaultValue: ['a'],
          collapsible: false,
        ),
      );
      AccordionTrigger trigger(String key) =>
          instance.parts.trigger.resolve(AccordionTriggerProps(key));
      expect(trigger('a').locked, isTrue);
      expect(instance.api.close('a'), isFalse);
      expect(instance.api.value, ['a']);
      instance.api.open('b');
      expect(instance.api.value, ['b']);
      expect(trigger('a').locked, isFalse);
    });

    test('a canceled change keeps the value', () {
      final instance = _create(
        AccordionOptions.declarative(
          defaultValue: const ['a'],
          onValueChange: (change) => change.cancel(),
        ),
      );
      instance.api.open('b');
      expect(instance.api.value, ['a']);
    });

    test('an item hears about its change first, and can cancel it', () {
      final groupChanges = <Object>[];
      final itemChanges = <AccordionChange<bool>>[];
      final instance = _create(
        AccordionOptions.declarative(onValueChange: groupChanges.add),
      );
      instance.api.registerItem(
        AccordionItemProps(
          'a',
          onOpenChange: (change) {
            itemChanges.add(change);
            change.cancel();
          },
        ),
      );
      instance.api.open('a', reason: AccordionReason.triggerPress);
      expect(itemChanges.single.value, isTrue);
      expect(itemChanges.single.reason, AccordionReason.triggerPress);
      expect(groupChanges, isEmpty);
      expect(instance.api.value, isEmpty);
    });

    test('a controlled accordion waits for its new value', () {
      final changes = <List<String>>[];
      void onValueChange(AccordionChange<List<String>> change) =>
          changes.add(change.value);
      final instance = _create(
        AccordionOptions.declarative(
          value: const ['a'],
          onValueChange: onValueChange,
        ),
      );
      instance.api.open('b');
      expect(changes, [
        ['b'],
      ]);
      expect(instance.api.value, ['a']);
      instance.updateOptions(
        AccordionOptions.declarative(
          value: const ['b'],
          onValueChange: onValueChange,
        ),
      );
      expect(instance.api.value, ['b']);
    });

    test(
      'only the item find in page opened shows at once, not one a controlled value opens later',
      () {
        void onValueChange(AccordionChange<List<String>> _) {}
        AccordionOptions options(List<String> value) =>
            AccordionOptions.declarative(
              value: value,
              multiple: true,
              hiddenUntilFound: true,
              onValueChange: onValueChange,
            );
        final instance = _create(options(const []));
        instance.api.open('a', reason: AccordionReason.findInPage);
        instance.updateOptions(options(const ['a']));
        instance.updateOptions(options(const ['a', 'b']));
        expect(instance.api.controller.opening('a'), PanelOpening.instant);
        expect(instance.api.controller.opening('b'), PanelOpening.animate);
      },
    );

    test(
      "a canceled find in page doesn't stop the next opening from animating",
      () {
        void onValueChange(AccordionChange<List<String>> change) {
          if (change.reason == AccordionReason.findInPage) change.cancel();
        }

        AccordionOptions options(List<String> value) =>
            AccordionOptions.declarative(
              value: value,
              hiddenUntilFound: true,
              onValueChange: onValueChange,
            );
        final instance = _create(options(const []));
        instance.api.open('a', reason: AccordionReason.findInPage);
        instance.updateOptions(options(const ['a']));
        expect(instance.api.controller.opening('a'), PanelOpening.animate);
      },
    );

    test(
      "a find in page a controlled parent ignores doesn't make its own opening later show at once",
      () async {
        var calls = 0;
        void onValueChange(AccordionChange<List<String>> _) => calls++;
        AccordionOptions options(List<String> value) =>
            AccordionOptions.declarative(
              value: value,
              hiddenUntilFound: true,
              onValueChange: onValueChange,
            );
        final instance = _create(options(const []));
        instance.api.open('a', reason: AccordionReason.findInPage);
        expect(calls, 1);
        // Upstream advances fake timers by 500 ms; the request window is a
        // real stopwatch of 100 ms here.
        await Future<void>.delayed(const Duration(milliseconds: 150));
        instance.updateOptions(options(const ['a']));
        expect(instance.api.controller.opening('a'), PanelOpening.animate);
      },
    );

    test(
      "a controlled value passed as a new array each time doesn't render again",
      () {
        final instance = _create(
          AccordionOptions.declarative(value: List.of(const ['a'])),
        );
        instance.updateOptions(
          AccordionOptions.declarative(value: List.of(const ['a'])),
        );
        var notified = 0;
        instance.context.addListener(() => notified++);
        instance.updateOptions(
          AccordionOptions.declarative(value: List.of(const ['a'])),
        );
        expect(notified, 0);
      },
    );

    test('setting the value in single mode keeps the first item', () {
      final instance = _create(const AccordionOptions.declarative());
      instance.api.setValue(['a', 'b']);
      expect(instance.api.value, ['a']);
    });

    test('a controller drives the accordion from anywhere', () {
      final controller = AccordionController(['a', 'b', 'c'], multiple: true);
      final instance = _create(AccordionOptions(controller: controller));
      instance.updateOptions(AccordionOptions(controller: controller));
      controller.open('a');
      controller.toggle('b');
      expect(controller.value, ['a', 'b']);
      controller.close('a');
      controller.setValue(['c']);
      expect(instance.api.value, ['c']);
    });
  });

  group('items', () {
    test("an item's index follows the order items register in", () async {
      final instance = _create(const AccordionOptions.declarative());
      final a = instance.api.registerItem(const AccordionItemProps('a'));
      instance.api.registerItem(const AccordionItemProps('b'));
      await Future<void>.value();
      AccordionTrigger trigger(String key) =>
          instance.parts.trigger.resolve(AccordionTriggerProps(key));
      expect(trigger('b').index, 1);
      a();
      await Future<void>.value();
      expect(trigger('b').index, 0);
      expect(trigger('a').index, -1);
    });

    test('closing one item to open another tells both items', () {
      final calls = <String>[];
      final instance = _create(
        const AccordionOptions.declarative(defaultValue: ['a']),
      );
      for (final value in ['a', 'b']) {
        instance.api.registerItem(
          AccordionItemProps(
            value,
            onOpenChange: (change) => calls.add('$value:${change.value}'),
          ),
        );
      }
      instance.api.open('b');
      expect(calls..sort(), ['a:false', 'b:true']);
    });

    test('an item that refuses to close keeps the others closed too', () {
      final instance = _create(
        const AccordionOptions.declarative(defaultValue: ['a']),
      );
      instance.api.registerItem(
        AccordionItemProps(
          'a',
          onOpenChange: (change) {
            if (!change.value) change.cancel();
          },
        ),
      );
      expect(instance.api.open('b'), isFalse);
      expect(instance.api.value, ['a']);
    });

    test('openAll opens every enabled item, and closeAll closes them', () {
      final instance = _create(
        const AccordionOptions.declarative(multiple: true),
      );
      instance.api.registerItem(const AccordionItemProps('a'));
      instance.api.registerItem(const AccordionItemProps('b', disabled: true));
      instance.api.registerItem(const AccordionItemProps('c'));
      instance.api.openAll();
      expect(instance.api.value, ['a', 'c']);
      instance.api.closeAll(reason: AccordionReason.imperative);
      expect(instance.api.value, isEmpty);
    });

    test('closeAll leaves the one item that must stay open', () {
      final instance = _create(
        const AccordionOptions.declarative(
          defaultValue: ['a'],
          collapsible: false,
        ),
      );
      instance.api.closeAll();
      expect(instance.api.value, ['a']);
    });

    test('details say whether they were canceled', () {
      AccordionChange<List<String>>? seen;
      final instance = _create(
        AccordionOptions.declarative(
          onValueChange: (change) {
            change.cancel();
            seen = change;
          },
        ),
      );
      instance.api.open('a');
      expect(seen?.cancelled, isTrue);
    });
  });
}
