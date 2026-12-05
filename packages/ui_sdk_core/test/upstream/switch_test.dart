import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream switch.test.ts cases.
void main() {
  group('switch', () {
    test(
      "the thumb carries the switch's state attributes, and never indeterminate",
      () {
        final on = switchPrimitive.create(
          const SdkSwitchOptions.declarative(
            defaultChecked: true,
            readOnly: true,
            required: true,
          ),
        );
        addTearDown(on.dispose);
        final root = on.parts.root.resolve(null);
        expect(
          (root.on, root.mixed, root.readOnly, root.required),
          (true, false, true, true),
        );
        expect(on.parts.thumb.resolve(null), (
          on: true,
          disabled: false,
          readOnly: true,
          required: true,
        ));

        final off = switchPrimitive.create(
          const SdkSwitchOptions.declarative(),
        );
        addTearDown(off.dispose);
        expect(off.parts.root.resolve(null).on, isFalse);
        expect(off.parts.thumb.resolve(null).on, isFalse);
      },
    );

    test('read-only and disabled switches ignore changes', () {
      final readOnly = switchPrimitive.create(
        const SdkSwitchOptions.declarative(readOnly: true),
      );
      addTearDown(readOnly.dispose);
      expect(readOnly.api.press(), isFalse);
      expect(readOnly.api.checked, isFalse);

      final disabled = switchPrimitive.create(
        const SdkSwitchOptions.declarative(
          defaultChecked: true,
          disabled: true,
        ),
      );
      addTearDown(disabled.dispose);
      expect(disabled.api.setChecked(false), isFalse);
      expect(disabled.api.checked, isTrue);
    });

    test(
      "a canceled press keeps the state, and the controller's change applies it later",
      () {
        final reasons = <CheckReason>[];
        final control = switchPrimitive.create(
          SdkSwitchOptions.declarative(
            onCheckedChange: (change) {
              reasons.add(change.reason);
              if (change.reason != CheckReason.imperative) change.cancel();
            },
          ),
        );
        addTearDown(control.dispose);
        expect(control.api.press(), isFalse);
        expect(control.api.checked, isFalse);
        expect(control.api.setChecked(true), isTrue);
        expect(control.api.checked, isTrue);
        expect(reasons, [CheckReason.press, CheckReason.imperative]);
      },
    );

    test(
      'a form reset returns it to defaultChecked, with the reset reason',
      () {
        final reasons = <CheckReason>[];
        final control = switchPrimitive.create(
          SdkSwitchOptions.declarative(
            defaultChecked: true,
            onCheckedChange: (change) => reasons.add(change.reason),
          ),
        );
        addTearDown(control.dispose);
        control.api.press();
        expect(control.api.checked, isFalse);
        control.api.reset();
        expect(control.api.checked, isTrue);
        expect(reasons, [CheckReason.press, CheckReason.reset]);
      },
    );
  });
}
