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

/// A one-dimensional measured list. Geometry is independent of scroll direction.
class Virtualizer with ControllerNotifications {
  Virtualizer({
    required Iterable<String> keys,
    required this.estimate,
    this.overscan = 4,
    this.endThreshold = 10,
    this.scrollMargin = 0,
    this.onEnd,
  }) {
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
  double get size => _starts.last;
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
    final starts = <double>[0];
    for (var i = 0; i < keys.length; i++) {
      final extent = _measured[keys[i]] ?? estimate(i);
      if (!extent.isFinite || extent <= 0) {
        throw ArgumentError.value(extent, 'row extent');
      }
      starts.add(starts.last + extent);
    }
    return starts;
  }

  void measure(Map<String, double> sizes) {
    final deltas = <int, double>{};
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
      final delta = size - (_starts[index + 1] - _starts[index]);
      if (delta == 0) continue;
      // A row above the top moves what's in view, so the offset moves with it.
      // A measured row across the top grows at its end, below the top, like
      // content opening inside it.
      final above = firstMeasurement
          ? _starts[index] + scrollMargin < _offset && !_landedOnEstimates
          : _starts[index + 1] + scrollMargin <= _offset;
      if (_viewport > 0 && above) anchorShift += delta;
      deltas[index] = delta;
      first = math.min(first, index);
    }
    if (deltas.isEmpty) return;
    // Each changed extent shifts the starts after it, including the total.
    var shift = 0.0;
    for (var i = first; i < _keys.length; i++) {
      shift += deltas[i] ?? 0;
      _starts[i + 1] += shift;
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
      index < _keys.length && _starts[index] < end;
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
    return _starts[index + 1] + scrollMargin > _offset + _viewport
        ? VirtualAlign.end
        : null;
  }

  double offsetFor(int index, {VirtualAlign align = VirtualAlign.auto}) {
    RangeError.checkValidIndex(index, _keys);
    final start = _starts[index] + scrollMargin,
        end = _starts[index + 1] + scrollMargin;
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

  int _at(double at) {
    var low = 0, high = _keys.length - 1;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (_starts[middle + 1] <= at) {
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
    if (_keys.isNotEmpty) {
      final start = _at(math.max(0, _offset - scrollMargin));
      var end = start;
      while (end < _keys.length - 1 &&
          _starts[end + 1] < _offset - scrollMargin + _viewport) {
        end++;
      }
      for (
        var i = math.max(0, start - overscan);
        i <= math.min(end + overscan, _keys.length - 1);
        i++
      ) {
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
          size: _starts[i + 1] - _starts[i],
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
