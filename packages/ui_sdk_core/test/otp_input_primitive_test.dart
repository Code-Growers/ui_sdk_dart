import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('an OTP input edits, pastes, moves between slots and commits', () {
    final commits = <(String, OtpReason)>[];
    var focused = 0;
    final instance = otpInputPrimitive.create(
      SdkOtpInputOptions.declarative(
        maxLength: 4,
        defaultValue: '1',
        onValueCommit: (value, reason) => commits.add((value, reason)),
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    instance.api.bindFocusHandler(() => focused++);

    var control = parts.control.resolve(null);
    expect(
      (control.value, control.length, control.inputMode),
      ('1', 4, 'numeric'),
    );
    expect(control.pattern(tooShort: false), '[0-9]{4}');
    control.focus(true);
    expect(parts.slot.resolve(1).caret, isTrue);
    expect(control.edit('12', 2), isTrue);
    expect(instance.context.state, '12');
    expect(control.edit('12a', 3), isFalse, reason: 'Digits only.');

    parts.slot.resolve(0).press();
    expect(focused, 1);
    expect(parts.slot.resolve(0).active, isTrue);
    control = parts.control.resolve(null);
    expect(control.key('End'), isTrue);
    expect(parts.slot.resolve(2).active, isTrue);

    expect(control.insert('９ ８ ７ ６'), isTrue, reason: 'Folds digits.');
    expect(instance.api.value, '9876');
    expect(parts.root.resolve(null).complete, isTrue);
    expect(commits, [('9876', OtpReason.paste)]);

    expect(instance.api.reset(), isTrue);
    expect(instance.api.value, '1');
    instance.context.setFormDisabled(true);
    expect(parts.control.resolve(null).edit('12', 2), isFalse);
    parts.slot.resolve(0).press();
    expect(focused, 1);
  });

  test('a controlled OTP input keeps the edit until its owner renders', () {
    final instance = otpInputPrimitive.create(
      const SdkOtpInputOptions.declarative(value: '', maxLength: 3),
    );
    addTearDown(instance.dispose);
    final control = instance.parts.control.resolve(null);
    expect(control.edit('4', 1), isTrue);
    expect(instance.api.value, '');
    expect(instance.parts.control.resolve(null).value, '4');
    instance.updateOptions(
      const SdkOtpInputOptions.declarative(value: '4', maxLength: 3),
    );
    expect(instance.api.value, '4');
  });
}
