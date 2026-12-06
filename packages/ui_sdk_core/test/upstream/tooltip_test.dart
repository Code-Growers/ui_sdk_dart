import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream tooltip.test.ts cases that a core controller
/// can check. Attribute cases belong to the renderers.
void main() {
  group('tooltip groups', () {
    test('opening a tooltip closes the one that\'s open, with no provider', () {
      final first = TooltipController<void>();
      final second = TooltipController<void>();
      addTearDown(first.unmount);
      addTearDown(second.unmount);
      first.open();
      second.open();
      expect(first.isOpen, isFalse);
      expect(second.isOpen, isTrue);
      second.close();
    });

    test('a tooltip that opens while another is warm opens instantly', () {
      final group = TooltipGroup();
      final first = TooltipController<void>(group: group);
      final second = TooltipController<void>(group: group);
      addTearDown(first.unmount);
      addTearDown(second.unmount);
      first.open();
      expect(first.instant, isFalse);
      first.close();
      second.open();
      expect(second.instant, isTrue);
      second.close();
    });

    test(
      'a disabled tooltip refuses hover and focus but obeys its controller',
      () {
        final tip = TooltipController<void>(
          disabled: true,
          delay: Duration.zero,
          group: TooltipGroup(),
        );
        addTearDown(tip.unmount);
        tip.enterFrom('a');
        tip.focusFrom('a');
        expect(tip.isOpen, isFalse);
        tip.open();
        expect(tip.isOpen, isTrue);
        tip.close();
      },
    );
  });

  group('hover intent', () {
    test('opens after the delay, and at once for 0', () {
      fakeAsync((async) {
        final card = HoverCardController<void>(
          delay: const Duration(milliseconds: 300),
          closeDelay: Duration.zero,
        );
        card.enterTrigger();
        async.elapse(const Duration(milliseconds: 299));
        expect(card.isOpen, isFalse);
        async.elapse(const Duration(milliseconds: 1));
        expect(card.isOpen, isTrue);
        card.unmount();
        final instant = HoverCardController<void>(
          delay: Duration.zero,
          closeDelay: Duration.zero,
        );
        instant.enterTrigger();
        expect(instant.isOpen, isTrue);
        instant.unmount();
      });
    });

    test('leaving before the delay drops the open', () {
      fakeAsync((async) {
        final card = HoverCardController<void>(
          delay: const Duration(milliseconds: 100),
          closeDelay: Duration.zero,
        );
        card.enterTrigger();
        card.leave();
        async.elapse(const Duration(milliseconds: 200));
        expect(card.isOpen, isFalse);
        card.unmount();
      });
    });

    test(
      'a tooltip disabled while the pointer has it open closes once the pointer leaves',
      () {
        fakeAsync((async) {
          final instance = tooltipPrimitive.create(
            const SdkPopoverOptions.declarative(id: 't', delay: Duration.zero),
          );
          addTearDown(instance.dispose);
          PopoverTriggerState trigger() =>
              instance.parts.trigger.resolve(const PopoverTriggerProps('a'));
          trigger().enter();
          async.flushMicrotasks();
          expect(instance.api.isOpen, isTrue);
          instance.updateOptions(
            const SdkPopoverOptions.declarative(
              id: 't',
              delay: Duration.zero,
              disabled: true,
            ),
          );
          trigger().leave();
          async.elapse(const Duration(seconds: 1));
          expect(instance.api.isOpen, isFalse);
        });
      },
    );
  });

  group('hover card', () {
    test(
      'a card disabled while the pointer has it open closes once the pointer leaves',
      () {
        fakeAsync((async) {
          final instance = hoverCardPrimitive.create(
            const SdkPopoverOptions.declarative(id: 'h', delay: Duration.zero),
          );
          addTearDown(instance.dispose);
          PopoverTriggerState trigger() =>
              instance.parts.trigger.resolve(const PopoverTriggerProps('a'));
          trigger().enter();
          async.flushMicrotasks();
          expect(instance.api.isOpen, isTrue);
          instance.updateOptions(
            const SdkPopoverOptions.declarative(
              id: 'h',
              delay: Duration.zero,
              disabled: true,
            ),
          );
          trigger().leave();
          async.elapse(const Duration(seconds: 1));
          expect(instance.api.isOpen, isFalse);
        });
      },
    );
    test(
      'an open waiting for its delay never fires once the card has left the page',
      () {
        fakeAsync((async) {
          var changes = 0;
          final instance = hoverCardPrimitive.create(
            SdkPopoverOptions.declarative(
              id: 'h',
              onOpenChange: (_) => changes++,
            ),
          );
          instance.parts.trigger
              .resolve(const PopoverTriggerProps('a'))
              .enter();
          instance.dispose();
          async.elapse(const Duration(seconds: 1));
          expect(changes, 0);
        });
      },
    );

    test('a canceled change keeps the card closed', () {
      final card = HoverCardController<void>(
        onOpenChange: (change) => change.cancel(),
      );
      addTearDown(card.unmount);
      expect(card.open(), isNull);
      expect(card.isOpen, isFalse);
    });
  });

  group('payload changes', () {
    test(
      'a tooltip reports the payload it opens with, then each trigger that takes it over, with no open change',
      () {
        final payloads = <(String?, PopupReason)>[];
        var opens = 0;
        final tip = TooltipController<String>(
          delay: Duration.zero,
          group: TooltipGroup(),
          onOpenChange: (_) => opens++,
          onPayloadChange: (change) =>
              payloads.add((change.value, change.reason)),
        );
        addTearDown(tip.unmount);
        tip.enterFrom('mon', payload: 'Mon');
        expect(payloads.last, ('Mon', PopupReason.triggerHover));
        tip.enterFrom('tue', payload: 'Tue');
        expect(payloads.last, ('Tue', PopupReason.triggerHover));
        expect(payloads, hasLength(2));
        expect(opens, 1);
        expect(tip.isOpen, isTrue);
        expect(tip.activeTrigger, 'tue');
        expect(tip.payload, 'Tue');
        tip.close();
      },
    );

    test(
      'the payload changes before the open, so onOpenChange reads the new one',
      () {
        final payloads = <String?>[];
        late final TooltipController<String> tip;
        tip = TooltipController<String>(
          delay: Duration.zero,
          group: TooltipGroup(),
          onOpenChange: (_) => payloads.add(tip.payload),
        );
        addTearDown(tip.unmount);
        tip.enterFrom('mon', payload: 'Mon');
        tip.close();
        expect(payloads, ['Mon', 'Mon']);
      },
    );

    test('reopening with the same payload reports no change', () {
      final reasons = <(String?, PopupReason)>[];
      final tip = TooltipController<String>(
        delay: Duration.zero,
        group: TooltipGroup(),
        onPayloadChange: (change) => reasons.add((change.value, change.reason)),
      );
      addTearDown(tip.unmount);
      tip.open(payload: 'Mon');
      tip.close();
      tip.open(payload: 'Mon');
      expect(reasons, [('Mon', PopupReason.imperative)]);
      tip.close();
    });

    test('canceling a payload change keeps the previous payload', () {
      final tip = TooltipController<String>(
        delay: Duration.zero,
        group: TooltipGroup(),
        onPayloadChange: (change) {
          if (change.value == 'Tue') change.cancel();
        },
      );
      addTearDown(tip.unmount);
      tip.enterFrom('mon', payload: 'Mon');
      tip.enterFrom('tue', payload: 'Tue');
      expect(tip.isOpen, isTrue);
      expect(tip.activeTrigger, 'tue');
      expect(tip.payload, 'Mon');
      tip.close();
    });

    test('a hover card reports each link that takes it over', () {
      final payloads = <String?>[];
      var opens = 0;
      final card = HoverCardController<String>(
        delay: Duration.zero,
        onOpenChange: (_) => opens++,
        onPayloadChange: (change) => payloads.add(change.value),
      );
      addTearDown(card.unmount);
      card.enterFrom('ada', payload: 'Ada');
      card.enterFrom('grace', payload: 'Grace');
      expect(payloads, ['Ada', 'Grace']);
      expect(opens, 1);
      card.close();
    });
  });
}
