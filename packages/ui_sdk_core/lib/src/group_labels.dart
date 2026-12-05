import 'dart:async';

import 'primitive.dart';

/// Counts the group-label parts bound for each group, so a group names its
/// label only while one is in the page. A label bound again before its old
/// cleanup keeps its group named. Labels that bind together report once.
class BoundGroupLabels {
  BoundGroupLabels(this._changed);
  final void Function() _changed;
  final _counts = <String, int>{};
  bool _scheduled = false;

  bool has(String group) => _counts.containsKey(group);

  /// The group's label id while a label is bound, else null.
  String? labelledBy(String group, String labelId) =>
      has(group) ? labelId : null;

  PrimitivePartBinding bind(Map<String, Object?> props) {
    var group = props['group'] as String?;
    _add(group, 1);
    var bound = true;
    return (
      update: (next) {
        final changed = next['group'] as String?;
        if (!bound || changed == group) return;
        _add(group, -1);
        group = changed;
        _add(group, 1);
      },
      dispose: () {
        if (!bound) return;
        bound = false;
        _add(group, -1);
      },
    );
  }

  void _add(String? group, int delta) {
    if (group == null) return;
    final count = (_counts[group] ?? 0) + delta;
    if (count > 0) {
      _counts[group] = count;
    } else {
      _counts.remove(group);
    }
    if (_scheduled) return;
    _scheduled = true;
    scheduleMicrotask(() {
      _scheduled = false;
      _changed();
    });
  }
}
