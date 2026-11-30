import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('meter preserves reading and clamps its displayed value', () {
    final g = GaugeReading.meter(120, min: 20, max: 80);
    expect(g.value, 120);
    expect(g.bounded, 80);
    expect(g.percentText, '100%');
    expect(GaugeReading.meter(double.nan, min: 20).value, 20);
  });
  test('progress distinguishes an unknown value and a collapsed range', () {
    expect(GaugeReading.progress(null).fraction, isNull);
    expect(
      GaugeReading.progress(10, min: 10, max: 5).status,
      ProgressStatus.complete,
    );
    expect(GaugeReading.progress(8, min: 10, max: 5).fraction, 0);
  });
}
