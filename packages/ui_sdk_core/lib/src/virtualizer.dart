import 'dart:async';
import 'dart:math' as math;
import 'controller.dart';

enum VirtualAlign { auto, start, center, end }

typedef VirtualItem = ({
  int index,
  String key,
  double start,
  double size,
  bool found,
});

/// Where the rows of a list with lanes sit. A row keeps its lane as rows
/// measure, so a measurement moves only the rows after it in its lane.
class _Lanes {
  _Lanes(int count)
    : of = List.filled(count, 0),
      before = List.filled(count, -1),
      extents = List.filled(count, 0.0),
      reach = List.filled(count, 0.0),
      lowest = List.filled(count, 0.0);

  /// Each row's lane, and the row before it in that lane, or -1.
  final List<int> of, before;

  /// Each row's extent, the furthest any row up to it ends, and the lowest
  /// start from it on.
  final List<double> extents, reach, lowest;

  /// Places the rows from [first] on again, in their lanes, and writes where
  /// they start, and then where the longest lane ends, to [starts].
  void settle(List<double> starts, int first) {
    final count = of.length;
    for (var i = first; i < count; i++) {
      final previous = before[i];
      starts[i] = previous < 0 ? 0 : starts[previous] + extents[previous];
      reach[i] = math.max(i == 0 ? 0 : reach[i - 1], starts[i] + extents[i]);
    }
    if (count > 0) starts[count] = reach[count - 1];
    for (var i = count - 1; i >= 0; i--) {
      lowest[i] = i == count - 1
          ? starts[i]
          : math.min(starts[i], lowest[i + 1]);
    }
  }
}

/// A one-dimensional measured list. Geometry is independent of scroll direction.
///
/// With [lanes], the rows fill that many columns side by side, or rows when
/// the list scrolls sideways, like a masonry grid. Each row goes in the lane
/// that ends first and keeps it by key as rows measure.
class Virtualizer with ControllerNotifications {
  Virtualizer({
    required Iterable<String> keys,
    required this.estimate,
    this.overscan = 4,
    this.endThreshold = 10,
    this.scrollMargin = 0,
    this.onEnd,
    int lanes = 1,
  }) : _laneCount = math.max(1, lanes) {
    if (overscan < 0 || endThreshold < 0 || !scrollMargin.isFinite) {
      throw ArgumentError('Invalid virtual window');
    }
    replaceKeys(keys);
  }
  final double Function(int index) estimate;
  final int overscan, endThreshold;
  final double scrollMargin;
  final void Function()? onEnd;
  List<String> _keys = const [];
  List<String> get keys => _keys;
  Map<String, int> _indexByKey = {};
  final _measured = <String, double>{};
  List<double> _starts = [0];

  /// The extent of every row together. With [lanes], of the longest lane.
  double get size => _starts.last;

  int _laneCount;
  _Lanes? _lanes;
  Map<String, int> _laneByKey = {};

  /// How many lanes the rows fill. A new number lays every row out again. One
  /// below 1, like a width divided before the list has one, counts as 1.
  int get lanes => _laneCount;
  set lanes(int value) {
    final next = math.max(1, value);
    if (next == _laneCount) return;
    _laneCount = next;
    _laneByKey = {};
    _starts = _layout(_keys);
    _realign();
    _update(layoutChanged: true);
  }

  /// The lane row [index] sits in, from zero.
  int laneOf(int index) {
    RangeError.checkValidIndex(index, _keys);
    return _lanes?.of[index] ?? 0;
  }

  double _extentAt(int index) =>
      _lanes?.extents[index] ?? _starts[index + 1] - _starts[index];
  double _endAt(int index) => _lanes == null
      ? _starts[index + 1]
      : _starts[index] + _lanes!.extents[index];

  // The rows rendered around the viewport, without those kept or focused.
  int _windowFrom = 0, _windowTo = -1;
  double _offset = 0, _viewport = 0;
  String? _found, _focused;
  int _scrollRequest = 0;
  bool _landedOnEstimates = false;

  /// The row the last jump aimed at, the edge it aligned to and the offset
  /// that put it there. The offset follows the row as rows measure, until
  /// someone scrolls.
  ({String key, VirtualAlign align, double at})? _jump;
  String? get focusedKey => _focused;
  int get scrollRequest => _scrollRequest;
  double get offset => _offset;
  void focusKey(String? key) {
    if (_focused == key) return;
    _focused = key;
    _update();
  }

  /// Scrolls row [index] into view. The row stays where it was put as the rows
  /// around it measure, until a scroll or [clearFound].
  void scrollToIndex(int index, {VirtualAlign align = VirtualAlign.auto}) {
    final offset = offsetFor(index, align: align), key = _keys[index];
    final edge = _edgeFor(index, align);
    if (edge != null) {
      _jump = (key: key, align: edge, at: offset);
    } else if (_jump?.key != key) {
      _jump = null;
    }
    _offset = offset;
    _landedOnEstimates = _unmeasuredViewport();
    _scrollRequest++;
    _update(layoutChanged: true);
  }

  /// Puts the row of the last jump back where it aimed.
  void _realign() {
    final jump = _jump;
    if (jump == null) return;
    final index = _indexByKey[jump.key];
    if (index == null) {
      _jump = null;
      return;
    }
    final offset = offsetFor(index, align: jump.align);
    _jump = (key: jump.key, align: jump.align, at: offset);
    if (_offset == offset) return;
    _offset = offset;
    _scrollRequest++;
  }

  Set<String> _keep = {};
  int _endedAt = -1;
  bool _disposed = false;
  List<VirtualItem> _items = const [];
  List<VirtualItem> get items => _items;

  void replaceKeys(Iterable<String> keys) {
    final next = List<String>.unmodifiable(keys);
    final indexes = {for (final (i, key) in next.indexed) key: i};
    if (indexes.length != next.length) {
      throw ArgumentError('Virtual row keys must be unique.');
    }
    final starts = _layout(next);
    _keys = next;
    _indexByKey = indexes;
    _starts = starts;
    _keep.removeWhere((key) => !indexes.containsKey(key));
    _measured.removeWhere((key, _) => !indexes.containsKey(key));
    _landedOnEstimates = false;
    if (!indexes.containsKey(_found)) _found = null;
    _realign();
    _update(layoutChanged: true);
  }

  List<double> _layout(List<String> keys) {
    double extentOf(int i) {
      final extent = _measured[keys[i]] ?? estimate(i);
      if (!extent.isFinite || extent <= 0) {
        throw ArgumentError.value(extent, 'row extent');
      }
      return extent;
    }

    if (_laneCount == 1) {
      final starts = <double>[0];
      for (var i = 0; i < keys.length; i++) {
        starts.add(starts.last + extentOf(i));
      }
      _lanes = null;
      return starts;
    }
    final next = _Lanes(keys.length), kept = <String, int>{};
    final ends = List.filled(_laneCount, 0.0);
    final last = List.filled(_laneCount, -1);
    for (final (i, key) in keys.indexed) {
      var lane = _laneByKey[key];
      if (lane == null) {
        lane = 0;
        for (var other = 1; other < _laneCount; other++) {
          if (ends[other] < ends[lane!]) lane = other;
        }
      }
      kept[key] = next.of[i] = lane!;
      next.before[i] = last[lane];
      last[lane] = i;
      ends[lane] += next.extents[i] = extentOf(i);
    }
    final starts = List.filled(keys.length + 1, 0.0);
    next.settle(starts, 0);
    _lanes = next;
    _laneByKey = kept;
    return starts;
  }

  void measure(Map<String, double> sizes) {
    final deltas = <int, double>{}, deltasAbove = <int, double>{};
    var first = _keys.length;
    var anchorShift = 0.0;
    for (final entry in sizes.entries) {
      final index = _indexByKey[entry.key], size = entry.value;
      if (index == null ||
          !size.isFinite ||
          size <= 0 ||
          size == _measured[entry.key]) {
        continue;
      }
      final firstMeasurement = !_measured.containsKey(entry.key);
      _measured[entry.key] = size;
      final delta = size - _extentAt(index);
      if (delta == 0) continue;
      // A row above the top moves what's in view, so the offset moves with it.
      // A measured row across the top grows at its end, below the top, like
      // content opening inside it.
      final above = firstMeasurement
          ? _starts[index] + scrollMargin < _offset && !_landedOnEstimates
          : _endAt(index) + scrollMargin <= _offset;
      if (_viewport > 0 && above) {
        anchorShift += delta;
        deltasAbove[index] = delta;
      }
      deltas[index] = delta;
      first = math.min(first, index);
    }
    if (deltas.isEmpty) return;
    if (_lanes case final lanes?) {
      anchorShift = _measureLanes(lanes, deltas, deltasAbove, first);
    } else {
      // Each changed extent shifts the starts after it, including the total.
      var shift = 0.0;
      for (var i = first; i < _keys.length; i++) {
        shift += deltas[i] ?? 0;
        _starts[i + 1] += shift;
      }
    }
    if (_jump != null) {
      _realign();
    } else if (anchorShift != 0) {
      final adjusted = (_offset + anchorShift)
          .clamp(0, math.max(0.0, size + scrollMargin - _viewport))
          .toDouble();
      if (_offset != adjusted) {
        _offset = adjusted;
        _scrollRequest++;
      }
    }
    _update(layoutChanged: true);
  }

  /// Applies measured [deltas] to the lanes and returns how far those of the
  /// rows [above] the viewport moved the top row in view, which sits in one
  /// lane and so moves only with that lane.
  double _measureLanes(
    _Lanes lanes,
    Map<int, double> deltas,
    Map<int, double> above,
    int first,
  ) {
    var shift = 0.0;
    final top = above.isEmpty ? -1 : _topRow();
    if (top >= 0) {
      final was = _starts[top];
      above.forEach((index, delta) => lanes.extents[index] += delta);
      lanes.settle(_starts, first);
      shift = _starts[top] - was;
    }
    deltas.forEach((index, delta) {
      if (top < 0 || !above.containsKey(index)) lanes.extents[index] += delta;
    });
    if (top < 0 || deltas.length > above.length) lanes.settle(_starts, first);
    return shift;
  }

  /// The rendered row that starts nearest below the top of the viewport.
  int _topRow() {
    final top = _offset - scrollMargin;
    var found = -1;
    for (var i = _windowFrom; i <= _windowTo; i++) {
      if (_starts[i] >= top && (found < 0 || _starts[i] < _starts[found])) {
        found = i;
      }
    }
    return found;
  }

  void setViewport({required double offset, required double extent}) {
    if (!offset.isFinite || !extent.isFinite || extent < 0) {
      throw ArgumentError('Invalid viewport');
    }
    if (_offset == offset && _viewport == extent) return;
    final moved = _viewport > 0 && _offset != offset;
    // A scroll the jump didn't make ends it, also one in tiny steps. Browsers
    // round the offset.
    if (_jump case final jump? when (jump.at - offset).abs() >= 1) _jump = null;
    _offset = offset;
    _viewport = extent;
    if (moved) _landedOnEstimates = _unmeasuredViewport();
    _update();
  }

  bool _unmeasuredViewport() {
    if (_keys.isEmpty || _viewport == 0) return false;
    final start = _at(math.max(0, _offset - scrollMargin));
    final end = _offset + _viewport - scrollMargin;
    for (
      var index = start;
      index < _keys.length && (_lanes?.lowest ?? _starts)[index] < end;
      index++
    ) {
      if (_measured.containsKey(_keys[index])) return false;
    }
    return true;
  }

  void keep(Iterable<String> keys) {
    _keep = keys.toSet();
    _update();
  }

  /// The edge [align] puts a row at, or null where `auto` leaves it in view.
  VirtualAlign? _edgeFor(int index, VirtualAlign align) {
    if (align != VirtualAlign.auto) return align;
    if (_starts[index] < _offset) return VirtualAlign.start;
    return _endAt(index) + scrollMargin > _offset + _viewport
        ? VirtualAlign.end
        : null;
  }

  double offsetFor(int index, {VirtualAlign align = VirtualAlign.auto}) {
    RangeError.checkValidIndex(index, _keys);
    final start = _starts[index] + scrollMargin,
        end = _endAt(index) + scrollMargin;
    // Rows show below [scrollMargin], like under a sticky header, so a row
    // aligns within what shows past it.
    final target = switch (_edgeFor(index, align)) {
      VirtualAlign.start => start - scrollMargin,
      VirtualAlign.end => end - _viewport,
      VirtualAlign.center => (start + end - _viewport - scrollMargin) / 2,
      _ => _offset,
    };
    return target
        .clamp(0, math.max(0.0, size + scrollMargin - _viewport))
        .toDouble();
  }

  /// Scrolls a find-in-page match to the middle of the viewport and marks it
  /// found until it leaves the rendered range or [clearFound] is called.
  double reveal(int index) {
    final offset = offsetFor(index, align: VirtualAlign.center);
    _found = _keys[index];
    _jump = (key: _keys[index], align: VirtualAlign.center, at: offset);
    _offset = offset;
    _landedOnEstimates = _unmeasuredViewport();
    _scrollRequest++;
    _update(layoutChanged: true);
    return offset;
  }

  /// Clears the found mark and lets go of the row the last jump aimed at. A
  /// renderer calls this when someone presses a key or a pointer on the list.
  void clearFound() {
    _jump = null;
    if (_found != null) {
      _found = null;
      _update();
    }
  }

  /// The first row that ends past [at]. With lanes, the first that any row up
  /// to it reaches past [at].
  int _at(double at) {
    var low = 0, high = _keys.length - 1;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if ((_lanes?.reach[middle] ?? _starts[middle + 1]) <= at) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  void _update({bool layoutChanged = false}) {
    if (_disposed) return;
    final indexes = <int>{};
    _windowFrom = 0;
    _windowTo = -1;
    if (_keys.isNotEmpty) {
      final start = _at(math.max(0, _offset - scrollMargin));
      var end = start;
      // With lanes, the rows go on while any row after starts in view.
      while (end < _keys.length - 1 &&
          (_lanes?.lowest ?? _starts)[end + 1] <
              _offset - scrollMargin + _viewport) {
        end++;
      }
      _windowFrom = math.max(0, start - overscan);
      _windowTo = math.min(end + overscan, _keys.length - 1);
      for (var i = _windowFrom; i <= _windowTo; i++) {
        indexes.add(i);
      }
      for (final key in {..._keep, ?_focused}) {
        final i = _indexByKey[key];
        if (i != null) indexes.add(i);
      }
      if (_viewport > 0 &&
          onEnd != null &&
          end >= _keys.length - 1 - endThreshold &&
          _endedAt != _keys.length) {
        final count = _endedAt = _keys.length;
        scheduleMicrotask(() {
          if (!_disposed && _keys.length == count) onEnd?.call();
        });
      }
    }
    final ordered = indexes.toList()..sort();
    if (!ordered.any((i) => _keys[i] == _found)) _found = null;
    final next = [
      for (final i in ordered)
        (
          index: i,
          key: _keys[i],
          start: _starts[i],
          size: _extentAt(i),
          found: _keys[i] == _found,
        ),
    ];
    if (next.length == items.length &&
        next.indexed.every((entry) => entry.$2 == items[entry.$1])) {
      if (layoutChanged) notifyListeners();
      return;
    }
    _items = List.unmodifiable(next);
    notifyListeners();
  }

  void dispose() {
    _disposed = true;
  }
}
