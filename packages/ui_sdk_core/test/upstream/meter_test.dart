import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream meter.test.ts cases. Upstream part attributes
/// map to [GaugeView.attributes], and part state to the view's reading,
/// percent and formatted text.
void main() {
  GaugeView meter(double value, {double min = 0, double max = 100}) =>
      GaugeView(
        GaugeOptions(kind: GaugeKind.meter, value: value, min: min, max: max),
      );

  group('meter parts', () {
    test('a meter reads its range and value', () {
      final view = meter(40);
      expect(
        view.attributes(GaugePart.root),
        allOf([
          containsPair('role', 'meter'),
          containsPair('aria-valuemin', '0'),
          containsPair('aria-valuemax', '100'),
          containsPair('aria-valuenow', '40'),
          containsPair('aria-valuetext', '40%'),
          containsPair('style', '--meter-value:40%'),
        ]),
      );
      expect(
        view.attributes(GaugePart.indicator)['style'],
        'inset-inline-start:0;width:40%',
      );
    });

    test('a meter has no status attributes, at any value', () {
      for (final value in [0.0, 40.0, 100.0]) {
        final view = meter(value);
        for (final part in GaugePart.values) {
          final data = view
              .attributes(part, id: 'm')
              .keys
              .where((n) => n.startsWith('data-') && n != 'data-slot');
          expect(data, isEmpty, reason: '$part at $value');
        }
      }
    });

    test('parts receive the value and where it sits', () {
      final view = meter(3, min: 1, max: 5);
      expect((view.reading.value, view.percent), (3, 50));
      expect(view.formatted, '50%');
    });

    test('a value outside the bounds reads as the nearest bound', () {
      final above = meter(140);
      expect(above.attributes(GaugePart.root)['aria-valuenow'], '100');
      expect(
        above.attributes(GaugePart.indicator)['style'],
        'inset-inline-start:0;width:100%',
      );
      final below = meter(-5, min: 0, max: 10);
      expect(below.attributes(GaugePart.root)['aria-valuenow'], '0');
      expect(below.percent, 0);
    });

    test("a value that isn't a number reads as the minimum", () {
      final view = meter(double.nan, min: 10, max: 20);
      expect(view.attributes(GaugePart.root)['aria-valuenow'], '10');
      expect(view.reading.value, 10);
    });

    test('a unit format reads the value itself', () {
      final view = GaugeView(
        const GaugeOptions(
          kind: GaugeKind.meter,
          value: 128,
          max: 512,
          locale: 'en-US',
          formatOptions: NumberInputFormat(
            style: NumberInputStyle.unit,
            unit: 'gigabyte',
          ),
        ),
      );
      expect(view.attributes(GaugePart.root)['aria-valuetext'], '128 GB');
      expect(view.formatted, '128 GB');
    });

    test(
      'a value label receives a value and a percent that are never null',
      () {
        final received = <Object?>[];
        final view = GaugeView(
          GaugeOptions(
            kind: GaugeKind.meter,
            value: 750,
            max: 1000,
            formattedValueLabel: (reading, formatted) {
              received.addAll([reading.value, reading.fraction! * 100]);
              return '${reading.value!.round()} of ${reading.max.round()} '
                  'requests ($formatted)';
            },
          ),
        );
        expect(
          view.attributes(GaugePart.root)['aria-valuetext'],
          '750 of 1000 requests (75%)',
        );
        expect(received, [750, 75]);
      },
    );

    test('a new value updates every part', () {
      final instance = meterPrimitive.create(
        const GaugeOptions(kind: GaugeKind.meter, value: 20),
      );
      addTearDown(instance.dispose);
      instance.updateOptions(
        const GaugeOptions(kind: GaugeKind.meter, value: 65),
      );
      final view = instance.parts.part.resolve(GaugePart.root);
      expect(
        view.attributes(GaugePart.root),
        allOf([
          containsPair('aria-valuenow', '65'),
          containsPair('style', '--meter-value:65%'),
        ]),
      );
      expect(view.formatted, '65%');
    });
  });
}
