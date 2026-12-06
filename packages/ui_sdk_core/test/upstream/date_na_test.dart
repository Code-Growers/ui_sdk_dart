import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream date.test.ts cases once listed as N/A. Dart always reads
/// week starts from its own CLDR table, the fallback upstream takes on
/// engines without Intl.Locale week info.
void main() {
  test("engines without week info fall back to CLDR's regions", () {
    expect(firstDayOfWeek('en-CA'), 0);
    expect(firstDayOfWeek('fr-FR'), 1);
    expect(firstDayOfWeek('fa-IR'), 6);
    expect(firstDayOfWeek('dv-MV'), 5);
    expect(firstDayOfWeek('ja'), 0);
  });
}
