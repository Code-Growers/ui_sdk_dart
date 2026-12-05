import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream form-read-only.test.ts cases. Upstream reads
/// attributes; the typed Dart parts expose the state behind them.
void main() {
  group('a read-only checkbox group', () {
    test(
      'makes its checkboxes read-only, so a press changes nothing',
      () async {
        final group = checkboxGroupPrimitive.create(
          const SdkCheckboxGroupOptions.declarative(readOnly: true),
        );
        addTearDown(group.dispose);
        final child = checkboxPrimitive.create(
          SdkCheckboxOptions.declarative(group: group.api, value: 'a'),
        );
        addTearDown(child.dispose);
        await Future<void>.delayed(Duration.zero);
        expect(group.parts.group.resolve(null).readOnly, isTrue);
        expect(child.api.readOnly, isTrue);
        child.api.press();
        expect(group.api.value, isEmpty);
      },
    );
  });

  group('a read-only slider', () {
    test('keeps its value through keys and adjustments, and says so', () {
      final slider = sliderPrimitive.create(
        const SdkSliderOptions.declarative(
          defaultValue: [50],
          readOnly: true,
          required: true,
        ),
      );
      addTearDown(slider.dispose);
      // A recognized key is consumed, so the page doesn't scroll.
      expect(slider.parts.thumb.resolve(0).key('ArrowRight'), isTrue);
      slider.parts.thumbInput.resolve(0).adjust(70);
      expect(slider.api.values, [50]);
      expect(slider.parts.root.resolve(null).readOnly, isTrue);
      expect(slider.parts.input.resolve(null).required, isTrue);
      expect(slider.parts.thumb.resolve(0).readOnly, isTrue);
    });
  });
}
