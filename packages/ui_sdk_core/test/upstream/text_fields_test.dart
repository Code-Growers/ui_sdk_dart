import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream text-fields.test.ts cases. Upstream asserts
/// rendered attributes; the typed Dart parts expose the state behind them.
void main() {
  group('field set', () {
    test('renders disabled natively and marks every part', () {
      final set = fieldSetPrimitive.create(
        const SdkFieldSetOptions(id: 's', disabled: true),
      );
      addTearDown(set.dispose);
      expect(set.parts.set.resolve(null).disabled, isTrue);
      expect(set.parts.legend.resolve(null).id, 's-legend');
      expect(set.parts.description.resolve(null).id, 's-description');
      set.updateOptions(const SdkFieldSetOptions(id: 's'));
      expect(set.parts.set.resolve(null).disabled, isFalse);
    });
  });

  group('input', () {
    PrimitiveInstance<SdkInputOptions, String, TextInputApi, InputParts> input(
      SdkInputOptions options, [
      PrimitiveDefinition<SdkInputOptions, String, TextInputApi, InputParts>?
      definition,
    ]) {
      final instance = (definition ?? inputPrimitive).create(options);
      addTearDown(instance.dispose);
      return instance;
    }

    test("marks whether it holds text, and the native states it's given", () {
      final empty = input(
        const SdkInputOptions.declarative(),
      ).parts.root.resolve(null);
      expect(
        (empty.filled, empty.disabled, empty.readOnly, empty.required),
        (false, false, false, false),
      );
      final full = input(
        const SdkInputOptions.declarative(
          defaultValue: 'Ada',
          disabled: true,
          required: true,
        ),
      ).parts.root.resolve(null);
      expect((full.filled, full.disabled, full.required), (true, true, true));
      final area = input(
        const SdkInputOptions.declarative(value: '', readOnly: true),
        textareaPrimitive,
      ).parts.root.resolve(null);
      expect(
        (area.filled, area.disabled, area.readOnly, area.required),
        (false, false, true, false),
      );
    });

    test('reports changes with their reason, and cancel keeps the value', () {
      final calls = <(String, InputReason)>[];
      final i = input(
        SdkInputOptions.declarative(
          defaultValue: 'Ada',
          onValueChange: (c) => calls.add((c.value, c.reason)),
        ),
      );
      i.api.setValue('Grace');
      i.api.clear();
      expect(calls, [
        ('Grace', InputReason.imperative),
        ('', InputReason.imperative),
      ]);
      expect(i.parts.root.resolve(null).filled, isFalse);
      final canceling = input(
        SdkInputOptions.declarative(
          defaultValue: 'Ada',
          onValueChange: (c) => c.cancel(),
        ),
      );
      canceling.api.clear();
      expect(canceling.api.value, 'Ada');
    });

    test('a controlled input waits for its new value', () {
      final calls = <(String, InputReason)>[];
      void onValueChange(InputChange c) => calls.add((c.value, c.reason));
      final i = input(
        SdkInputOptions.declarative(value: 'Ada', onValueChange: onValueChange),
      );
      i.api.setValue('Grace');
      expect(calls, [('Grace', InputReason.imperative)]);
      expect(i.api.value, 'Ada');
      i.updateOptions(
        SdkInputOptions.declarative(value: '', onValueChange: onValueChange),
      );
      expect(i.parts.root.resolve(null).filled, isFalse);
    });

    test("a clear button shows only while there's text it can clear", () {
      final group = inputGroupPrimitive.create(
        SdkInputGroupOptions(controller: InputController()),
      );
      addTearDown(group.dispose);
      expect(group.parts.group.resolve(null).filled, isFalse);
      expect(group.parts.clear.resolve(null).visible, isFalse);
    });
  });
}
