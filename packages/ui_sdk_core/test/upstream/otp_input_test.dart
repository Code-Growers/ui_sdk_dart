import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream otp-input.test.ts cases. The upstream pure
/// model helpers are exercised through [OtpController], which holds the same
/// rules.
void main() {
  bool fits(String text, {OtpPattern pattern = OtpPattern.digits}) {
    final c = OtpController(length: 12, pattern: pattern);
    return c.edit(text, text.length) && c.value == text;
  }

  String? pasted(String text, {OtpPattern? pattern, RegExp? custom}) =>
      OtpController(
        pattern: pattern ?? OtpPattern.digits,
        customPattern: custom,
      ).normalizeInsertion(text);

  OtpController focused(String value, {int length = 6}) =>
      OtpController(length: length, initial: value)..didFocus(true);

  group('input otp patterns', () {
    test('accepts characters by preset', () {
      expect(fits('123'), isTrue);
      expect(fits('12a'), isFalse);
      expect(fits('abC', pattern: OtpPattern.letters), isTrue);
      expect(fits('a1B2', pattern: OtpPattern.alphanumeric), isTrue);
      // Typing "a-1" is folded like a paste, so the dash never lands.
      final c = OtpController(pattern: OtpPattern.alphanumeric);
      c.edit('a-1', 3);
      expect(c.value, 'a1');
    });

    test(
      'tests each character against a custom expression, whatever its flags',
      () {
        final hex = RegExp('[a-f0-9]', caseSensitive: false);
        expect(pasted('BEEF', custom: hex), 'BEEF');
        expect(pasted('BEEF', custom: hex), 'BEEF');
        expect(pasted('BEEG', custom: hex), isNull);
      },
    );

    test(
      'drops spaces and dashes from a paste, and ignores one with anything else',
      () {
        expect(pasted(' 123-456 '), '123456');
        expect(pasted('123 456'), '123456');
        expect(pasted('Your code is 123456'), isNull);
        expect(pasted('   '), isNull);
      },
    );

    test("reads another script's digits as plain ones", () {
      expect(pasted('٤٨٢٩١٣'), '482913');
      expect(pasted('۹۱۳ ۴۸۲'), '913482');
      expect(pasted('४८२'), '482');
      expect(pasted('A٤', pattern: OtpPattern.alphanumeric), 'A4');
      expect(pasted('٤٨٢', custom: RegExp('[٠-٩]')), '٤٨٢');
      expect(pasted('Your code is ٤٨٢٩١٣'), isNull);
    });
  });

  group('input otp editing', () {
    String inserted(String value, int start, int end, String text) {
      final c = focused(value)..select(start, end);
      return c.insertion(text)!.value;
    }

    test('inserts over the selection, cut to the length', () {
      expect(inserted('12', 2, 2, '34'), '1234');
      expect(inserted('123456', 2, 3, '9'), '129456');
      expect(inserted('1234', 4, 4, '5678'), '123456');
    });

    test('a whole code replaces the value, wherever the caret is', () {
      expect(inserted('12', 1, 1, '654321'), '654321');
    });
  });

  group('input otp selection', () {
    test('a caret inside the code selects the character after it', () {
      expect(otpSlotSelection((start: 0, end: 0), null, 3, 6), (
        start: 0,
        end: 1,
        backward: false,
      ));
      expect(otpSlotSelection((start: 2, end: 2), (start: 1, end: 2), 4, 6), (
        start: 2,
        end: 3,
        backward: false,
      ));
      // A renderer mirrors a native caret through selectNative.
      expect((focused('123')..selectNative(1, 1)).selection, (
        start: 1,
        end: 2,
      ));
      // Right after a deletion the caret stays to take the replacement.
      expect(
        (focused('123')..selectNative(1, 1, afterDelete: true)).selection,
        (start: 1, end: 1),
      );
    });

    test('a caret at the end of a full code selects its last character', () {
      expect(otpSlotSelection((start: 6, end: 6), null, 6, 6), (
        start: 5,
        end: 6,
        backward: true,
      ));
      expect((focused('123456')..selectNative(6, 6)).selection, (
        start: 5,
        end: 6,
      ));
    });

    test(
      'the native caret mapping keeps a caret after a partial code and a real range',
      () {
        expect(otpSlotSelection((start: 3, end: 3), null, 3, 6), isNull);
        expect(otpSlotSelection((start: 0, end: 6), null, 6, 6), isNull);
      },
    );

    test(
      "a caret after the code, while it isn't full, stays to take the next character",
      () {
        expect((focused('123')..select(3, 3)).selection, (start: 3, end: 3));
      },
    );

    test('ArrowLeft from a selected slot selects the one before it', () {
      final c = focused('123456')..select(3, 4);
      expect(c.key('ArrowLeft'), isTrue);
      expect(c.selection, (start: 2, end: 3));
    });

    test(
      'ArrowLeft from the empty slot at the end selects the last character',
      () {
        final c = focused('1234')..select(4, 4);
        expect(c.key('ArrowLeft'), isTrue);
        expect(c.selection, (start: 3, end: 4));
      },
    );

    test('a real selection stays', () {
      expect((focused('123456')..select(0, 6)).selection, (start: 0, end: 6));
    });

    test('focus goes after the code, or onto its last character when full', () {
      expect(focused('12').selection, (start: 2, end: 2));
      expect(focused('123456').selection, (start: 5, end: 6));
    });

    test(
      "a press selects that slot's character, or the slot after the code",
      () {
        expect((focused('1234')..pressSlot(1)).selection, (start: 1, end: 2));
        expect((focused('1234')..pressSlot(5)).selection, (start: 4, end: 4));
      },
    );
  });

  group('input otp keys', () {
    OtpSelection keyed(
      String key,
      int start,
      int end,
      String value, {
      bool rtl = false,
    }) {
      final c = focused(value)..select(start, end);
      expect(c.key(key, rtl: rtl), isTrue);
      return c.selection;
    }

    test(
      'arrows move a slot at a time, and past the code to the empty slot after it',
      () {
        expect(keyed('ArrowLeft', 2, 3, '1234'), (start: 1, end: 2));
        expect(keyed('ArrowLeft', 4, 4, '1234'), (start: 3, end: 4));
        expect(keyed('ArrowLeft', 0, 1, '1234'), (start: 0, end: 1));
        expect(keyed('ArrowRight', 1, 2, '1234'), (start: 2, end: 3));
        expect(keyed('ArrowRight', 3, 4, '1234'), (start: 4, end: 4));
      },
    );

    test('right to left, the arrows swap', () {
      expect(keyed('ArrowLeft', 1, 2, '1234', rtl: true), (start: 2, end: 3));
      expect(keyed('ArrowRight', 1, 2, '1234', rtl: true), (start: 0, end: 1));
    });

    test(
      'Home selects the first character and End the slot after the code',
      () {
        expect(keyed('Home', 3, 3, '123'), (start: 0, end: 1));
        expect(keyed('End', 0, 1, '123'), (start: 3, end: 3));
        expect(keyed('End', 0, 1, '123456'), (start: 5, end: 6));
        expect(keyed('Home', 0, 0, ''), (start: 0, end: 0));
      },
    );

    test('other keys are left to the browser', () {
      final c = focused('1234')..select(1, 2);
      expect(c.key('ArrowUp'), isFalse);
      expect(c.key('1'), isFalse);
      expect(c.selection, (start: 1, end: 2));
    });
  });

  group('input otp slots', () {
    test('render characters, and the active slot with a caret while empty', () {
      final c = focused('12', length: 4)..select(2, 2);
      expect(c.slots, [
        (character: '1', active: false, caret: false),
        (character: '2', active: false, caret: false),
        (character: null, active: true, caret: true),
        (character: null, active: false, caret: false),
      ]);
    });

    test('a selected character is active without a caret', () {
      final c = focused('1234', length: 4)..select(1, 2);
      expect(c.slots[1], (character: '2', active: true, caret: false));
    });

    test('nothing is active without focus', () {
      expect(OtpController(length: 2).slots.any((s) => s.active), isFalse);
    });
  });

  group('input otp', () {
    test('keeps a default value to what fits the pattern and the length', () {
      expect(OtpController(initial: '12a3456789').value, '123456');
    });

    test("renders the input's attributes from its options", () {
      final otp = otpInputPrimitive.create(
        const SdkOtpInputOptions.declarative(
          maxLength: 4,
          pattern: OtpPattern.alphanumeric,
          name: 'code',
          required: true,
        ),
      );
      addTearDown(otp.dispose);
      final control = otp.parts.control.resolve(null);
      expect(control.length, 4);
      expect(control.inputMode, 'text');
      expect(control.autoComplete, 'one-time-code');
      expect(control.pattern(tooShort: false), '[A-Za-z0-9]{4}');
      expect(control.name, 'code');
      expect(control.required, isTrue);
    });

    test('a controller sets the code, reports the reason and completes it', () {
      final changes = <(String, OtpReason)>[],
          commits = <(String, OtpReason)>[];
      final controller = OtpController(
        length: 4,
        onChange: (change) => changes.add((change.value, change.reason)),
        onCommit: (value, reason) => commits.add((value, reason)),
      );
      final otp = otpInputPrimitive.create(
        SdkOtpInputOptions(controller: controller),
      );
      addTearDown(otp.dispose);
      otp.updateOptions(SdkOtpInputOptions(controller: controller));
      controller.setValue('12 34');
      expect(controller.value, '1234');
      expect(changes, [('1234', OtpReason.imperative)]);
      expect(commits, [('1234', OtpReason.imperative)]);
      expect(otp.parts.root.resolve(null).complete, isTrue);
    });

    test(
      'a code echoed back from onValueChange completes once, and a cancel after it still holds',
      () {
        var commits = 0;
        late final OtpController otp;
        otp = OtpController(
          length: 4,
          onCommit: (_, _) => commits++,
          onChange: (change) => otp.setValue(change.value),
        );
        otp.setValue('1234');
        expect(commits, 1);
        late final OtpController canceling;
        canceling = OtpController(
          length: 4,
          onCommit: (_, _) => commits++,
          onChange: (change) {
            canceling.setValue(change.value);
            change.cancel();
          },
        );
        canceling.setValue('5678');
        expect(canceling.value, '');
        expect(commits, 1);
      },
    );

    test('a canceled change keeps the code', () {
      final otp = OtpController(
        initial: '12',
        onChange: (change) => change.cancel(),
      );
      otp.clear();
      expect(otp.value, '12');
    });
  });

  group('constraint validation', () {
    String? pattern({
      OtpPattern preset = OtpPattern.digits,
      RegExp? custom,
      int length = 6,
      required bool tooShort,
    }) {
      final otp = otpInputPrimitive.create(
        SdkOtpInputOptions.declarative(
          maxLength: length,
          pattern: preset,
          customPattern: custom,
          defaultValue: '12',
        ),
      );
      addTearDown(otp.dispose);
      return otp.parts.control.resolve(null).pattern(tooShort: tooShort);
    }

    test(
      'the pattern attribute asks for a whole code, so a partial one is invalid wherever it came from',
      () {
        expect(pattern(tooShort: false), '[0-9]{6}');
        expect(
          pattern(preset: OtpPattern.alphanumeric, length: 4, tooShort: false),
          '[A-Za-z0-9]{4}',
        );
        expect(
          pattern(custom: RegExp('[A-F]'), length: 4, tooShort: false),
          '.{4}',
        );
      },
    );

    test(
      'the pattern leaves the length out while the browser flags a typed code as too short',
      () {
        expect(pattern(tooShort: true), '[0-9]*');
        expect(
          pattern(preset: OtpPattern.letters, tooShort: true),
          '[A-Za-z]*',
        );
        expect(
          pattern(custom: RegExp('[A-F]'), length: 4, tooShort: true),
          isNull,
        );
      },
    );
  });

  test('a controller hands its event to onValueChange', () {
    final changes = <ValueChange<String, OtpReason>>[];
    final otp = otpInputPrimitive.create(
      SdkOtpInputOptions.declarative(onValueChange: changes.add),
    );
    addTearDown(otp.dispose);
    final event = Object();
    otp.api.setValue('12', event: event);
    expect(changes.single.value, '12');
    expect(changes.single.event, same(event));
  });
}
