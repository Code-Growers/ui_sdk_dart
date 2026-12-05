import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream popup-asleep.test.ts cases that describe
/// behavior rather than lazy listener wiring.
void main() {
  test(
    'popover with openOnHover enabled after mount wakes and attaches hover listeners',
    () {
      fakeAsync((async) {
        final instance = popoverPrimitive.create(
          const SdkPopoverOptions.declarative(id: 'late-hover'),
        );
        instance.updateOptions(
          const SdkPopoverOptions.declarative(
            id: 'late-hover',
            openOnHover: true,
            delay: Duration.zero,
          ),
        );
        instance.parts.trigger.resolve(const PopoverTriggerProps('t')).enter();
        async.flushTimers();
        expect(instance.api.isOpen, isTrue);
        instance.dispose();
      });
    },
  );
}
