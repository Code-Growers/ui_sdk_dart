import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'an imperative reopen takes over hover dismissal for the same session',
    () async {
      for (final c in <PopoverController<String, String>>[
        PopoverController(openOnHover: true),
        HoverCardController(closeDelay: Duration.zero),
        TooltipController(group: TooltipGroup()),
      ]) {
        final result = c.open(
          payload: 'first',
          reason: PopupReason.triggerHover,
        );
        c.leave();
        expect(c.open(payload: 'second'), same(result));
        c.leave();
        await Future<void>.delayed(Duration.zero);
        expect(c.openedByHover, isFalse);
        expect(c.isOpen, isTrue);
        c.enterFrom('other', payload: 'third');
        expect(c.openedByHover, isTrue);
        c.leave();
        expect((await result!).reason, PopupReason.triggerHover);
        c.unmount();
      }
    },
  );

  test(
    'keyboard focus takes over a hover opening on the same trigger',
    () async {
      final c = TooltipController<void>(delay: Duration.zero, toggleable: true);
      c.enterFrom('trigger');
      expect(c.openedByHover, isTrue);
      c.focusFrom('trigger');
      expect(c.openedByHover, isFalse);
      c.leave();
      await Future<void>.delayed(Duration.zero);
      expect(c.isOpen, isTrue);
      c.press();
      expect(c.isOpen, isFalse);
      c.unmount();
    },
  );

  test(
    'expired requests preserve a scheduled popover and the open tooltip in a group',
    () async {
      final expired = PopupOpenSignal()..cancel();
      final hover = PopoverController<String, void>(
        openOnHover: true,
        delay: Duration.zero,
      );
      hover.enterTrigger(payload: 'hover');
      final skipped = hover.open(signal: expired, payload: 'stale');
      expect(hover.isOpen, isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(hover.payload, 'hover');
      expect((await skipped!).reason, PopupReason.imperative);
      final group = TooltipGroup(),
          first = TooltipController<void>(group: group),
          second = TooltipController<void>(group: group);
      first.focusTrigger();
      expect(
        (await second.open(signal: expired)!).reason,
        PopupReason.imperative,
      );
      expect((first.isOpen, second.isOpen), (true, false));
      hover.unmount();
      first.unmount();
      second.unmount();
    },
  );

  test(
    'only committed opens warm a group and unmounting clears the current tooltip',
    () {
      final group = TooltipGroup();
      final pending = TooltipController<void>(
        controlledOpen: false,
        group: group,
      );
      final vetoed = TooltipController<void>(
        group: group,
        onOpenChange: (event) => event.cancel(),
      );
      expect(vetoed.open(), isNull);
      expect(group.warm, isFalse);
      pending.open();
      expect(pending.isOpen, isFalse);
      expect(group.warm, isFalse);
      pending.syncOpen(true);
      expect(group.warm, isTrue);
      pending.unmount();
      expect(group.warm, isFalse);
      vetoed.unmount();
    },
  );

  test(
    'focus opens at once, a warm neighbor takes over, and press pins hover',
    () async {
      final group = TooltipGroup(), reasons = <PopupReason>[];
      final a = TooltipController<int>(
        group: group,
        onOpenChange: (e) => reasons.add(e.reason),
      );
      final b = TooltipController<int>(group: group, toggleable: true);
      a.focusTrigger(payload: 1);
      expect(a.payload, 1);
      expect(a.isOpen, isTrue);
      b.enterTrigger(payload: 2);
      expect(b.isOpen, isTrue);
      expect(a.isOpen, isFalse);
      expect(reasons.last, PopupReason.triggerHover);
      b.press();
      b.leave();
      await Future<void>.delayed(Duration.zero);
      expect(b.isOpen, isTrue);
      b.press();
      expect(b.isOpen, isFalse);
      a.unmount();
      b.unmount();
    },
  );
  test(
    'hover card cancels pending focus open and stays present while focused inside',
    () async {
      final c = HoverCardController<void>(
        delay: const Duration(milliseconds: 5),
        closeDelay: Duration.zero,
      );
      c.focusTrigger();
      c.blur();
      await Future<void>.delayed(const Duration(milliseconds: 15));
      expect(c.isOpen, isFalse);
      c.enterTrigger();
      await Future<void>.delayed(const Duration(milliseconds: 15));
      expect(c.isOpen, isTrue);
      c.leave();
      c.enterContent();
      c.focusContent();
      c.leave();
      await Future<void>.delayed(Duration.zero);
      expect(c.isOpen, isTrue);
      c.blur();
      expect(c.isOpen, isFalse);
      c.unmount();
    },
  );
  test('disabled preview leaves the trigger action independent', () {
    final tip = TooltipController<void>(disabled: true, toggleable: true);
    tip.focusTrigger();
    tip.enterTrigger();
    tip.press();
    expect(tip.isOpen, isFalse);
    tip.unmount();
  });
}
