import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream gauge.test.ts cases. Upstream's gauge
/// helpers map to [GaugeReading] and [GaugeView], and its progress parts to
/// [GaugeView.attributes].
void main() {
  GaugeView progress(double? value, {double max = 100, GaugeOptions? o}) =>
      GaugeView(
        o ?? GaugeOptions(kind: GaugeKind.progress, value: value, max: max),
      );

  group('gauge values', () {
    test('places a value between the bounds, clamped', () {
      expect(GaugeReading.meter(30, max: 60).fraction, 0.5);
      expect(GaugeReading.meter(-5).fraction, 0);
      expect(GaugeReading.meter(150).fraction, 1);
      expect(GaugeReading.meter(5, min: 5, max: 5).fraction, 1);
    });

    test('treats a maximum below the minimum as the minimum', () {
      final reading = GaugeReading.meter(0, min: 10, max: 5);
      expect((reading.min, reading.max), (10, 10));
    });

    test('formats the share of the range as a percent by default', () {
      expect(progress(30, max: 60).formatted, '50%');
      expect(progress(null).formatted, '');
    });

    test('formats the value itself in any other style', () {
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
      expect(view.formatted, '128 GB');
    });

    test("formats in the locale it's given", () {
      final view = GaugeView(
        const GaugeOptions(
          kind: GaugeKind.meter,
          value: 0.5,
          max: 1,
          locale: 'de-DE',
        ),
      );
      expect(view.formatted, matches(RegExp(r'^50\s%$')));
    });

    test('formats with a function', () {
      final view = GaugeView(
        GaugeOptions(
          kind: GaugeKind.meter,
          value: 3,
          max: 12,
          format: (reading, _) => '${reading.value!.round()} of 12',
        ),
      );
      expect(view.formatted, '3 of 12');
    });
  });

  group('progress parts', () {
    test('a progress bar reads its range and value', () {
      final bar = progress(40);
      expect(
        bar.attributes(GaugePart.root),
        containsPair('role', 'progressbar'),
      );
      expect(
        bar.attributes(GaugePart.root),
        allOf([
          containsPair('aria-valuemin', '0'),
          containsPair('aria-valuemax', '100'),
          containsPair('aria-valuenow', '40'),
          containsPair('aria-valuetext', '40%'),
          containsPair('data-progressing', ''),
        ]),
      );
      expect(
        bar.attributes(GaugePart.indicator)['style'],
        'inset-inline-start:0;width:40%',
      );
    });

    test('an indeterminate progress bar has no value', () {
      final bar = progress(null);
      final root = bar.attributes(GaugePart.root);
      expect(root.containsKey('aria-valuenow'), isFalse);
      expect(root.containsKey('aria-valuetext'), isFalse);
      expect(root['data-indeterminate'], '');
      expect(bar.attributes(GaugePart.indicator).containsKey('style'), isFalse);
      expect(bar.reading.status, ProgressStatus.indeterminate);
    });

    test('a progress bar at its maximum is complete', () {
      final bar = progress(100);
      expect(bar.attributes(GaugePart.track)['data-complete'], '');
      expect(bar.reading.status, ProgressStatus.complete);
    });

    test('a value label replaces the formatted value for screen readers', () {
      final bar = GaugeView(
        GaugeOptions(
          kind: GaugeKind.progress,
          value: 3,
          max: 12,
          formattedValueLabel: (reading, formatted) =>
              '${reading.value!.round()} of 12 files ($formatted)',
        ),
      );
      expect(
        bar.attributes(GaugePart.root)['aria-valuetext'],
        '3 of 12 files (25%)',
      );
    });
  });
}
