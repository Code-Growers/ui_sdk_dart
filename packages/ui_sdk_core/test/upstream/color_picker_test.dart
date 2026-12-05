import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream color-picker.test.ts cases that the typed
/// [colorPickerPrimitive] slots can express.
void main() {
  PrimitiveInstance<
    SdkColorPickerOptions,
    String,
    ColorPickerApi,
    ColorPickerParts
  >
  make([
    SdkColorPickerOptions options = const SdkColorPickerOptions.declarative(
      id: 'c',
    ),
  ]) {
    final instance = colorPickerPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  group('color picker', () {
    test(
      'starts black, written as hex in HSV, and shows its color as a variable',
      () {
        final picker = make();
        expect(picker.context.state, '#000000');
        expect(picker.parts.root.resolve(null).hex, '#000000');
      },
    );

    test('reads any CSS color and writes the format, fitting sRGB first', () {
      final picker = make(
        const SdkColorPickerOptions.declarative(
          id: 'c',
          format: SdkColorSpace.srgb,
        ),
      );
      expect(picker.api.setValue('oklch(0.7 0.25 150)'), isTrue);
      expect(picker.parts.root.resolve(null).hex, '#00c248');
      final held = picker.context.state;
      expect(picker.api.setValue('not a color'), isFalse);
      expect(picker.context.state, held);
    });

    test('sliders step by one, by ten with Shift, and jump to their ends', () {
      final picker = make(
        const SdkColorPickerOptions.declarative(
          id: 'c',
          defaultValue: 'hsl(10 100% 50%)',
        ),
      );
      double hue() => picker.parts.sliderThumb.resolve(PickerChannel.hue).value;
      final thumb = picker.parts.sliderThumb.resolve(PickerChannel.hue);
      expect(hue(), closeTo(10, 1e-6));
      thumb.key('ArrowRight');
      expect(hue(), closeTo(11, 1e-6));
      picker.parts.sliderThumb
          .resolve(PickerChannel.hue)
          .key('ArrowUp', shift: true);
      expect(hue(), closeTo(21, 1e-6));
      picker.parts.sliderThumb.resolve(PickerChannel.hue).key('End');
      expect(hue(), closeTo(360, 1e-6));
    });

    test(
      'the input reads a color on commit, and text that isn\'t one goes back',
      () {
        final picker = make();
        expect(
          picker.parts.input.resolve(null).commit('rebeccapurple'),
          isTrue,
        );
        expect(picker.parts.root.resolve(null).hex, '#663399');
        expect(picker.parts.input.resolve(null).commit('purple-ish'), isFalse);
        expect(picker.parts.root.resolve(null).hex, '#663399');
        expect(picker.parts.input.resolve(null).text, picker.context.state);
      },
    );

    test('a canceled change leaves the value and the parts as they were', () {
      final picker = make(
        SdkColorPickerOptions.declarative(
          id: 'c',
          defaultValue: 'hsl(120 100% 50%)',
          onValueChange: (change) => change.cancel(),
        ),
      );
      final before = picker.context.state;
      picker.parts.sliderThumb.resolve(PickerChannel.hue).key('End');
      expect(picker.context.state, before);
      expect(
        picker.parts.sliderThumb.resolve(PickerChannel.hue).value,
        closeTo(120, 1e-6),
      );
    });

    test("disabled and read-only pickers don't change", () {
      for (final options in [
        const SdkColorPickerOptions.declarative(
          id: 'c',
          defaultValue: '#ff0000',
          disabled: true,
        ),
        const SdkColorPickerOptions.declarative(
          id: 'c',
          defaultValue: '#ff0000',
          readOnly: true,
        ),
      ]) {
        final picker = make(options);
        final before = picker.context.state;
        picker.parts.sliderThumb.resolve(PickerChannel.hue).key('End');
        picker.parts.swatchItem.resolve('#00ff00').press();
        expect(picker.context.state, before);
      }
      final readOnly = make(
        const SdkColorPickerOptions.declarative(id: 'c', readOnly: true),
      );
      expect(readOnly.parts.input.resolve(null).readOnly, isTrue);
      expect(readOnly.parts.area.resolve(null).disabled, isFalse);
    });

    test(
      "a swatch is selected by the color it shows, whatever it's written in",
      () {
        final picker = make(
          const SdkColorPickerOptions.declarative(
            id: 'c',
            defaultValue: '#0000ff',
          ),
        );
        expect(
          picker.parts.swatchItem.resolve('rgb(0 0 255)').selected,
          isTrue,
        );
        expect(picker.parts.swatchItem.resolve('#ff0000').selected, isFalse);
        expect(picker.parts.swatchItem.resolve('#ff0000').press(), isTrue);
        expect(picker.parts.root.resolve(null).hex, '#ff0000');
      },
    );
  });
}
