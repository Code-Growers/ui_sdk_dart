import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

TrackSpan<String> span(
  String id,
  double start,
  double end, {
  String track = 'a',
}) => TrackSpan(
  id: id,
  track: track,
  start: start,
  end: end,
  data: id.toUpperCase(),
);

void main() {
  test(
    'tracks stack connected overlaps, reuse lanes and keep input order on ties',
    () {
      final a = span('first', 0, 4), b = span('second', 0, 4);
      final spans = [
        span('short', 0, 1),
        a,
        b,
        span('bridge', 3, 6),
        span('last', 5, 7),
        span('touching', 7, 8),
        span('isolated', 0, 20, track: 'b'),
      ];
      final layout = stackSpans(spans);
      expect(layout, {
        'first': (lane: 0, lanes: 3),
        'second': (lane: 1, lanes: 3),
        'short': (lane: 2, lanes: 3),
        'bridge': (lane: 2, lanes: 3),
        'last': (lane: 0, lanes: 3),
        'touching': (lane: 0, lanes: 1),
        'isolated': (lane: 0, lanes: 1),
      });
      expect(spans.first.id, 'short');
      expect(stackSpans(<TrackSpan<String>>[]), isEmpty);
    },
  );
  test(
    'availability ignores the original, other tracks and touching endpoints',
    () {
      final a = span('meeting', 10, 20), b = span('break', 20, 25);
      final entries = [a, b, span('other', 10, 20, track: 'b')];
      expect(isSpanFree(entries, a), true);
      expect(isSpanFree(entries, a.copyWith(end: 20.01)), false);
      final moved = a.copyWith(track: 'b', start: 20, end: 30);
      expect(moved.data, 'MEETING');
      expect(isSpanFree(entries, moved), true);
    },
  );

  test('many overlapping spans take the first free lane', () {
    final watch = Stopwatch()..start();
    final result = stackSpans([
      for (var i = 0; i < 150000; i++)
        TrackSpan(id: '$i', track: 'a', start: i / 1, end: 1e6 - i),
    ]);
    expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
    expect(result['149999'], (lane: 149999, lanes: 150000));

    // The same lanes as looking through them in order.
    final random = math.Random(7);
    final spans = [
      for (var i = 0; i < 400; i++)
        () {
          final start = random.nextInt(300).toDouble();
          return TrackSpan(
            id: '$i',
            track: 'a',
            start: start,
            end: start + random.nextInt(9),
          );
        }(),
    ];
    final lanes = stackSpans(spans);
    final sorted = [...spans.indexed]
      ..sort((a, b) {
        final start = a.$2.start.compareTo(b.$2.start);
        if (start != 0) return start;
        final end = b.$2.end.compareTo(a.$2.end);
        return end != 0 ? end : a.$1.compareTo(b.$1);
      });
    final ends = <double>[];
    var groupEnd = double.negativeInfinity;
    for (final (_, span) in sorted) {
      if (span.start >= groupEnd) ends.clear();
      var lane = ends.indexWhere((end) => end <= span.start);
      if (lane < 0) {
        lane = ends.length;
        ends.add(0);
      }
      ends[lane] = span.end;
      groupEnd = math.max(groupEnd, span.end);
      expect(lanes[span.id]!.lane, lane, reason: span.id);
    }
  });
}
