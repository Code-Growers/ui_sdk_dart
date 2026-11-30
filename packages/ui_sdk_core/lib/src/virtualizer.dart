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
    if (overscan < 0 || endThreshold < 0 || !scrollMargin.isFinite)
      throw ArgumentError('Invalid virtual window');
    replaceKeys(keys);
  }
  final double Function(int index) estimate;
  final int overscan, endThreshold;
  final double scrollMargin;
  final void Function()? onEnd;
  List<String> _keys = const [];
  List<String> get keys => _keys;
  final _measured = <String, double>{};
  List<double> _starts = [0];
  double get size => _starts.last;
  double _offset = 0, _viewport = 0;
  String? _found, _focused;
  int _scrollRequest = 0;
  String? get focusedKey => _focused;
  int get scrollRequest => _scrollRequest;
  double get offset => _offset;
  void focusKey(String? key) {
    if (_focused == key) return;
    _focused = key;
    _update();
  }

  void scrollToIndex(int index, {VirtualAlign align = VirtualAlign.auto}) {
    _offset = offsetFor(index, align: align);
    _scrollRequest++;
    _update(layoutChanged: true);
  }

  Set<String> _keep = {};
  int _endedAt = -1;
  bool _disposed = false;
  List<VirtualItem> _items = const [];
  List<VirtualItem> get items => _items;

  void replaceKeys(Iterable<String> keys) {
    final next = List<String>.unmodifiable(keys);
    final unique = next.toSet();
    if (unique.length != next.length)
      throw ArgumentError('Virtual row keys must be unique.');
    final starts = _layout(next);
    _keys = next;
    _starts = starts;
    _keep.removeWhere((key) => !unique.contains(key));
    _measured.removeWhere((key, _) => !unique.contains(key));
    if (!unique.contains(_found)) _found = null;
    _update(layoutChanged: true);
  }

  List<double> _layout(List<String> keys) {
    final starts = <double>[0];
    for (var i = 0; i < keys.length; i++) {
      final extent = _measured[keys[i]] ?? estimate(i);
      if (!extent.isFinite || extent <= 0)
        throw ArgumentError.value(extent, 'row extent');
      starts.add(starts.last + extent);
    }
    return starts;
  }

  void measure(Map<String, double> sizes) {
    final pending = <String, double>{};
    for (final entry in sizes.entries) {
      if (entry.value.isFinite &&
          entry.value > 0 &&
          _measured[entry.key] != entry.value)
        pending[entry.key] = entry.value;
    }
    if (pending.isEmpty) return;
    final known = _keys.toSet();
    pending.removeWhere((key, _) => !known.contains(key));
    if (pending.isEmpty) return;
    _measured.addAll(pending);
    _starts = _layout(_keys);
    _update(layoutChanged: true);
  }

  void setViewport({required double offset, required double extent}) {
    if (!offset.isFinite || !extent.isFinite || extent < 0)
      throw ArgumentError('Invalid viewport');
    if (_offset == offset && _viewport == extent) return;
    _offset = offset;
    _viewport = extent;
    _update();
  }

  void keep(Iterable<String> keys) {
    _keep = keys.toSet();
    _update();
  }

  double offsetFor(int index, {VirtualAlign align = VirtualAlign.auto}) {
    RangeError.checkValidIndex(index, _keys);
    final start = _starts[index] + scrollMargin,
        end = _starts[index + 1] + scrollMargin;
    final target = switch (align) {
      VirtualAlign.start => start,
      VirtualAlign.end => end - _viewport,
      VirtualAlign.center => (start + end - _viewport) / 2,
      VirtualAlign.auto =>
        start < _offset
            ? start
            : end > _offset + _viewport
            ? end - _viewport
            : _offset,
    };
    return target
        .clamp(0, math.max(0.0, size + scrollMargin - _viewport))
        .toDouble();
  }

  double reveal(int index) {
    final offset = offsetFor(index);
    _found = _keys[index];
    _offset = offset;
    _scrollRequest++;
    _update(layoutChanged: true);
    return offset;
  }

  void clearFound() {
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
        final i = _keys.indexOf(key);
        if (i >= 0) indexes.add(i);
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
