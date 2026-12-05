import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream password-input.test.ts cases. Upstream reads
/// rendered attributes; the typed Dart parts expose the state behind them.
/// Autocomplete, spellcheck and aria wiring are written by the renderers.
void main() {
  PrimitiveInstance<SdkInputOptions, String, TextInputApi, PasswordInputParts>
  password(SdkInputOptions options) {
    final instance = passwordInputPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  PasswordController controller(TextInputApi api) =>
      api.controller as PasswordController;

  group('password input', () {
    test('starts hidden, as a password field that password managers fill', () {
      final i = password(const SdkInputOptions.declarative());
      expect(i.parts.control.resolve(null).type, 'password');
      expect(i.parts.toggle.resolve(null).visible, isFalse);
    });

    test('defaultVisible starts shown, as a text field', () {
      final i = password(
        const SdkInputOptions.declarative(defaultVisible: true),
      );
      expect(i.parts.control.resolve(null).type, 'text');
      expect(i.parts.toggle.resolve(null).visible, isTrue);
      expect(i.parts.root.resolve(null).visible, isTrue);
    });

    test('the controller shows and hides it, with the reason', () {
      final calls = <(bool, PasswordReason)>[];
      final i = password(
        SdkInputOptions.declarative(
          onVisibleChange: (c) => calls.add((c.value, c.reason)),
        ),
      );
      final c = controller(i.api);
      expect(c.setVisible(!c.visible), isTrue);
      expect(i.api.visible, isTrue);
      expect(c.setVisible(false, reason: PasswordReason.toggle), isTrue);
      expect(calls, [
        (true, PasswordReason.imperative),
        (false, PasswordReason.toggle),
      ]);
    });

    test('a canceled change keeps it as it was', () {
      final i = password(
        SdkInputOptions.declarative(onVisibleChange: (c) => c.cancel()),
      );
      expect(controller(i.api).setVisible(true), isFalse);
      expect(i.api.visible, isFalse);
    });

    test('a controlled visible waits for the owner', () {
      final i = password(
        SdkInputOptions.declarative(visible: false, onVisibleChange: (_) {}),
      );
      controller(i.api).setVisible(true);
      expect(i.api.visible, isFalse);
      i.updateOptions(const SdkInputOptions.declarative(visible: true));
      expect(i.api.visible, isTrue);
    });

    test(
      'form attributes reach the field, and disabled reaches the toggle',
      () {
        final i = password(
          const SdkInputOptions.declarative(
            name: 'password',
            required: true,
            disabled: true,
          ),
        );
        final control = i.parts.control.resolve(null);
        expect(
          (control.name, control.required, control.disabled),
          ('password', true, true),
        );
        expect(i.parts.toggle.resolve(null).disabled, isTrue);
      },
    );

    test('read-only still lets the toggle show the password', () {
      final i = password(const SdkInputOptions.declarative(readOnly: true));
      expect(i.parts.control.resolve(null).readOnly, isTrue);
      final toggle = i.parts.toggle.resolve(null);
      expect(toggle.disabled, isFalse);
      toggle.press();
      expect(i.api.visible, isTrue);
    });

    test("the value is a text field's, controlled or not", () {
      final calls = <(String, InputReason)>[];
      final i = password(
        SdkInputOptions.declarative(
          defaultValue: 'hunter2',
          onValueChange: (c) => calls.add((c.value, c.reason)),
        ),
      );
      expect(i.api.value, 'hunter2');
      expect(i.parts.root.resolve(null).filled, isTrue);
      i.api.clear();
      expect(calls, [('', InputReason.imperative)]);
    });
  });

  group('password input without a DOM', () {
    test('a toggle press without an event shows the password', () {
      final calls = <(bool, PasswordReason)>[];
      final i = password(
        SdkInputOptions.declarative(
          onVisibleChange: (c) => calls.add((c.value, c.reason)),
        ),
      );
      i.parts.toggle.resolve(null).press();
      expect(i.api.visible, isTrue);
      expect(calls, [(true, PasswordReason.toggle)]);
    });
  });
}
