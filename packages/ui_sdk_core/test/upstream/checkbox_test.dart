import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream checkbox.test.ts cases.
void main() {
  PrimitiveInstance<
    SdkCheckboxOptions,
    Object,
    CheckApi<CheckState>,
    CheckboxParts
  >
  box(SdkCheckboxOptions options) {
    final box = checkboxPrimitive.create(options);
    addTearDown(box.dispose);
    return box;
  }

  group('checkbox group', () {
    test(
      'focus goes to the first enabled checkbox, skipping a disabled one',
      () async {
        // Upstream sorts by document position. Without a renderer focus
        // handler, the Dart group uses the order the checkboxes joined.
        final group = checkboxGroupPrimitive.create(
          const SdkCheckboxGroupOptions.declarative(),
        );
        addTearDown(group.dispose);
        final focused = <String>[];
        CheckApi<CheckState> member(String value, {bool disabled = false}) {
          final api = box(
            SdkCheckboxOptions.declarative(
              group: group.api,
              value: value,
              disabled: disabled,
            ),
          ).api;
          api.bindFocusHandler(() => focused.add(value));
          return api;
        }

        member('disabled', disabled: true);
        member('earlier');
        member('later');
        await Future<void>.delayed(Duration.zero);
        group.api.focus();
        expect(focused, ['earlier']);
      },
    );

    test("a child's press reaches its own callback after the group's", () {
      final calls = <String>[];
      final group = checkboxGroupPrimitive.create(
        SdkCheckboxGroupOptions.declarative(
          onValueChange: (change) => calls.add('group:${change.value}'),
        ),
      );
      addTearDown(group.dispose);
      final child = box(
        SdkCheckboxOptions.declarative(
          group: group.api,
          value: 'a',
          onCheckedChange: (change) =>
              calls.add('child:${change.value.name}:${change.reason.name}'),
        ),
      );
      expect(child.api.press(), isTrue);
      expect(calls, ['group:[a]', 'child:checked:press']);
    });

    test(
      'a required group counts only the checked checkboxes that submit, not disabled or missing ones',
      () async {
        final group = checkboxGroupPrimitive.create(
          const SdkCheckboxGroupOptions.declarative(
            required: true,
            defaultValue: ['cheese', 'ghost'],
          ),
        );
        addTearDown(group.dispose);
        bool checked() => group.parts.groupInput.resolve(null).checked;
        SdkCheckboxOptions options({bool disabled = false}) =>
            SdkCheckboxOptions.declarative(
              group: group.api,
              value: 'cheese',
              disabled: disabled,
            );
        final cheese = box(options());
        await Future<void>.delayed(Duration.zero);
        expect(checked(), isTrue);
        cheese.updateOptions(options(disabled: true));
        await Future<void>.delayed(Duration.zero);
        expect(checked(), isFalse);
        cheese.updateOptions(options());
        await Future<void>.delayed(Duration.zero);
        expect(checked(), isTrue);
        cheese.dispose();
        await Future<void>.delayed(Duration.zero);
        expect(checked(), isFalse, reason: 'Ghost has no checkbox.');
      },
    );

    test('a checkbox whose value changes counts under its new value', () async {
      final group = checkboxGroupPrimitive.create(
        const SdkCheckboxGroupOptions.declarative(
          required: true,
          defaultValue: ['olives'],
        ),
      );
      addTearDown(group.dispose);
      bool checked() => group.parts.groupInput.resolve(null).checked;
      final child = box(
        SdkCheckboxOptions.declarative(group: group.api, value: 'cheese'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(checked(), isFalse);
      child.updateOptions(
        SdkCheckboxOptions.declarative(group: group.api, value: 'olives'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(checked(), isTrue);
      expect(child.api.checked, CheckState.checked);
    });

    test("a parent's restored state leaves the group's value alone", () {
      final group = checkboxGroupPrimitive.create(
        const SdkCheckboxGroupOptions.declarative(
          allValues: ['a', 'b'],
          defaultValue: ['a'],
        ),
      );
      addTearDown(group.dispose);
      final parent = box(
        SdkCheckboxOptions.declarative(group: group.api, parent: true),
      );
      expect(parent.api.restoreFormState('indeterminate'), isFalse);
      expect(group.api.value, ['a']);
      expect(parent.api.restoreFormState('false'), isFalse);
      expect(group.api.value, ['a']);
    });

    test("a parent's check-all drops values outside allValues, as uncheck-all "
        'does, but keeps disabled ones', () async {
      final group = checkboxGroupPrimitive.create(
        const SdkCheckboxGroupOptions.declarative(
          allValues: ['b', 'c'],
          defaultValue: ['a', 'locked'],
        ),
      );
      addTearDown(group.dispose);
      for (final value in ['b', 'c', 'locked']) {
        box(
          SdkCheckboxOptions.declarative(
            group: group.api,
            value: value,
            disabled: value == 'locked',
          ),
        );
      }
      await Future<void>.delayed(Duration.zero);
      final parent = box(
        SdkCheckboxOptions.declarative(group: group.api, parent: true),
      );
      expect(parent.api.press(), isTrue);
      expect(group.api.value, ['b', 'c', 'locked']);
      expect(group.api.parentState, CheckState.checked);
      expect(parent.api.press(), isTrue);
      expect(group.api.value, ['locked']);
      expect(group.api.parentState, CheckState.unchecked);
    });
  });
}
