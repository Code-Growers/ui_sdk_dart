import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream disabled-during-delay.test.ts cases. A popup
/// disabled while its open delay runs stays closed.
void main() {
  for (final (name, definition) in [
    ('tooltip', tooltipPrimitive),
    ('hover card', hoverCardPrimitive),
  ]) {
    test(
      'a $name disabled while the pointer rests on its trigger doesn\'t open',
      () {
        fakeAsync((async) {
          final instance = definition.create(
            const SdkPopoverOptions.declarative(
              id: 'p',
              delay: Duration(milliseconds: 200),
            ),
          );
          instance.parts.trigger
              .resolve(const PopoverTriggerProps('t'))
              .enter();
          instance.updateOptions(
            const SdkPopoverOptions.declarative(
              id: 'p',
              delay: Duration(milliseconds: 200),
              disabled: true,
            ),
          );
          async.elapse(const Duration(milliseconds: 300));
          expect(instance.api.isOpen, isFalse);
          instance.dispose();
        });
      },
    );
  }

  test(
    'a hover card disabled while keyboard focus rests on its trigger doesn\'t open',
    () {
      fakeAsync((async) {
        final instance = hoverCardPrimitive.create(
          const SdkPopoverOptions.declarative(
            id: 'p',
            delay: Duration(milliseconds: 200),
          ),
        );
        instance.parts.trigger.resolve(const PopoverTriggerProps('t')).focus();
        instance.updateOptions(
          const SdkPopoverOptions.declarative(
            id: 'p',
            delay: Duration(milliseconds: 200),
            disabled: true,
          ),
        );
        async.elapse(const Duration(milliseconds: 300));
        expect(instance.api.isOpen, isFalse);
        instance.dispose();
      });
    },
  );

  test(
    'a popover trigger disabled while the pointer rests on it doesn\'t open the popover',
    () {
      fakeAsync((async) {
        final instance = popoverPrimitive.create(
          const SdkPopoverOptions.declarative(
            id: 'p',
            openOnHover: true,
            delay: Duration(milliseconds: 200),
          ),
        );
        instance.parts.trigger.resolve(const PopoverTriggerProps('t')).enter();
        // The renderer resolves the trigger again with its new props.
        final again = instance.parts.trigger.resolve(
          const PopoverTriggerProps('t', disabled: true),
        );
        expect(again.disabled, isTrue);
        async.elapse(const Duration(milliseconds: 300));
        expect(instance.api.isOpen, isFalse);
        instance.dispose();
      });
    },
  );
}
