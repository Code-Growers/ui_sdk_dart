import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('popover triggers press, take over and name the content', () async {
    final changes = <(bool, PopupReason)>[];
    final instance = popoverPrimitive.create(
      SdkPopoverOptions.declarative(
        id: 'menu',
        onOpenChange: (change) => changes.add((change.value, change.reason)),
      ),
    );
    addTearDown(instance.dispose);
    final api = instance.api, parts = instance.parts;
    final title = instance.mountPart('title')
      ..update(const {}, const {}, const {});
    await Future<void>.delayed(Duration.zero);
    expect(parts.content.resolve(null).labelledBy, 'menu-title');
    expect(parts.content.resolve(null).describedBy, isNull);

    parts.trigger.resolve(const PopoverTriggerProps('a', payload: 1)).press();
    expect((api.isOpen, instance.context.state), (true, true));
    expect(api.controller.activeTrigger, 'a');
    expect(parts.trigger.resolve(const PopoverTriggerProps('a')).open, isTrue);
    expect(parts.trigger.resolve(const PopoverTriggerProps('b')).open, isFalse);

    // Another trigger takes over the open popover with its payload.
    parts.trigger.resolve(const PopoverTriggerProps('b', payload: 2)).press();
    expect(api.isOpen, isTrue);
    expect(api.controller.activeTrigger, 'b');
    expect(parts.content.resolve(null).payload, 2);

    parts.close.resolve(null).press();
    expect(api.isOpen, isFalse);
    expect(changes, [
      (true, PopupReason.triggerPress),
      (false, PopupReason.closePress),
    ]);
    parts.trigger
        .resolve(const PopoverTriggerProps('a', disabled: true))
        .press();
    expect(api.isOpen, isFalse);
    title.dispose();
    await Future<void>.delayed(Duration.zero);
    // Untitled, the content is named by its own trigger, as upstream's is.
    expect(parts.content.resolve(null).labelledBy, 'menu-trigger');
  });

  test('hover opens after its delay and the content keeps it open', () async {
    final instance = popoverPrimitive.create(
      const SdkPopoverOptions.declarative(
        id: 'p',
        openOnHover: true,
        delay: Duration(milliseconds: 20),
        closeDelay: Duration(milliseconds: 20),
      ),
    );
    addTearDown(instance.dispose);
    final trigger = instance.parts.trigger.resolve(
      const PopoverTriggerProps('t'),
    );
    trigger.enter();
    expect(instance.api.isOpen, isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(instance.api.isOpen, isTrue);
    trigger.leave();
    instance.parts.content.resolve(null).enter();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(instance.api.isOpen, isTrue, reason: 'The pointer reached it.');
    instance.parts.content.resolve(null).leave();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(instance.api.isOpen, isFalse);
  });

  test(
    'a tooltip opens on visible focus and a hover card ignores presses',
    () async {
      final tooltip = tooltipPrimitive.create(
        const SdkPopoverOptions.declarative(id: 'tip', shortcut: 'Mod+K'),
      );
      addTearDown(tooltip.dispose);
      final trigger = tooltip.parts.trigger.resolve(
        const PopoverTriggerProps('save'),
      );
      trigger.focus(visible: false);
      expect(tooltip.api.isOpen, isFalse);
      trigger.focus();
      expect(tooltip.api.isOpen, isTrue, reason: 'Focus opens at once.');
      expect(tooltip.parts.shortcut.resolve(null).shortcut, 'Mod+K');
      trigger.press();
      expect(tooltip.api.isOpen, isFalse, reason: 'A press closes it.');

      final card = hoverCardPrimitive.create(
        const SdkPopoverOptions.declarative(id: 'card', defaultOpen: true),
      );
      addTearDown(card.dispose);
      expect(card.parts.content.resolve(null).kind, PopupKind.hoverCard);
      card.parts.trigger.resolve(const PopoverTriggerProps('link')).press();
      expect(card.api.isOpen, isFalse);
      card.parts.trigger.resolve(const PopoverTriggerProps('link')).press();
      expect(card.api.isOpen, isFalse, reason: 'A press never opens it.');

      final disabled = tooltipPrimitive.create(
        const SdkPopoverOptions.declarative(id: 'off', disabled: true),
      );
      addTearDown(disabled.dispose);
      disabled.parts.trigger.resolve(const PopoverTriggerProps('x')).focus();
      expect(disabled.api.isOpen, isFalse);
      expect(
        disabled.parts.trigger.resolve(const PopoverTriggerProps('x')).disabled,
        isTrue,
      );
    },
  );
}
