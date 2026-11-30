import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'measurements follow keys, focus can stay mounted and pagination fires once per count',
    () async {
      var end = 0;
      final keys = List.generate(100, (i) => 'item-$i');
      final c = Virtualizer(
        keys: keys,
        estimate: (_) => 20,
        overscan: 1,
        endThreshold: 0,
        onEnd: () => end++,
      );
      c.setViewport(offset: 0, extent: 60);
      expect(c.items.map((r) => r.index), [0, 1, 2, 3]);
      c.measure({'item-1': 40});
      expect(c.size, 2020);
      c.focusKey('item-0');
      c.scrollToIndex(99, align: VirtualAlign.end);
      expect(c.items.first.index, 0);
      expect(c.items.last.index, 99);
      await Future<void>.delayed(Duration.zero);
      expect(end, 1);
      c.reveal(10);
      expect(c.items.singleWhere((row) => row.found).index, 10);
      c.setViewport(offset: 0, extent: 60);
      expect(c.items.any((row) => row.found), false);
      c.replaceKeys(keys.reversed);
      expect(c.offsetFor(98, align: VirtualAlign.start), 1960);
      expect(c.size, 2020);
      c.dispose();
    },
  );
}
