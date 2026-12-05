import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the controller side of the pinned upstream virtualizer-find.test.ts
/// cases. The stand-in layers live in the Jaspr SdkVirtualList.
void main() {
  /// 1000 rows of 20px in a 100px scroller.
  Virtualizer list() => Virtualizer(
    keys: List.generate(1000, (i) => 'row-$i'),
    estimate: (_) => 20,
    overscan: 2,
  )..setViewport(offset: 0, extent: 100);

  group('findable rows', () {
    test(
      'a match scrolls the list to the row, marks it found, then moves its stand-in into the row',
      () {
        final rows = list();
        // Row 500 starts at 10000px; centered in 100px of scroller.
        expect(rows.reveal(500), 9960);
        expect(rows.offset, 9960);
        expect(rows.items.singleWhere((item) => item.found).index, 500);
        // Out of view again, nothing is found.
        rows.setViewport(offset: 0, extent: 100);
        expect(rows.items.any((item) => item.found), isFalse);
      },
    );

    test(
      'pressing in the list ends the found row and puts its stand-in back',
      () {
        final rows = list();
        rows.reveal(300);
        var notified = 0;
        rows.addListener(() => notified++);
        rows.clearFound();
        expect(rows.items.any((item) => item.found), isFalse);
        expect(notified, 1);
      },
    );
  });
}
