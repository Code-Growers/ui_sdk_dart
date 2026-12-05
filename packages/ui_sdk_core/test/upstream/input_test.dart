import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream input.test.ts cases. The input group cases
/// that find a native field through a MutationObserver are renderer work,
/// covered by the Jaspr input group browser tests.
void main() {
  PrimitiveInstance<SdkInputOptions, String, TextInputApi, InputParts> input(
    SdkInputOptions options,
  ) {
    final instance = inputPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  group('input', () {
    test(
      'the controller reports its changes with a reason, and a cancel keeps the value',
      () {
        final calls = <(String, InputReason)>[];
        final i = input(
          SdkInputOptions.declarative(
            defaultValue: 'Ada',
            onValueChange: (change) {
              calls.add((change.value, change.reason));
              if (change.value == 'nope') change.cancel();
            },
          ),
        );
        i.api.setValue('Grace');
        i.api.setValue('nope');
        i.api.clear();
        expect(i.api.value, '');
        expect(calls, [
          ('Grace', InputReason.imperative),
          ('nope', InputReason.imperative),
          ('', InputReason.imperative),
        ]);
      },
    );

    test('a controlled input keeps its value until the new one arrives', () {
      var heard = 0;
      final i = input(
        SdkInputOptions.declarative(
          value: 'Ada',
          onValueChange: (_) => heard++,
        ),
      );
      i.api.setValue('Grace');
      expect(heard, 1);
      expect(i.api.value, 'Ada');
    });
  });
}
