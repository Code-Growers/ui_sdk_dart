import 'dart:collection';

/// A half-open interval on a named track. Applications can keep event or
/// booking data with the interval while it moves between tracks.
class TrackSpan<T> {
  const TrackSpan({
    required this.id,
    required this.track,
    required this.start,
    required this.end,
    this.data,
  }) : assert(start <= end);
  final String id, track;
  final double start, end;
  final T? data;

  TrackSpan<T> copyWith({String? track, double? start, double? end}) =>
      TrackSpan(
        id: id,
        track: track ?? this.track,
        start: start ?? this.start,
        end: end ?? this.end,
        data: data,
      );
}

typedef SpanLane = ({int lane, int lanes});

/// Spans on the same track share a lane count while they overlap, even when
/// connected through a third span. An end touching the next start frees a lane.
Map<String, SpanLane> stackSpans<T>(Iterable<TrackSpan<T>> spans) {
  final tracks = <String, List<(int, TrackSpan<T>)>>{};
  for (final entry in spans.indexed) {
    (tracks[entry.$2.track] ??= []).add(entry);
  }
  final result = <String, SpanLane>{};
  for (final track in tracks.values) {
    track.sort((a, b) {
      final start = a.$2.start.compareTo(b.$2.start);
      if (start != 0) return start;
      final end = b.$2.end.compareTo(a.$2.end);
      return end != 0 ? end : a.$1.compareTo(b.$1);
    });
    // Lanes in use by when they end, and the free ones by number.
    final busy = SplayTreeSet<(double, int)>((a, b) {
      final end = a.$1.compareTo(b.$1);
      return end != 0 ? end : a.$2.compareTo(b.$2);
    });
    final free = SplayTreeSet<int>(), group = <(String, int)>[];
    var lanes = 0;
    var groupEnd = double.negativeInfinity;
    void finishGroup() {
      for (final (id, lane) in group) {
        result[id] = (lane: lane, lanes: lanes);
      }
      group.clear();
      busy.clear();
      free.clear();
      lanes = 0;
    }

    for (final (_, span) in track) {
      if (span.start >= groupEnd) finishGroup();
      while (busy.isNotEmpty && busy.first.$1 <= span.start) {
        final ended = busy.first;
        busy.remove(ended);
        free.add(ended.$2);
      }
      final lane = free.isEmpty ? lanes++ : free.first;
      free.remove(lane);
      busy.add((span.end, lane));
      group.add((span.id, lane));
      if (span.end > groupEnd) groupEnd = span.end;
    }
    finishGroup();
  }
  return result;
}

/// Tests a proposed span against its neighbors, ignoring its previous position.
bool isSpanFree<T>(Iterable<TrackSpan<T>> spans, TrackSpan<T> proposed) =>
    spans.every(
      (span) =>
          span.id == proposed.id ||
          span.track != proposed.track ||
          span.end <= proposed.start ||
          span.start >= proposed.end,
    );
