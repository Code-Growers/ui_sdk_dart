import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

// Ported from upstream packages/core/test/input-hints.test.ts.
void main() {
  group('inputHints', () {
    test('gives each kind its keyboard, autofill and corrections', () {
      expect(
        inputHints(InputHintKind.email),
        const InputHints(
          inputMode: 'email',
          autoComplete: 'email',
          autoCapitalize: 'none',
          autoCorrect: false,
          spellCheck: false,
        ),
      );
      expect(inputHints(InputHintKind.email).attributes, {
        'inputmode': 'email',
        'autocomplete': 'email',
        'autocapitalize': 'none',
        'autocorrect': 'off',
        'spellcheck': 'false',
      });
      final code = inputHints(InputHintKind.oneTimeCode);
      expect(code.inputMode, 'numeric');
      expect(code.autoComplete, 'one-time-code');
      final message = inputHints(InputHintKind.message);
      expect(message.enterKeyHint, EnterKeyHint.send);
      expect(message.autoCorrect, isTrue);
      expect(message.attributes['enterkeyhint'], 'send');
      expect(message.attributes['autocorrect'], 'on');
      expect(
        inputHints(InputHintKind.search).enterKeyHint,
        EnterKeyHint.search,
      );
      expect(InputHintKind.oneTimeCode.attribute, 'one-time-code');
    });

    test("takes the Return key's label, without changing the kind's own", () {
      expect(
        inputHints(InputHintKind.email, enter: EnterKeyHint.next).enterKeyHint,
        EnterKeyHint.next,
      );
      expect(inputHints(InputHintKind.email).enterKeyHint, isNull);
      expect(
        inputHints(InputHintKind.email).attributes.containsKey('enterkeyhint'),
        isFalse,
      );
    });
  });
}
