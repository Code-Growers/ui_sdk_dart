import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream forms.test.ts cases. Upstream asserts the
/// attributes its parts render; typed Dart parts expose the state those
/// attributes come from, so these tests assert that state.
void main() {
  PrimitiveInstance<
    SdkCheckboxOptions,
    Object,
    CheckApi<CheckState>,
    CheckboxParts
  >
  checkbox(SdkCheckboxOptions options) {
    final instance = checkboxPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  PrimitiveInstance<
    SdkCheckboxGroupOptions,
    List<String>,
    CheckboxGroupApi,
    CheckboxGroupParts
  >
  checkboxGroup(SdkCheckboxGroupOptions options) {
    final instance = checkboxGroupPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  PrimitiveInstance<
    SdkRadioGroupOptions,
    String?,
    RadioGroupApi,
    RadioGroupParts
  >
  radioGroup(SdkRadioGroupOptions options) {
    final instance = radioGroupPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  // Upstream's imperative `toggle()`.
  bool toggle(CheckApi<CheckState> api) =>
      api.setChecked(toggleCheck(api.checked));

  group('checkbox', () {
    test('renders its state as ARIA and data attributes', () {
      final off = checkbox(
        const SdkCheckboxOptions.declarative(),
      ).parts.root.resolve(null);
      expect(
        (off.checked, off.on, off.mixed, off.disabled),
        (CheckState.unchecked, false, false, false),
      );
      final mixed = checkbox(
        const SdkCheckboxOptions.declarative(defaultChecked: CheckState.mixed),
      ).parts.root.resolve(null);
      expect(
        (mixed.on, mixed.mixed, mixed.disabled, mixed.readOnly, mixed.required),
        (false, true, false, false, false),
      );
    });

    test('an indeterminate checkbox becomes checked, then toggles', () {
      final changes = <(CheckState, CheckReason)>[];
      final instance = checkbox(
        SdkCheckboxOptions.declarative(
          defaultChecked: CheckState.mixed,
          onCheckedChange: (change) =>
              changes.add((change.value, change.reason)),
        ),
      );
      toggle(instance.api);
      expect(instance.api.checked, CheckState.checked);
      toggle(instance.api);
      expect(instance.api.checked, CheckState.unchecked);
      expect(changes, [
        (CheckState.checked, CheckReason.imperative),
        (CheckState.unchecked, CheckReason.imperative),
      ]);
    });

    test("disabled and read-only checkboxes don't change", () {
      for (final options in const [
        SdkCheckboxOptions.declarative(disabled: true),
        SdkCheckboxOptions.declarative(readOnly: true),
      ]) {
        final instance = checkbox(options);
        expect(toggle(instance.api), isFalse);
        expect(instance.api.press(), isFalse);
        expect(instance.api.checked, CheckState.unchecked);
      }
      expect(
        checkbox(
          const SdkCheckboxOptions.declarative(readOnly: true),
        ).parts.root.resolve(null).readOnly,
        isTrue,
      );
      expect(
        checkbox(
          const SdkCheckboxOptions.declarative(disabled: true),
        ).parts.root.resolve(null).disabled,
        isTrue,
      );
    });

    test('controlled checkboxes report changes and wait for the new value', () {
      final requested = <CheckState>[];
      void onChange(ValueChange<CheckState, CheckReason> change) =>
          requested.add(change.value);
      final instance = checkbox(
        SdkCheckboxOptions.declarative(
          checked: CheckState.unchecked,
          onCheckedChange: onChange,
        ),
      );
      toggle(instance.api);
      expect(requested, [CheckState.checked]);
      expect(instance.api.checked, CheckState.unchecked);
      instance.updateOptions(
        SdkCheckboxOptions.declarative(
          checked: CheckState.checked,
          onCheckedChange: onChange,
        ),
      );
      expect(instance.api.checked, CheckState.checked);
    });

    test('a change can be cancelled', () {
      final instance = checkbox(
        SdkCheckboxOptions.declarative(
          onCheckedChange: (change) => change.cancel(),
        ),
      );
      toggle(instance.api);
      expect(instance.api.checked, CheckState.unchecked);
    });

    test(
      'the hidden input renders the default checkedness for the server and resets',
      () {
        final instance = checkbox(
          const SdkCheckboxOptions.declarative(
            defaultChecked: CheckState.checked,
            name: 'terms',
            value: 'yes',
            required: true,
          ),
        );
        final input = instance.parts.input.resolve(null);
        expect(
          (input.name, input.value, input.on, input.required),
          ('terms', 'yes', true, true),
        );
        toggle(instance.api);
        expect(instance.api.reset(), isTrue);
        expect(instance.api.checked, CheckState.checked);
      },
    );

    test(
      'a reset returns to the current default, like the native attribute',
      () {
        final instance = checkbox(const SdkCheckboxOptions.declarative());
        instance.updateOptions(
          const SdkCheckboxOptions.declarative(
            defaultChecked: CheckState.checked,
          ),
        );
        instance.api.reset();
        expect(instance.api.checked, CheckState.checked);
      },
    );

    test(
      'the indicator shows while checked or indeterminate, or when kept mounted',
      () {
        final instance = checkbox(const SdkCheckboxOptions.declarative());
        expect(instance.parts.indicator.resolve(false).present, isFalse);
        expect(instance.parts.indicator.resolve(true).present, isTrue);
        instance.api.setChecked(CheckState.mixed);
        expect(instance.parts.indicator.resolve(false).present, isTrue);
      },
    );

    test('a controller toggles it from anywhere', () {
      final controller = CheckboxController();
      final instance = checkbox(SdkCheckboxOptions(controller: controller));
      instance.updateOptions(SdkCheckboxOptions(controller: controller));
      controller.toggle();
      expect(instance.api.checked, CheckState.checked);
      expect(instance.context.state, true);
      expect(controller.value, CheckState.checked);
    });

    test('a parent checkbox reflects its group', () {
      CheckState parent(List<String> value) => checkboxGroup(
        SdkCheckboxGroupOptions.declarative(
          defaultValue: value,
          allValues: const ['a', 'b', 'c'],
        ),
      ).api.parentState;
      expect(parent(const []), CheckState.unchecked);
      expect(parent(const ['a']), CheckState.mixed);
      expect(parent(const ['a', 'b', 'c']), CheckState.checked);
      expect(parent(const ['x']), CheckState.unchecked);
    });
  });

  group('switch', () {
    test('is a switch with a thumb that follows it', () {
      final instance = switchPrimitive.create(
        const SdkSwitchOptions.declarative(defaultChecked: true),
      );
      addTearDown(instance.dispose);
      expect(instance.parts.root.resolve(null).on, isTrue);
      expect(instance.parts.thumb.resolve(null).on, isTrue);
      instance.api.setChecked(!instance.api.checked);
      expect(instance.parts.thumb.resolve(null).on, isFalse);
    });
  });

  group('radio group', () {
    test(
      'arrow keys go forward and back on both axes, mirrored right to left',
      () {
        for (final (key, rtl, expected) in [
          ('ArrowDown', false, 'c'),
          ('ArrowRight', false, 'c'),
          ('ArrowUp', false, 'a'),
          ('ArrowLeft', false, 'a'),
          ('ArrowLeft', true, 'c'),
          ('ArrowRight', true, 'a'),
          ('ArrowDown', true, 'c'),
        ]) {
          final instance = radioGroup(
            const SdkRadioGroupOptions.declarative(defaultValue: 'b'),
          );
          for (final value in ['a', 'b', 'c']) {
            instance.mountPart('root').update(const {}, {
              'value': value,
            }, const {});
          }
          expect(
            instance.parts.root.resolve('b').navigate(key, rtl: rtl),
            isTrue,
          );
          expect(instance.api.value, expected, reason: '$key rtl: $rtl');
        }
      },
    );

    test('the checked item holds the tab stop', () {
      final instance = radioGroup(
        const SdkRadioGroupOptions.declarative(defaultValue: 'b'),
      );
      for (final value in ['a', 'b']) {
        instance.mountPart('root').update(const {}, {'value': value}, const {});
      }
      final a = instance.parts.root.resolve('a'),
          b = instance.parts.root.resolve('b');
      expect((a.checked, a.tabStop), (false, false));
      expect((b.checked, b.tabStop), (true, true));
    });

    test(
      'with nothing checked, the server renders one tab stop on the first enabled item',
      () {
        final instance = radioGroup(const SdkRadioGroupOptions.declarative());
        instance.mountPart('root').update(const {}, const {
          'value': 'a',
          'disabled': true,
        }, const {});
        for (final value in ['b', 'c']) {
          instance.mountPart('root').update(const {}, {
            'value': value,
          }, const {});
        }
        expect(
          [
            for (final v in ['a', 'b', 'c'])
              instance.parts.root.resolve(v).tabStop,
          ],
          [false, true, false],
        );
      },
    );

    test('disabled items and groups never select', () {
      final instance = radioGroup(const SdkRadioGroupOptions.declarative());
      instance.mountPart('root').update(const {}, const {
        'value': 'a',
        'disabled': true,
      }, const {});
      instance.mountPart('root').update(const {}, const {
        'value': 'b',
      }, const {});
      expect(instance.api.setValue('b'), isTrue);
      final disabled = radioGroup(
        const SdkRadioGroupOptions.declarative(disabled: true),
      );
      disabled.mountPart('root').update(const {}, const {
        'value': 'b',
      }, const {});
      expect(disabled.api.setValue('b'), isFalse);
      expect(disabled.parts.group.resolve(null).disabled, isTrue);
      final readOnly = radioGroup(
        const SdkRadioGroupOptions.declarative(readOnly: true),
      );
      readOnly.mountPart('root').update(const {}, const {
        'value': 'b',
      }, const {});
      expect(readOnly.api.setValue('b'), isFalse);
    });

    test('required radios without a name still validate as one group', () {
      final required = radioGroup(
        const SdkRadioGroupOptions.declarative(required: true),
      );
      final a = required.parts.input.resolve('a').name;
      expect(a, isNotNull);
      expect(required.parts.input.resolve('b').name, a);
      expect(
        radioGroup(
          const SdkRadioGroupOptions.declarative(),
        ).parts.input.resolve('a').name,
        isNull,
      );
    });

    test('a reset returns to the default value', () {
      final instance = radioGroup(
        const SdkRadioGroupOptions.declarative(defaultValue: 'a', name: 'plan'),
      );
      for (final value in ['a', 'b']) {
        instance.mountPart('root').update(const {}, {'value': value}, const {});
      }
      final input = instance.parts.input.resolve('a');
      expect((input.name, input.checked), ('plan', true));
      instance.api.setValue('b');
      instance.api.reset();
      expect(instance.api.value, 'a');
    });
  });

  group('field', () {
    test('ties the label and control together by id', () {
      final instance = fieldPrimitive.create(const SdkFieldOptions(id: 'f'));
      addTearDown(instance.dispose);
      expect(instance.parts.label.resolve(null), (
        id: 'f-label',
        controlId: 'f',
      ));
      expect(instance.parts.control.resolve(null).id, 'f');
    });

    test('errors stay hidden until the field is invalid and shown', () {
      final instance = fieldPrimitive.create(const SdkFieldOptions(id: 'f'));
      addTearDown(instance.dispose);
      expect(instance.parts.error.resolve(null).visible, isFalse);
      expect(
        instance.parts.error
            .resolve(const FieldPartProps(visible: true))
            .visible,
        isTrue,
      );
      final forced = fieldPrimitive.create(
        const SdkFieldOptions(id: 'f', invalid: true),
      );
      addTearDown(forced.dispose);
      expect(forced.parts.error.resolve(null).visible, isTrue);
      expect(forced.parts.control.resolve(null).invalid, isTrue);
      expect(forced.parts.root.resolve(null).invalid, isTrue);
    });

    test('a disabled field disables its control', () {
      final instance = fieldPrimitive.create(
        const SdkFieldOptions(id: 'f', disabled: true),
      );
      addTearDown(instance.dispose);
      expect(instance.parts.control.resolve(null).disabled, isTrue);
      expect(instance.parts.root.resolve(null).disabled, isTrue);
    });
  });

  group('checkbox group', () {
    test(
      "children follow the group's value, and a parent follows the children",
      () async {
        final group = checkboxGroup(
          const SdkCheckboxGroupOptions.declarative(
            defaultValue: ['a'],
            allValues: ['a', 'b', 'c'],
            name: 'letters',
          ),
        );
        final child = checkbox(
          SdkCheckboxOptions.declarative(group: group.api, value: 'b'),
        );
        final parent = checkbox(
          SdkCheckboxOptions.declarative(group: group.api, parent: true),
        );
        await Future<void>.delayed(Duration.zero);
        expect(child.api.checked, CheckState.unchecked);
        expect(child.parts.input.resolve(null).name, 'letters');
        expect(parent.api.checked, CheckState.mixed);
        expect(parent.parts.input.resolve(null).name, isNull);
        toggle(child.api);
        expect(group.api.value, ['a', 'b']);
      },
    );

    test('a parent checks every value, then none', () async {
      var changes = 0;
      final group = checkboxGroup(
        SdkCheckboxGroupOptions.declarative(
          defaultValue: const ['b'],
          allValues: const ['a', 'b', 'c'],
          onValueChange: (_) => changes++,
        ),
      );
      final parent = checkbox(
        SdkCheckboxOptions.declarative(group: group.api, parent: true),
      );
      await Future<void>.delayed(Duration.zero);
      parent.api.press();
      expect(group.api.value, ['a', 'b', 'c']);
      expect(parent.api.checked, CheckState.checked);
      parent.api.press();
      expect(group.api.value, isEmpty);
      expect(changes, 2);
    });

    test('values keep the order of all values', () {
      final group = checkboxGroup(
        const SdkCheckboxGroupOptions.declarative(allValues: ['a', 'b', 'c']),
      );
      group.api.setValue(['c', 'a']);
      expect(group.api.value, ['a', 'c']);
    });

    test('a disabled group changes nothing', () {
      final group = checkboxGroup(
        const SdkCheckboxGroupOptions.declarative(
          disabled: true,
          allValues: ['a'],
        ),
      );
      final child = checkbox(
        SdkCheckboxOptions.declarative(group: group.api, value: 'a'),
      );
      expect(child.parts.root.resolve(null).disabled, isTrue);
      expect(child.api.press(), isFalse);
      expect(toggle(child.api), isFalse);
      expect(group.api.value, isEmpty);
    });

    test('a required group validates through one unnamed input', () {
      final group = checkboxGroup(
        const SdkCheckboxGroupOptions.declarative(
          required: true,
          name: 'letters',
        ),
      );
      final input = group.parts.groupInput.resolve(null);
      expect((input.required, input.checked), (true, false));
      expect(group.parts.group.resolve(null).required, isTrue);
    });
  });
}
