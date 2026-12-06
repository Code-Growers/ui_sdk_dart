import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of upstream virtualizer-measure-cost.test.ts: a 400px scroller whose
/// rows estimate 20px and measure 32px. Dart's [Virtualizer] takes its keys
/// as a list rather than a per-index key callback, so the per-row cost the
/// first case counts is the estimate callback, which a measurement must not
/// run again for every row.
void main() {
  ({Virtualizer rows, int Function() estimates}) setup(int count) {
    var estimates = 0;
    final rows = Virtualizer(
      keys: List.generate(count, (i) => 'line-$i'),
      estimate: (_) {
        estimates++;
        return 20;
      },
    )..setViewport(offset: 0, extent: 400);
    return (rows: rows, estimates: () => estimates);
  }

  test("measuring a row doesn't read every row's key again", () {
    final (:rows, :estimates) = setup(100000);
    final items = List.of(rows.items);
    final before = estimates();
    for (final item in items) {
      rows.measure({'line-${item.index}': 32});
    }
    expect((estimates() - before) / items.length, lessThan(1000));
    expect(estimates(), before);
  });

  test('rows after a measured one move by its new size', () {
    final (:rows, estimates: _) = setup(1000);
    rows.measure({'line-0': 32});
    final after = rows.items;
    expect(after[1].start, 32);
    expect(after[2].start, 52);
    rows.measure({'line-1': 32});
    expect(rows.items[2].start, 64);
    expect(rows.size, 32 * 2 + 20 * 998);
  });
}
