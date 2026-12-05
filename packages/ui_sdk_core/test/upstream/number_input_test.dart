import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream number-input.test.ts cases.
void main() {
  PrimitiveInstance<
    SdkNumberInputOptions,
    double?,
    NumberInputApi,
    NumberInputParts
  >
  mount(SdkNumberInputOptions options) {
    final instance = numberInputPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  const usd = NumberInputFormat(
    style: NumberInputStyle.currency,
    currency: 'USD',
  );
  const percent = NumberInputFormat(style: NumberInputStyle.percent);

  group('number input', () {
    test('shows its value formatted, and submits the number as is', () {
      final instance = mount(
        const SdkNumberInputOptions.declarative(
          name: 'amount',
          defaultValue: 1234.5,
          locale: 'en-US',
          format: usd,
        ),
      );
      expect(instance.parts.control.resolve(null).text, r'$1,234.50');
      final hidden = instance.parts.hiddenInput.resolve(null);
      expect((hidden.name, hidden.value), ('amount', '1234.5'));
    });

    test(
      'a disabled button is disabled on its own, even in a read-only field',
      () {
        final i = mount(
          const SdkNumberInputOptions.declarative(defaultValue: 5),
        );
        expect(i.parts.increment.resolve(true).disabled, isTrue);
        expect(i.parts.decrement.resolve(false).disabled, isFalse);
        final readOnly = mount(
          const SdkNumberInputOptions.declarative(
            defaultValue: 5,
            readOnly: true,
          ),
        );
        // The state blocks a read-only field's buttons, as upstream's does;
        // the renderer leaves them natively enabled unless their own
        // disabled prop is set (Jaspr number_input.dart stepButton).
        expect(readOnly.api.readOnly, isTrue);
        expect(readOnly.parts.increment.resolve(false).disabled, isTrue);
        expect(readOnly.parts.increment.resolve(true).disabled, isTrue);
      },
    );

    // data-at-bound is covered by the Jaspr number stepper browser test.
    test(
      "a button's state tells a value at its bound from a disabled field",
      () {
        final atMax = mount(
          const SdkNumberInputOptions.declarative(defaultValue: 10, max: 10),
        );
        expect(atMax.parts.increment.resolve(false).disabled, isTrue);
        expect(atMax.api.controller.atBound(1), isTrue);
        expect(atMax.parts.decrement.resolve(false).disabled, isFalse);
        expect(atMax.api.controller.atBound(-1), isFalse);
        final disabled = mount(
          const SdkNumberInputOptions.declarative(
            defaultValue: 5,
            max: 10,
            disabled: true,
          ),
        );
        expect(disabled.parts.increment.resolve(false).disabled, isTrue);
        expect(disabled.api.controller.atBound(1), isFalse);
      },
    );

    test(
      'End and the increment button stop at the highest value on the step grid',
      () {
        final instance = mount(
          const SdkNumberInputOptions.declarative(
            defaultValue: 3,
            min: 0,
            max: 10,
            step: 3,
          ),
        );
        final control = instance.parts.control.resolve(null);
        control.key('End');
        expect(instance.api.value, 9);
        expect(instance.parts.increment.resolve(false).disabled, isTrue);
        expect(instance.api.controller.atBound(1), isTrue);
        instance.parts.control.resolve(null).key('ArrowUp', alt: true);
        expect(instance.api.value, 9.3);
      },
    );

    test('the default small step has no floating point noise', () {
      final instance = mount(
        const SdkNumberInputOptions.declarative(defaultValue: 1, step: 0.7),
      );
      instance.parts.control.resolve(null).key('ArrowUp', alt: true);
      expect(instance.api.value, 1.05);
    });

    test('a new format shows the value again', () {
      final instance = mount(
        const SdkNumberInputOptions.declarative(
          defaultValue: 19.99,
          locale: 'en-US',
        ),
      );
      expect(instance.parts.control.resolve(null).text, '19.99');
      instance.updateOptions(
        const SdkNumberInputOptions.declarative(
          defaultValue: 19.99,
          locale: 'en-US',
          format: usd,
        ),
      );
      expect(instance.parts.control.resolve(null).text, r'$19.99');
    });

    test(
      "typing follows the value only while it's a number within the bounds",
      () {
        final changes = <(double?, NumberInputReason)>[];
        final instance = mount(
          SdkNumberInputOptions.declarative(
            defaultValue: 5,
            min: 1,
            max: 10,
            locale: 'en-US',
            onValueChange: (c) => changes.add((c.value, c.reason)),
          ),
        );
        final control = instance.parts.control.resolve(null);
        control.type('7');
        control.type('70');
        expect(instance.api.value, 7);
        control.commit();
        expect(instance.api.value, 10);
        expect(instance.parts.control.resolve(null).text, '10');
        expect(changes, [
          (7, NumberInputReason.inputChange),
          (10, NumberInputReason.inputCommit),
        ]);
      },
    );

    // Dart has no currencyDisplay option, so a currency by name is not
    // ported; the step's decimals read back in a Russian JPY currency instead.
    test(
      "text shown with the step's decimals reads back, like a currency by name",
      () {
        final instance = mount(
          const SdkNumberInputOptions.declarative(
            defaultValue: 1.5,
            step: 0.01,
            locale: 'ru',
            format: NumberInputFormat(
              style: NumberInputStyle.currency,
              currency: 'JPY',
            ),
          ),
        );
        final shown = instance.parts.control.resolve(null).text;
        expect(shown, contains('1,5'));
        final control = instance.parts.control.resolve(null);
        control.type(shown);
        control.commit();
        expect(instance.api.value, 1.5);
        instance.parts.control
            .resolve(null)
            .type(shown.replaceAll('1,5', '2,5'));
        expect(instance.api.value, 2.5);
      },
    );

    test(
      'a percent without a step keeps a typed percent and steps by one percent',
      () {
        final instance = mount(
          const SdkNumberInputOptions.declarative(
            locale: 'en-US',
            format: percent,
          ),
        );
        NumberInputControlState control() =>
            instance.parts.control.resolve(null);
        control().type('25%');
        control().commit();
        expect(instance.api.value, 0.25);
        expect(control().text, '25%');
        control().key('ArrowUp');
        expect(instance.api.value, 0.26);
        instance.api.controller.stepBy(-1);
        instance.api.controller.stepBy(-1);
        expect(instance.api.value, 0.24);
        control().key('PageUp');
        expect(instance.api.value, 0.34);
        expect(control().text, '34%');
      },
    );

    test('a percent with fraction digits keeps a typed percent', () {
      final instance = mount(
        const SdkNumberInputOptions.declarative(
          locale: 'en-US',
          format: NumberInputFormat(
            style: NumberInputStyle.percent,
            minimumFractionDigits: 2,
          ),
        ),
      );
      instance.parts.control.resolve(null)
        ..type('3.75%')
        ..commit();
      expect(instance.api.value, 0.0375);
      expect(instance.parts.control.resolve(null).text, '3.75%');
    });

    test('steps from empty start at 0, within the bounds', () {
      final instance = mount(const SdkNumberInputOptions.declarative(min: 5));
      instance.api.controller.stepBy(1);
      expect(instance.api.value, 5);
      final open = mount(const SdkNumberInputOptions.declarative());
      open.api.controller.stepBy(-1);
      expect(open.api.value, -1);
    });

    test(
      "a commit after a value set from outside reports the user's change back to an earlier value",
      () {
        final commits = <(double?, NumberInputReason)>[];
        final instance = mount(
          SdkNumberInputOptions.declarative(
            defaultValue: 4,
            locale: 'en-US',
            onValueCommit: (value, reason) => commits.add((value, reason)),
          ),
        );
        NumberInputControlState control() =>
            instance.parts.control.resolve(null);
        control().type('6');
        control().commit();
        instance.api.setValue(4);
        control().type('6');
        control().commit();
        expect(commits, [
          (6, NumberInputReason.inputChange),
          (6, NumberInputReason.inputChange),
        ]);
      },
    );

    test(
      'a controlled value commits what Enter clamped it to, before its owner passes it back',
      () {
        final commits = <(double?, NumberInputReason)>[];
        SdkNumberInputOptions options(double value) =>
            SdkNumberInputOptions.declarative(
              value: value,
              min: 1,
              max: 12,
              locale: 'en-US',
              onValueCommit: (value, reason) => commits.add((value, reason)),
            );
        final instance = mount(options(4));
        NumberInputControlState control() =>
            instance.parts.control.resolve(null);
        control().type('2');
        instance.updateOptions(options(2));
        control().type('20');
        control().commit();
        instance.updateOptions(options(12));
        control().type('0');
        control().commit();
        expect(commits, [
          (12, NumberInputReason.inputCommit),
          (1, NumberInputReason.inputCommit),
        ]);
      },
    );

    test(
      'an uncontrolled value commits what onValueChange replaced it with',
      () {
        final commits = <double?>[];
        late NumberInputController controller;
        controller = NumberInputController(
          initial: 4,
          min: 1,
          max: 12,
          locale: 'en-US',
          onChange: (change) {
            if (change.value == 12) controller.setValue(10);
          },
          onCommit: (value, _) => commits.add(value),
        );
        controller
          ..type('20')
          ..commitText();
        expect(controller.value, 10);
        expect(commits, [10]);
      },
    );

    for (final (name, text, stepped) in [
      ("isn't a number", '-', 5.0),
      ('is empty', '', 1.0),
      ('is the value', '4', 5.0),
    ]) {
      test(
        'a step keeps its value when onValueChange blurs the field and the text $name',
        () {
          late NumberInputController controller;
          controller = NumberInputController(
            initial: 4,
            min: -10,
            locale: 'en-US',
            onChange: (change) {
              if (change.reason == NumberInputReason.stepKey) {
                controller.commitText();
              }
            },
          );
          controller
            ..type(text)
            ..key('ArrowUp');
          expect(controller.value, stepped);
        },
      );
    }

    test('a controller step leaves nothing for the next blur to commit', () {
      final commits = <double?>[];
      final instance = mount(
        SdkNumberInputOptions.declarative(
          defaultValue: 1,
          onValueCommit: (value, _) => commits.add(value),
        ),
      );
      instance.api.controller.stepBy(1);
      instance.parts.control.resolve(null).commit();
      expect(instance.api.value, 2);
      expect(commits, isEmpty);
    });

    test('asks for the keyboard each platform needs', () {
      final negative = NumberInputController(step: 0.5);
      expect(negative.inputMode(), NumberInputMode.decimal);
      expect(negative.inputMode(ios: true), NumberInputMode.text);
      expect(negative.inputMode(android: true), NumberInputMode.numeric);
      final whole = mount(const SdkNumberInputOptions.declarative(min: 0));
      expect(
        whole.parts.control.resolve(null).inputMode,
        NumberInputMode.numeric,
      );
    });
  });

  test(
    'Alt+ArrowUp keeps adding small steps in a percent or yen field, and shows them',
    () {
      void press(NumberInputControlState Function() control, int times) {
        for (var i = 0; i < times; i++) {
          control().key('ArrowUp', alt: true);
          control().keyUp();
        }
      }

      final pct = mount(
        const SdkNumberInputOptions.declarative(
          defaultValue: 0.12,
          locale: 'en-US',
          format: percent,
        ),
      );
      NumberInputControlState pctControl() => pct.parts.control.resolve(null);
      expect(pctControl().text, '12%');
      press(pctControl, 2);
      expect(pct.api.value, 0.122);
      expect(pctControl().text, '12.2%');
      final yen = mount(
        const SdkNumberInputOptions.declarative(
          defaultValue: 100,
          locale: 'en-US',
          format: NumberInputFormat(
            style: NumberInputStyle.currency,
            currency: 'JPY',
          ),
        ),
      );
      NumberInputControlState yenControl() => yen.parts.control.resolve(null);
      expect(yenControl().text, '¥100');
      press(yenControl, 2);
      expect(yen.api.value, 100.2);
      expect(yenControl().text, '¥100.2');
      final quarter = mount(
        const SdkNumberInputOptions.declarative(
          defaultValue: 0.0025,
          step: 0.0025,
          smallStep: 0.001,
          locale: 'en-US',
          format: percent,
        ),
      );
      expect(quarter.parts.control.resolve(null).text, '0.25%');
    },
  );

  test('a large or small step from an empty field moves by that step', () {
    double? press(String key, {bool shift = false, bool alt = false}) {
      final instance = mount(const SdkNumberInputOptions.declarative());
      instance.parts.control.resolve(null).key(key, shift: shift, alt: alt);
      return instance.api.value;
    }

    expect(press('PageUp'), 10);
    expect(press('ArrowUp', shift: true), 10);
    expect(press('ArrowUp', alt: true), 0.1);
    expect(press('ArrowDown'), -1);
    final instance = mount(const SdkNumberInputOptions.declarative());
    instance.api.controller.stepBy(1, size: NumberStep.large);
    expect(instance.api.value, 10);
  });
}
