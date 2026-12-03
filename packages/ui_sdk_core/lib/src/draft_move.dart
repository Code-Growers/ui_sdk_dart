import 'dart:async';

/// The displayed draft outlives a controlled drop until the owner responds or
/// the next event turn. Reorder, transfer and their renderers share this rule.
class DraftMove<D extends Object> {
  D? current;
  bool moved = false;
  bool settling = false;
  Timer? _timer;

  void clear() {
    _timer?.cancel();
    _timer = null;
    current = null;
    moved = settling = false;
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
    final bool accepted;
    try {
      accepted = !changed || commit();
    } catch (_) {
      if (identical(current, held)) cancel();
      rethrow;
    }
    if (identical(current, held)) {
      if (accepted && changed && controlled) {
        _timer = Timer(Duration.zero, () {
          if (!identical(current, held)) return;
          clear();
          refresh();
        });
      } else {
        clear();
      }
    }
    return accepted;
  }
}
