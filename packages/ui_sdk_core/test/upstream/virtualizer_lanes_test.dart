// Ports of upstream virtualizer-lanes.test.ts, and the lane cases of
// virtualizer-jump-layouts.test.ts.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

const heights = [100.0, 50.0, 50.0, 100.0, 30.0, 80.0];

Virtualizer six({int lanes = 2}) => Virtualizer(
  keys: List.generate(heights.length, (i) => '$i'),
  estimate: (i) => heights[i],
  lanes: lanes,
  overscan: 10,
);

List<(int, int, double)> placed(Virtualizer rows) => [
  for (final item in rows.items)
    (item.index, rows.laneOf(item.index), item.start),
];

void main() {
  test('each row goes in the lane that ends first', () {
    final rows = six();
    expect(placed(rows), [
      (0, 0, 0),
      (1, 1, 0),
      (2, 1, 50),
      (3, 0, 100),
      (4, 1, 100),
      (5, 1, 130),
    ]);
    expect(rows.size, 210);
  });

  test('a list of lanes renders the rows of every lane in view', () {
    final rows = Virtualizer(
      keys: List.generate(1000, (i) => '$i'),
      estimate: (i) => i % 3 == 0 ? 120 : 60,
      lanes: 3,
      overscan: 0,
    )..setViewport(offset: 4000, extent: 200);
    for (final item in rows.items) {
      expect(item.start + item.size, greaterThan(4000 - 120));
      expect(item.start, lessThan(4200));
    }
    for (var lane = 0; lane < 3; lane++) {
      final shown = rows.items.where((row) => rows.laneOf(row.index) == lane);
      expect(shown.first.start, lessThanOrEqualTo(4000));
      expect(shown.last.start + shown.last.size, greaterThanOrEqualTo(4200));
    }
  });

  test('a row measured at another size keeps every row in its lane', () {
    final rows = six()..measure({'0': 20});
    expect(placed(rows), [
      (0, 0, 0),
      (1, 1, 0),
      (2, 1, 50),
      (3, 0, 20),
      (4, 1, 100),
      (5, 1, 130),
    ]);
    expect(rows.size, 210);
  });

  test('rows keep their lane by key when others join or leave', () {
    final rows = six()..measure({'0': 20});
    rows.replaceKeys(['0', '1', '3', '4', '5']);
    expect([for (var i = 0; i < 5; i++) rows.laneOf(i)], [0, 1, 0, 1, 1]);
    rows.replaceKeys([]);
    expect(rows.size, 0);
    expect(rows.items, isEmpty);
  });

  group('above the fold', () {
    late Virtualizer rows;
    late VirtualItem top;
    setUp(() {
      rows = Virtualizer(
        keys: List.generate(1000, (i) => '$i'),
        estimate: (_) => 60,
        lanes: 3,
        overscan: 6,
      );
      // Scrolls down in steps, as a person does, measuring on the way.
      for (var at = 0.0; at <= 3000; at += 100) {
        rows.setViewport(offset: at, extent: 200);
        rows.measure({for (final item in rows.items) item.key: 60});
      }
      top = rows.items.firstWhere((item) => item.start >= rows.offset);
    });
    VirtualItem above(int lane) => rows.items.firstWhere(
      (item) =>
          item.start + item.size <= rows.offset &&
          rows.laneOf(item.index) == lane,
    );
    double shown() =>
        rows.items.firstWhere((item) => item.key == top.key).start -
        rows.offset;

    test('a row that grows keeps the top row in view still', () {
      final before = shown();
      rows.measure({above(rows.laneOf(top.index)).key: 160});
      expect(shown(), before);
      expect(rows.offset, 3100);
    });

    test('a row that grows in another lane leaves the scroller', () {
      final request = rows.scrollRequest;
      rows.measure({above((rows.laneOf(top.index) + 1) % 3).key: 160});
      expect((rows.offset, rows.scrollRequest), (3000, request));
    });

    test('rows in view that grow with it move only the rows after them', () {
      final before = shown();
      rows.measure({above(rows.laneOf(top.index)).key: 160, top.key: 90});
      expect(shown(), before);
      expect(rows.offset, 3100);
    });
  });

  test('a measured row across the top edge that grows leaves the scroller '
      'where it is', () {
    final rows = Virtualizer(
      keys: List.generate(1000, (i) => '$i'),
      estimate: (i) => 60 + (i % 3) * 20,
      lanes: 3,
      overscan: 6,
    )..setViewport(offset: 0, extent: 200);
    rows.setViewport(offset: 3030, extent: 200);
    final across =
        rows.items
            .where((row) => row.start < 3030 && row.start + row.size > 3030)
            .toList()
          ..sort((a, b) => (a.start + a.size).compareTo(b.start + b.size));
    final key = across.first.key;
    rows.measure({key: across.first.size + 1});
    final offset = rows.offset;
    rows.measure({key: 400});
    expect(rows.offset, offset);
    expect(rows.items.firstWhere((row) => row.key == key).size, 400);
  });

  test('a number of lanes below one counts as one lane', () {
    for (final lanes in [0, -2]) {
      final rows = six(lanes: lanes);
      expect((rows.lanes, rows.items.length, rows.size), (1, 6, 410));
    }
  });

  test("measuring rows in a list of lanes doesn't estimate every row "
      'again', () {
    var estimates = 0;
    final rows = Virtualizer(
      keys: List.generate(100000, (i) => 'card-$i'),
      estimate: (_) {
        estimates++;
        return 20;
      },
      lanes: 3,
    )..setViewport(offset: 0, extent: 200);
    final before = estimates;
    for (final item in rows.items.toList()) {
      rows.measure({item.key: 32});
    }
    expect(estimates, before);
  });

  test('a new number of lanes lays the list out again', () {
    final rows = six();
    var changes = 0;
    rows.addListener(() => changes++);
    rows.lanes = 1;
    expect((rows.size, changes), (410, 1));
    expect([for (var i = 0; i < 6; i++) rows.laneOf(i)], everyElement(0));
    rows.lanes = 2;
    expect((rows.size, changes), (210, 2));
    rows.lanes = 2;
    expect(changes, 2);
  });

  test('the last row measured bigger grows the list', () {
    final rows = six();
    expect(rows.size, 210);
    rows.measure({'5': 180});
    expect(rows.size, 310);
  });

  group('a jump in lanes', () {
    late Virtualizer rows;
    void render() {
      final rendered = <String>{};
      while (true) {
        final next = rows.items
            .where((row) => !rendered.contains(row.key))
            .firstOrNull;
        if (next == null) return;
        rendered.add(next.key);
        rows.measure({next.key: 80.0 + (next.index * 7) % 31});
      }
    }

    (double, double) edgesOf(int index) {
      final row = rows.items.firstWhere((row) => row.index == index);
      return (row.start - rows.offset, row.start + row.size - rows.offset);
    }

    setUp(() {
      rows = Virtualizer(
        keys: List.generate(600, (i) => '$i'),
        estimate: (_) => 32,
        lanes: 3,
      )..setViewport(offset: 0, extent: 384);
      render();
    });

    test('to the end follows its row', () {
      rows.scrollToIndex(599, align: VirtualAlign.end);
      render();
      expect(edgesOf(599).$2, 384);
    });

    test('to the start follows its row', () {
      rows.scrollToIndex(300, align: VirtualAlign.start);
      render();
      expect(edgesOf(300).$1, 0);
    });

    test('follows its row when one before it in its lane resizes', () {
      rows.scrollToIndex(300, align: VirtualAlign.end);
      render();
      final before = rows.items.lastWhere(
        (row) => row.index < 300 && rows.laneOf(row.index) == rows.laneOf(300),
      );
      rows.measure({before.key: 200});
      expect(edgesOf(300).$2, 384);
    });
  });
}
