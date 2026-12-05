import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of the pinned upstream gauge-value-hidden.test.ts case.
void main() {
  test(
    'the visible value of a progress bar and a meter is hidden from screen readers',
    () {
      for (final value in [0.0, 40.0, null]) {
        final view = GaugeView(
          GaugeOptions(kind: GaugeKind.progress, value: value),
        );
        expect(view.attributes(GaugePart.value)['aria-hidden'], 'true');
      }
      final meter = GaugeView(
        const GaugeOptions(kind: GaugeKind.meter, value: 40),
      );
      expect(meter.attributes(GaugePart.value)['aria-hidden'], 'true');
    },
  );
}
