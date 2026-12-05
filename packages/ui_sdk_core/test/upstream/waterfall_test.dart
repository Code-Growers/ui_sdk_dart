import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream waterfall.test.ts cases. Upstream's time
/// helpers map to [WaterfallController.range], `placement`, `ticks` and
/// `timeLabel`, and its row attributes to [WaterfallRow] and the controller.
List<WaterfallSpan> items() => [
  WaterfallSpan(
    'page',
    'GET /',
    0,
    1000,
    children: [
      WaterfallSpan('css', 'GET /app.css', 100, 200),
      WaterfallSpan(
        'js',
        'GET /app.js',
        100,
        500,
        children: [WaterfallSpan('api', 'GET /api/user', 600, 300)],
      ),
    ],
  ),
  WaterfallSpan('font', 'GET /font.woff2', 1000, 1000),
];

void main() {
  group('time axis', () {
    test('the range runs from the earliest start to the latest end', () {
      expect(WaterfallController(items()).range, (start: 0.0, end: 2000.0));
      expect(WaterfallController(const []).range, (start: 0.0, end: 0.0));
    });

    test('a span is placed as a share of the range, clamped to its edges', () {
      final c = WaterfallController(const []);
      c.setRange((start: 0, end: 2000));
      expect(c.placement(WaterfallSpan('a', 'A', 500, 500)), (
        start: 25.0,
        size: 25.0,
      ));
      expect(c.placement(WaterfallSpan('b', 'B', 3000, 10)), (
        start: 100.0,
        size: 0.0,
      ));
      c.setRange((start: 500, end: 1500));
      expect(c.placement(WaterfallSpan('c', 'C', 0, 1000)), (
        start: 0.0,
        size: 50.0,
      ));
    });

    test('ticks a step apart read differently, however late the range', () {
      List<String> labels(WaterfallRange range) {
        final c = WaterfallController(const [], locale: 'en-US', range: range);
        return c.ticks(6).map((t) => t.label).toList();
      }

      expect(labels((start: 5000, end: 5004)), [
        '5 sec',
        '5.001 sec',
        '5.002 sec',
        '5.003 sec',
      ]);
      expect(labels((start: 120000, end: 120050)), [
        '2 min',
        '2.0002 min',
        '2.0003 min',
        '2.0005 min',
        '2.0007 min',
      ]);
    });

    test('ticks fall on round times and never pass the limit', () {
      List<double> times(double start, double end, int max) =>
          WaterfallController(
            const [],
            range: (start: start, end: end),
          ).ticks(max).map((t) => t.time).toList();
      expect(times(0, 2000, 6), [0, 500, 1000, 1500]);
      expect(times(0, 1, 6), [0, 0.2, 0.4, 0.6, 0.8]);
      expect(times(120, 980, 4), [200, 400, 600]);
      expect(times(120, 980, 2), [500]);
      expect(times(0, 820, 6), [0, 200, 400, 600]);
      expect(times(0, 920, 6), [0, 200, 400, 600]);
      for (final max in [2, 3, 5, 8]) {
        expect(times(0, 12345, max).length, lessThanOrEqualTo(max));
      }
    });

    test('times read in milliseconds, seconds or minutes', () {
      final c = WaterfallController(const [], locale: 'en-US');
      expect(c.timeLabel(340), '340 ms');
      expect(c.timeLabel(1250), '1.25 sec');
      expect(c.timeLabel(90000), '1.5 min');
      expect(c.timeLabel(500, scale: 2000), '0.5 sec');
      final custom = WaterfallController(
        const [],
        format: (ms) => '${ms.round()}ms',
      );
      expect(custom.timeLabel(5), '5ms');
    });
  });

  group('waterfall rows', () {
    test(
      'rows render their level, place, expansion and placement on the server',
      () {
        final c = WaterfallController(items(), expanded: ['page']);
        final page = c.rowOf('page')!;
        expect((page.level, page.position, page.siblings), (1, 1, 2));
        expect(c.isExpanded('page'), isTrue);
        expect(c.selected, isNull);
        expect(c.active, 'page');
        expect(c.placement(page.span), (start: 0.0, size: 50.0));
        final js = c.rowOf('js')!;
        expect((js.level, js.position, js.siblings), (2, 2, 2));
        expect(c.isExpanded('js'), isFalse);
        final shown = c.rows.map((r) => r.span.value);
        expect(shown, isNot(contains('api')));
        expect(shown, contains('css'));
      },
    );

    test(
      "the bar names the span's start and duration, in a label of your own too",
      () {
        final api = WaterfallController(items()).rowOf('api')!.span;
        expect(
          WaterfallController(items()).barLabel(api),
          'Starts at 600 ms, lasts 300 ms',
        );
        final custom = WaterfallController(
          items(),
          barLabelBuilder: (span, start, duration) =>
              '${span.label} $start $duration',
        );
        expect(custom.barLabel(api), 'GET /api/user 600 ms 300 ms');
      },
    );

    test('a range of your own moves every bar', () {
      final c = WaterfallController(items(), range: (start: 500, end: 1000));
      expect(c.placement(c.rowOf('api')!.span), (start: 20.0, size: 60.0));
      expect(c.range, (start: 500.0, end: 1000.0));
    });

    test('the axis follows a range changed in place', () {
      final c = WaterfallController(items(), range: (start: 0, end: 1000));
      expect(c.ticks(3).map((t) => t.time), [0, 500]);
      c.setRange((start: 0, end: 100));
      expect(c.ticks(3).map((t) => t.time), [0, 50]);
    });

    test('the visible rows follow the expanded spans', () {
      final c = WaterfallController(items(), expanded: ['page', 'js']);
      expect(
        [
          for (final (index, row) in c.rows.indexed)
            [row.span.value, row.level, index],
        ],
        [
          ['page', 1, 0],
          ['css', 2, 1],
          ['js', 2, 2],
          ['api', 3, 3],
          ['font', 1, 4],
        ],
      );
    });

    test('the controller expands, collapses and selects', () {
      final c = WaterfallController(items());
      expect(c.expandAll(), isTrue);
      expect(c.expanded, ['page', 'js']);
      expect(c.collapse('js'), isTrue);
      expect(c.isExpanded('js'), isFalse);
      expect(c.collapse('css'), isFalse);
      expect(c.setValue('api'), isTrue);
      expect(c.selected, 'api');
    });
  });
}
