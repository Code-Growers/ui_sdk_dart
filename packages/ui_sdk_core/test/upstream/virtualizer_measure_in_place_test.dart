import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of upstream virtualizer-measure-in-place.test.ts. A renderer writes
/// its scroller when [Virtualizer.scrollRequest] moves, and a write of the
/// offset it already has would end a smooth scroll in WebKit.
void main() {
  Virtualizer measureAbove(double height, {int lanes = 1}) {
    final rows = Virtualizer(
      keys: List.generate(1000, (i) => 'row-$i'),
      estimate: (_) => 37,
      overscan: 4,
      lanes: lanes,
    )..setViewport(offset: 3700, extent: 200);
    // A row in view measured, so the next scroll counts as moving, not landing.
    final inView = rows.items.firstWhere((item) => item.start >= 3700);
    rows.measure({'row-${inView.index}': 37});
    rows.setViewport(offset: 3701, extent: 200);
    final before = rows.scrollRequest;
    final above = rows.items.firstWhere(
      (item) => item.start + item.size <= 3701,
    );
    rows.measure({'row-${above.index}': height});
    expect(rows.scrollRequest - before, height == 37 ? 0 : 1);
    return rows;
  }

  for (final lanes in [1, 2]) {
    test(
      'a row above the view measured at its estimate leaves the scroller alone (lanes=$lanes)',
      () => expect(measureAbove(37, lanes: lanes).offset, 3701),
    );
  }

  test(
    "a row above the view that measures taller keeps what's in view still",
    () => expect(measureAbove(50).offset, 3714),
  );
}
