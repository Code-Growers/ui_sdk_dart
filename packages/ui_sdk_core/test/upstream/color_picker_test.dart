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

    test(
      "a slider's track draws its channel, and alpha keeps its transparency",
      () {
        // The renderer writes this as the track's --color-slider-background.
        final c = ColorPickerController(initial: '#ff0000');
        expect(
          c.channelGradient(PickerChannel.hue),
          startsWith('linear-gradient(to right, hsl(0 100% 50%)'),
        );
        expect(
          c.channelGradient(PickerChannel.alpha),
          endsWith('hsl(0 100% 50% / 0), hsl(0 100% 50%))'),
        );
      },
    );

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
      "the area's Home and End move its x channel, and a hue survives a trip to gray",
      () {
        final picker = make(
          const SdkColorPickerOptions.declarative(
            id: 'c',
            defaultValue: 'hsl(200 50% 50%)',
          ),
        );
        expect(picker.parts.area.resolve(null).key('Home'), isTrue);
        expect(picker.parts.area.resolve(null).x, closeTo(0, 1e-6));
        expect(picker.parts.area.resolve(null).key('End'), isTrue);
        expect(picker.parts.area.resolve(null).x, closeTo(1, 1e-6));
        expect(
          picker.parts.sliderThumb.resolve(PickerChannel.hue).value,
          closeTo(200, 1e-6),
        );
      },
    );

    test(
      'a controlled value the parent keeps holds the thumbs and the color, as a slider does',
      () async {
        final values = <String>[];
        SdkColorPickerOptions options(String value) =>
            SdkColorPickerOptions.declarative(
              id: 'c',
              value: value,
              onValueChange: (change) => values.add(change.value.hex),
            );
        final picker = make(options('#ff0000'));
        double hue() =>
            picker.parts.sliderThumb.resolve(PickerChannel.hue).value;
        picker.parts.sliderThumb.resolve(PickerChannel.hue).key('PageUp');
        await null;
        picker.parts.sliderThumb.resolve(PickerChannel.hue).key('PageUp');
        expect(values, ['#ff9900', '#ff9900']);
        expect(hue(), closeTo(0, 1e-6));
        picker.updateOptions(options('#ff9900'));
        expect(hue(), closeTo(36, 1e-6));
      },
    );

    test('steps in one tick build on the color just asked for', () {
      final values = <String>[];
      final picker = make(
        SdkColorPickerOptions.declarative(
          id: 'c',
          value: '#ff0000',
          onValueChange: (change) {
            values.add(change.value.hex);
            if (values.length == 2) change.cancel();
          },
        ),
      );
      for (var i = 0; i < 3; i++) {
        picker.parts.sliderThumb.resolve(PickerChannel.hue).key('PageUp');
      }
      expect(values, ['#ff9900', '#ccff00', '#ccff00']);
    });

    test(
      'an owner that passes back another value at once shows that value',
      () {
        late final PrimitiveInstance<
          SdkColorPickerOptions,
          String,
          ColorPickerApi,
          ColorPickerParts
        >
        picker;
        picker = make(
          SdkColorPickerOptions.declarative(
            id: 'c',
            value: '#ff0000',
            onValueChange: (_) => picker.updateOptions(
              const SdkColorPickerOptions.declarative(
                id: 'c',
                value: '#0000ff',
              ),
            ),
          ),
        );
        picker.parts.sliderThumb.resolve(PickerChannel.hue).key('PageUp');
        expect(picker.parts.root.resolve(null).hex, '#0000ff');
        expect(
          picker.parts.sliderThumb.resolve(PickerChannel.hue).value,
          closeTo(240, 1e-6),
        );
      },
    );

    test(
      'a controlled key step fits the gamut and commits its color before the owner renders',
      () {
        final changed = <PickerColor>[];
        final committed = <PickerColor>[];
        SdkColorPickerOptions options(String value) =>
            SdkColorPickerOptions.declarative(
              id: 'c',
              space: SdkColorSpace.oklch,
              value: value,
              onValueChange: (change) => changed.add(change.value),
              onValueCommit: (color, _) => committed.add(color),
            );
        final picker = make(options('oklch(0.7 0.1 150)'));
        expect(picker.parts.area.resolve(null).key('End'), isTrue);
        picker.parts.area.resolve(null).keyUp();
        expect(committed, isNotEmpty);
        expect(changed, isNotEmpty);
        expect(committed.last.cssColor.inGamut(), isTrue);
        expect(
          committed.last.cssColor.convert(SdkColorSpace.oklch).coords[1],
          closeTo(0.2104, 1e-3),
        );
      },
    );

    test(
      'a controlled picker commits a key, a swatch and typed text before its owner renders',
      () {
        final committed = <String>[];
        final picker = make(
          SdkColorPickerOptions.declarative(
            id: 'c',
            value: '#ff0000',
            onValueCommit: (color, _) => committed.add(color.hex),
          ),
        );
        picker.parts.sliderThumb
            .resolve(PickerChannel.hue)
            .key('ArrowRight', shift: true);
        picker.parts.sliderThumb.resolve(PickerChannel.hue).keyUp();
        picker.parts.swatchItem.resolve('#00ff00').press();
        picker.parts.input.resolve(null).commit('#0000ff');
        expect(committed, ['#ff2a00', '#00ff00', '#0000ff']);
      },
    );

    test(
      'in OKLCH, the value stays inside the gamut and the color moves there once a key commits',
      () {
        final changes = <ValueChange<PickerColor, ColorReason>>[];
        final picker = make(
          SdkColorPickerOptions.declarative(
            id: 'c',
            space: SdkColorSpace.oklch,
            defaultValue: 'oklch(0.7 0.1 150)',
            onValueChange: changes.add,
          ),
        );
        expect(picker.context.state, 'oklch(0.7 0.1 150)');
        picker.parts.area.resolve(null).key('End');
        picker.parts.area.resolve(null).keyUp();
        expect(SdkColor.parse(picker.context.state)!.inGamut(), isTrue);
        expect(changes.last.reason, ColorReason.key);
        expect(picker.parts.area.resolve(null).x, isNot(closeTo(1, 1e-6)));
      },
    );

    test('in OKLCH, the hue slider edits the hue', () {
      final picker = make(
        const SdkColorPickerOptions.declarative(
          id: 'c',
          space: SdkColorSpace.oklch,
          defaultValue: 'oklch(0.7 0.1 150)',
          gamut: null,
        ),
      );
      ColorChannelState hue() =>
          picker.parts.sliderThumb.resolve(PickerChannel.hue);
      expect(hue().value, closeTo(150, 1e-6));
      expect(hue().key('ArrowRight'), isTrue);
      expect(picker.context.state, 'oklch(0.7 0.1 151)');
      expect(hue().key('End'), isTrue);
      expect(picker.parts.swatch.resolve(null).label, 'pink');
    });

    test('with no gamut, the value is any color', () {
      final picker = make(
        const SdkColorPickerOptions.declarative(
          id: 'c',
          space: SdkColorSpace.oklch,
          defaultValue: 'oklch(0.7 0.1 150)',
          gamut: null,
        ),
      );
      expect(picker.parts.area.resolve(null).key('End'), isTrue);
      expect(picker.context.state, 'oklch(0.7 0.4 150)');
    });

    test('a swatch outside the gamut is selected once chosen', () {
      const vivid = 'oklch(0.7 0.3 150)';
      final picker = make(
        const SdkColorPickerOptions.declarative(
          id: 'c',
          space: SdkColorSpace.oklch,
          format: SdkColorSpace.oklch,
        ),
      );
      picker.parts.swatchItem.resolve(vivid).press();
      expect(picker.parts.swatchItem.resolve(vivid).selected, isTrue);
      final hsv = make(
        const SdkColorPickerOptions.declarative(
          id: 'c',
          gamut: SdkColorSpace.p3,
        ),
      );
      hsv.parts.swatchItem.resolve(vivid).press();
      expect(hsv.parts.swatchItem.resolve(vivid).selected, isTrue);
    });

    test('the area pages its y channel by a tenth', () {
      final picker = make(
        const SdkColorPickerOptions.declarative(
          id: 'c',
          defaultValue: 'hsl(200 50% 50%)',
        ),
      );
      final before = picker.parts.area.resolve(null).y;
      expect(picker.parts.area.resolve(null).key('PageDown'), isTrue);
      expect(picker.parts.area.resolve(null).y, closeTo(before + 0.1, 1e-6));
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
        expect(
          picker.parts.swatchItem.resolve('rgb(0 0 255)').label,
          'vivid blue',
        );
        expect(picker.parts.swatchItem.resolve('#ff0000').selected, isFalse);
        expect(picker.parts.swatchItem.resolve('#ff0000').press(), isTrue);
        expect(picker.parts.root.resolve(null).hex, '#ff0000');
        expect(picker.parts.swatch.resolve(null).label, 'vivid red');
      },
    );

    // Upstream binds the thumb parts to elements and sends keyup or
    // focusout; a Dart renderer calls the part's `keyUp` for both.
    test('a held key on a thumb commits once, when it comes up or focus '
        'leaves', () {
      for (final thumb in ['area', 'slider']) {
        final commits = <(String, ColorReason)>[];
        final picker = make(
          SdkColorPickerOptions.declarative(
            id: 'c',
            defaultValue: '#3366cc',
            onValueCommit: (color, reason) => commits.add((color.hex, reason)),
          ),
        );
        bool press() => thumb == 'area'
            ? picker.parts.areaThumb.resolve(null).key('ArrowRight')
            : picker.parts.sliderThumb
                  .resolve(PickerChannel.hue)
                  .key('ArrowRight');
        void up() => thumb == 'area'
            ? picker.parts.areaThumb.resolve(null).keyUp()
            : picker.parts.sliderThumb.resolve(PickerChannel.hue).keyUp();
        expect(press(), isTrue);
        expect(press(), isTrue);
        expect(press(), isTrue);
        expect(commits, isEmpty);
        up();
        up();
        expect(commits, [(picker.context.state, ColorReason.key)]);
      }
    });
  });
}
