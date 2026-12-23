/// Single and multiple selection over string keys: choosing, toggling, Shift
/// ranges from an anchor and toggling everything, the way a listbox, a tree
/// or a grid selects. The selection lives with the owner: [keys] reads it and
/// [set] asks for a new one, returning whether it went through, so a refused
/// change moves no anchor and a controlled value works.
///
/// A selection that changes from outside, like a controlled value or a
/// controller, starts ranges over. The same keys handed back as a new list,
/// or in another order, keep the anchor, as does the value this model asked
/// for coming back. The model notices outside changes the next time it is
/// used; call [sync] after the owner's value changes to notice them at once.
///
/// In single mode, [toggle] unselects the selected item, and [extend] and
/// [toggleAll] choose.
class SelectionModel<R> {
  SelectionModel({
    required this.keys,
    required this.set,
    required this.order,
    this.multiple,
    this.selectable,
    List<String> Function()? latest,
  }) : _latest = latest ?? keys,
       _previous = List.of(keys());

  /// The selected keys now.
  final List<String> Function() keys;

  // What a change builds on. A controlled owner answers later than the change,
  // so it can pass `latest` with the keys the last change asked for.
  final List<String> Function() _latest;

  /// Asks for a new selection and returns whether it went through.
  final bool Function(List<String> value, R reason) set;

  /// Every key in list order, for ranges and select all.
  final List<String> Function() order;

  /// Whether more than one item can be selected. Defaults to false.
  final bool Function()? multiple;

  /// Whether a key can be chosen, toggled or added to a range. Defaults to
  /// every key.
  final bool Function(String key)? selectable;

  ({String key, List<String> base})? _anchor;
  List<String>? _requested;
  List<String> _previous;

  bool get _multiple => multiple?.call() ?? false;
  bool _selectable(String key) => selectable?.call(key) ?? true;

  static bool _sameKeys(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _sameMembers(List<String> a, List<String> b) {
    final members = b.toSet();
    return a.length == b.length && a.every(members.contains);
  }

  /// Notices a selection the owner changed, like a controlled value: one it
  /// didn't ask for starts ranges over.
  void sync() {
    final current = keys();
    if (_sameKeys(current, _previous)) return;
    final kept = _sameMembers(current, _previous);
    _previous = List.of(current);
    if (kept) return;
    final requested = _requested;
    final own = requested != null && _sameMembers(requested, current);
    _requested = null;
    if (!own || current.isEmpty) _anchor = null;
  }

  bool _set(List<String> next, R reason) {
    _requested = next;
    final done = set(next, reason);
    if (!done) _requested = null;
    sync();
    return done;
  }

  /// Whether a key is selected.
  bool isSelected(String key) => keys().contains(key);

  /// The key ranges start from, or null.
  String? get anchor {
    sync();
    return _anchor?.key;
  }

  /// Starts the next range at [key] without changing the selection, keeping
  /// what's selected now. Null clears it.
  void setAnchor(String? key) {
    sync();
    _anchor = key == null ? null : (key: key, base: List.of(_latest()));
  }

  void _replace(String key, R reason) {
    if (!_selectable(key)) return;
    if (!_sameKeys(_latest(), [key]) && !_set([key], reason)) return;
    _anchor = (key: key, base: [key]);
  }

  void _toggle(String key, R reason) {
    if (!_selectable(key)) return;
    final current = _latest();
    final next = current.contains(key)
        ? [
            for (final k in current)
              if (k != key) k,
          ]
        : [...current, key];
    if (_set(next, reason)) _anchor = (key: key, base: next);
  }

  /// Selects only [key], and starts the next range there.
  void choose(String key, R reason) {
    sync();
    _replace(key, reason);
  }

  /// Adds or removes one item, and starts the next range there. In single
  /// mode, selects it or clears it.
  void toggle(String key, R reason) {
    sync();
    if (_multiple) return _toggle(key, reason);
    if (!_selectable(key)) return;
    if (_sameKeys(_latest(), [key])) {
      _toggle(key, reason);
    } else {
      _replace(key, reason);
    }
  }

  /// Selects the range from the anchor to [key], keeping what was selected
  /// when the anchor was set. Without an anchor, the range starts at [from],
  /// like the item focus was on, or at [key] itself. [additive] false drops
  /// what was selected before. In single mode, chooses [key].
  void extend(String key, R reason, {String? from, bool additive = true}) {
    sync();
    if (!_multiple) return _replace(key, reason);
    final list = order();
    var anchor = _anchor;
    if (anchor == null || !list.contains(anchor.key)) {
      anchor = _anchor = (key: from ?? key, base: List.of(_latest()));
    }
    final start = list.indexOf(anchor.key), end = list.indexOf(key);
    final range = start == -1 || end == -1
        ? const <String>[]
        : list
              .sublist(
                start < end ? start : end,
                (start < end ? end : start) + 1,
              )
              .where(_selectable);
    final base = additive ? anchor.base : const <String>[];
    final kept = base.toSet();
    final next = [...base, ...range.where((k) => !kept.contains(k))];
    if (!_sameKeys(next, _latest())) _set(next, reason);
  }

  /// Selects every selectable item in [order], or none once they all are,
  /// like Control+A. Only in multiple mode.
  void toggleAll(R reason) {
    sync();
    if (!_multiple) return;
    final current = _latest();
    final all = order().where(_selectable).toList();
    final selected = current.toSet();
    final List<String> next;
    if (all.isNotEmpty && all.every(selected.contains)) {
      final removed = all.toSet();
      next = [
        for (final k in current)
          if (!removed.contains(k)) k,
      ];
    } else {
      next = [...current, ...all.where((k) => !selected.contains(k))];
    }
    if (!_sameKeys(next, current)) _set(next, reason);
  }
}
