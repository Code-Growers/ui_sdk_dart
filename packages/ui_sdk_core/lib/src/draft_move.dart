import 'dart:async';

/// The held item and the last accepted preview while a controlled owner saves.
class DraftMove<D extends Object, V> {
  DraftMove(this.valueOf, this.same, {this.step});

  final V Function(D) valueOf;
  final bool Function(V, V) same;
  final void Function(void Function() commit)? step;
  D? current, _resting;
  final _earlier = <V>[];
  bool moved = false;
  bool settling = false;
  bool _stepping = false;
  Timer? _timer;

  V shown(V value) => _resting == null ? value : valueOf(_resting!);

  void inStep(void Function() write) {
    final wrap = step;
    if (wrap == null || _stepping) {
      write();
      return;
    }
    var called = false;
    _stepping = true;
    try {
      wrap(() {
        if (!_stepping || called) {
          throw StateError('Call the step commit once, before step returns.');
        }
        called = true;
        write();
      });
      if (!called) {
        throw StateError('Call the step commit before step returns.');
      }
    } finally {
      _stepping = false;
    }
  }

  void clearActive() {
    current = null;
    moved = false;
  }

  void _clearResting() {
    _timer?.cancel();
    _timer = null;
    _resting = null;
    _earlier.clear();
  }

  void clear() {
    clearActive();
    _clearResting();
  }

  void ownerUpdated(V value, void Function() refresh) {
    if (_resting == null) return;
    final acknowledged = _earlier.indexWhere((earlier) => same(earlier, value));
    if (acknowledged < 0 || same(valueOf(_resting!), value)) {
      _clearResting();
    } else {
      _earlier.removeRange(0, acknowledged + 1);
      _wait(refresh);
    }
  }

  void _wait(void Function() refresh) {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 1), () {
      _clearResting();
      refresh();
    });
  }

  bool drop({
    required bool changed,
    required bool controlled,
    required bool Function() commit,
    required void Function() cancel,
    required void Function() refresh,
  }) {
    final held = current;
    if (held == null || settling) return false;
    settling = true;
    try {
      final accepted = !changed || commit();
      if (identical(current, held)) {
        if (accepted && changed && controlled) {
          if (_resting case final previous?) _earlier.add(valueOf(previous));
          _resting = held;
          _wait(refresh);
        }
        clearActive();
      }
      return accepted;
    } catch (_) {
      if (identical(current, held)) cancel();
      rethrow;
    } finally {
      settling = false;
    }
  }
}
