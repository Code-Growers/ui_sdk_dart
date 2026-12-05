import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream slider.test.ts cases. Upstream's pure value
/// helpers are exercised through [SliderController] and [SliderDrag], which
/// hold the same rules; the typed parts expose what upstream reads as
/// attributes.
void main() {
  PrimitiveInstance<SdkSliderOptions, List<double>, SliderApi, SliderParts>
  slider(SdkSliderOptions options) {
    final instance = sliderPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  group('slider values', () {
    test(
      'keeps thumbs between their neighbours, apart by the minimum distance',
      () {
        final c = SliderController(
          initial: [20, 80],
          largeStep: 10,
          minStepsBetweenThumbs: 5,
        );
        expect(c.bounds(0), (0, 75));
        expect(c.bounds(1), (25, 100));
        c.move(0, 90, SliderReason.drag);
        expect(c.values, [75, 80]);
      },
    );

    test(
      "keeps thumbs within the bounds when they're too close for the minimum distance",
      () {
        final c = SliderController(initial: [0, 0], minStepsBetweenThumbs: 1);
        expect(c.bounds(0).$1, 0);
        c.move(0, 0, SliderReason.drag);
        c.move(1, 0, SliderReason.drag);
        expect(c.values, [0, 1]);
        final top = SliderController(
          initial: [100, 100, 100],
          minStepsBetweenThumbs: 1,
        );
        expect(top.bounds(2).$2, 100);
      },
    );

    test("returns the same array when a thumb doesn't move", () {
      final c = SliderController(initial: [20, 80]);
      final before = c.values;
      expect(c.move(0, 20.2, SliderReason.drag), isFalse);
      expect(c.values, before);
    });

    test(
      'maps keys the APG way, with Left and Right flipped right to left',
      () {
        double after(
          SliderKey key, {
          double value = 50,
          bool rtl = false,
          bool vertical = false,
          bool shift = false,
          SliderController? controller,
        }) {
          final c =
              controller ?? SliderController(initial: [value], largeStep: 10);
          c.key(0, key, rtl: rtl, vertical: vertical, shift: shift);
          return c.valueAt(0);
        }

        expect(after(SliderKey.right), 51);
        expect(after(SliderKey.up), 51);
        expect(after(SliderKey.right, rtl: true), 49);
        expect(after(SliderKey.up, rtl: true), 51);
        expect(after(SliderKey.right, rtl: true, vertical: true), 51);
        expect(after(SliderKey.left, shift: true), 40);
        expect(after(SliderKey.pageUp, value: 95), 100);
        // Home goes to the thumb's lower bound, its neighbour here.
        final range = SliderController(initial: [20, 50, 80]);
        range.key(1, SliderKey.home);
        expect(range.valueAt(1), 20);
      },
    );

    test('a press picks the nearest thumb, and the side of a stack', () {
      int? pressed(List<double> values, double at) {
        final drag = SliderDrag(SliderController(initial: values), at);
        return drag.index;
      }

      expect(pressed([20, 80], 30), 0);
      expect(pressed([50, 50], 40), 0);
      expect(pressed([50, 50], 60), 1);
      expect(pressed([50, 50], 50), isNull);
    });

    test('positions are percentages of the range', () {
      expect(SliderController(initial: [25], max: 200).fraction(0), .125);
      expect(
        SliderController(initial: [1 / 3], max: 1, step: .01).fraction(0),
        // Upstream rounds the percentage to 33.3333 for its style string;
        // the renderers format the fraction themselves.
        closeTo(1 / 3, 1e-9),
      );
    });
  });

  group('slider', () {
    test("renders a thumb's value and its neighbour bounds on its input", () {
      final i = slider(
        const SdkSliderOptions.declarative(defaultValue: [20, 80]),
      );
      final input = i.parts.thumbInput.resolve(1);
      expect(
        (input.min, input.max, input.value, input.valueText),
        (20, 100, 80, '80'),
      );
      final indicator = i.parts.indicator.resolve(null);
      expect(indicator.start, .2);
      expect(indicator.size, closeTo(.6, 1e-9));
    });

    test('submits a range as start/end', () {
      final i = slider(
        const SdkSliderOptions.declarative(
          name: 'price',
          defaultValue: [20, 80],
        ),
      );
      final input = i.parts.input.resolve(null);
      expect((input.name, input.value), ('price', '20/80'));
    });

    test('a controller sets the value clamped, snapped and sorted', () {
      final reasons = <SliderReason>[];
      final i = slider(
        SdkSliderOptions.declarative(
          defaultValue: const [10, 20],
          onValueChange: (c) => reasons.add(c.reason),
        ),
      );
      expect(i.api.setValues([120, 90.4]), isTrue);
      expect(i.api.values, [90, 100]);
      expect(reasons, [SliderReason.imperative]);
    });

    test("a controller can't change a disabled or read-only slider", () {
      for (final locked in [
        const SdkSliderOptions.declarative(defaultValue: [10], disabled: true),
        const SdkSliderOptions.declarative(defaultValue: [10], readOnly: true),
      ]) {
        final i = slider(locked);
        expect(i.api.setValues([50]), isFalse);
        expect(i.api.values, [10]);
      }
    });

    test(
      'keeps an uncontrolled value inside its range when the bounds change',
      () {
        final single = slider(
          const SdkSliderOptions.declarative(
            name: 'volume',
            defaultValue: [80],
          ),
        );
        single.updateOptions(
          const SdkSliderOptions.declarative(
            name: 'volume',
            defaultValue: [80],
            max: 50,
          ),
        );
        expect(single.api.values, [50]);
        expect(single.parts.input.resolve(null).value, '50');
        expect(single.parts.thumbInput.resolve(0).valueText, '50');
        final range = slider(
          const SdkSliderOptions.declarative(defaultValue: [20, 80]),
        );
        range.updateOptions(
          const SdkSliderOptions.declarative(
            defaultValue: [20, 80],
            min: 30,
            max: 60,
          ),
        );
        expect(range.api.values, [30, 60]);
      },
    );

    for (final (from, to) in [
      ([0.0], [-0.0]),
      ([-0.0], [0.0]),
      ([0.0, 1.0], [-0.0, 1.0]),
      ([-0.0, 1.0], [0.0, 1.0]),
    ]) {
      test(
        "a thumb's value text follows a change of zero's sign: $from to $to",
        () {
          final i = slider(
            SdkSliderOptions.declarative(
              value: from,
              min: -1,
              max: 1,
              locale: 'en-US',
            ),
          );
          i.updateOptions(
            SdkSliderOptions.declarative(
              value: to,
              min: -1,
              max: 1,
              locale: 'en-US',
            ),
          );
          expect(
            i.parts.thumbInput.resolve(0).valueText,
            to.first.isNegative ? '-0' : '0',
          );
        },
      );
    }
  });
}
