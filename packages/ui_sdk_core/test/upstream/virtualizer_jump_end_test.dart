// Ports of upstream virtualizer-jump-end.test.ts.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  late Virtualizer rows;
  late Set<String> rendered;

  void setup({List<String>? keys}) {
    rows = Virtualizer(
      keys: keys ?? List.generate(2000, (i) => 'row-$i'),
      estimate: (_) => 32,
    )..setViewport(offset: 0, extent: 384);
    addTearDown(rows.dispose);
    rendered = {};
  }

  // Rows estimated at 32px that measure 95px, each measured as it renders.
  void render() {
    while (true) {
      final next = rows.items
          .where((row) => !rendered.contains(row.key))
          .firstOrNull;
      if (next == null) return;
      rendered.add(next.key);
      rows.measure({next.key: 95});
    }
  }

  (double, double) edgesOf(int index) {
    final row = rows.items.firstWhere((row) => row.index == index);
    return (row.start - rows.offset, row.start + row.size - rows.offset);
  }

  test('scrollToIndex reaches the last row when the rows measure bigger than '
      'their estimate', () {
    setup();
    render();
    rows.scrollToIndex(1999);
    render();
    expect(rows.items.last.index, 1999);
    expect(edgesOf(1999).$2, 384);
  });

  test('scrollToIndex keeps its row at the end as the rows in view above it '
      'measure', () {
    setup();
    rows.scrollToIndex(1000, align: VirtualAlign.end);
    render();
    expect(edgesOf(1000).$2, 384);
  });

  test(
    'scrollToIndex keeps its row centered as the rows around it measure',
    () {
      setup();
      rows.scrollToIndex(1000, align: VirtualAlign.center);
      render();
      final (start, end) = edgesOf(1000);
      expect((start + end) / 2, 192);
    },
  );

  test('a scroll after the jump stops following its row', () {
    setup();
    rows.scrollToIndex(1000, align: VirtualAlign.start);
    render();
    final jumped = rows.offset;
    rows.setViewport(offset: jumped - 1000, extent: 384);
    render();
    expect(rows.offset, lessThan(jumped - 500));
  });

  test('a scroll in steps under a pixel stops following its row', () {
    setup();
    rows.scrollToIndex(1000, align: VirtualAlign.start);
    render();
    final jumped = rows.offset;
    for (var i = 1; i <= 8; i++) {
      rows.setViewport(offset: jumped - i * .5, extent: 384);
    }
    // A row in view above the jump's row grows.
    final above = rows.items.lastWhere((row) => row.index < 1000);
    rows.measure({above.key: 120});
    final row = rows.items.firstWhere((row) => row.index == 1000);
    expect(row.start - rows.offset, isNot(0));
  });

  test('a rounded offset the scroller reports keeps the jump', () {
    setup();
    rows.scrollToIndex(1000, align: VirtualAlign.end);
    rows.setViewport(offset: rows.offset + .4, extent: 384);
    render();
    expect(edgesOf(1000).$2, 384);
  });

  test('a jump follows its row by key when the rows sort', () {
    final keys = List.generate(2000, (i) => 'row-$i');
    setup(keys: keys);
    rows.scrollToIndex(1000, align: VirtualAlign.start);
    render();
    rows.replaceKeys(keys.reversed);
    render();
    final row = rows.items.firstWhere((row) => row.key == 'row-1000');
    expect(row.index, 999);
    expect(row.start - rows.offset, 0);
  });

  test('a jump ends when its row leaves the list', () {
    final keys = List.generate(2000, (i) => 'row-$i');
    setup(keys: keys);
    rows.scrollToIndex(1000, align: VirtualAlign.start);
    render();
    final offset = rows.offset;
    rows.replaceKeys(keys.where((key) => key != 'row-1000'));
    expect(rows.offset, offset);
  });

  test('a second scrollToIndex to the row the jump aims at keeps following '
      'it', () {
    setup();
    rows.scrollToIndex(1999);
    rows.scrollToIndex(1999);
    render();
    expect(edgesOf(1999).$2, 384);
  });

  test('input on the list stops the jump', () {
    setup();
    rows.scrollToIndex(1000, align: VirtualAlign.end);
    rows.clearFound();
    render();
    final row = rows.items.where((row) => row.index == 1000).firstOrNull;
    expect(row == null || row.start + row.size - rows.offset != 384, true);
  });
}
