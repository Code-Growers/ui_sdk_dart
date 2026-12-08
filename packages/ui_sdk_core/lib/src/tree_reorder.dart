import 'dart:math' as math;

import 'change_request.dart';
import 'controller.dart';
import 'draft_move.dart';
import 'reorder.dart';

typedef TreeReorderRow = ({String key, int depth});
typedef TreePlace = ({String? parent, int index});

typedef TreeRowPosition = ({
  int depth,
  int position,
  int total,
  bool? expanded,
});

/// Returns the first index after the entire branch rooted at [index].
int subtreeEnd(List<TreeReorderRow> rows, int index) {
  final depth = rows[index].depth;
  var end = index + 1;
  while (end < rows.length && rows[end].depth > depth) {
    end++;
  }
  return end;
}

TreePlace treePlaceOf(List<TreeReorderRow> rows, int index) {
  final depth = rows[index].depth;
  var sibling = 0;
  for (var i = index - 1; i >= 0; i--) {
    if (rows[i].depth < depth) return (parent: rows[i].key, index: sibling);
    if (rows[i].depth == depth) sibling++;
  }
  return (parent: null, index: sibling);
}

class TreeReorderDraft implements SortableDraft {
  const TreeReorderDraft._(this.key, this.keys, this.rows, this.pointer);
  final String key;
  final List<String> keys;
  final List<TreeReorderRow> rows;
  final bool pointer;
}

class TreeReorderChange
    extends ValueChange<List<TreeReorderRow>, ReorderReason> {
  TreeReorderChange(
    super.value,
    super.reason,
    this.key,
    this.place,
    ActionInput input,
  ) : details = ActionDetails(input);
  final String key;
  final TreePlace place;
  final ActionDetails details;
}

class TreeReorderMessage implements SortableMessage {
  const TreeReorderMessage(
    this.type,
    this.key,
    this.parent,
    this.level,
    this.position,
    this.total,
  );
  final ReorderEvent type;
  final String key;
  final String? parent;
  final int level, position, total;

  String describe(String label, [String? parentLabel]) {
    final parentName = parentLabel ?? parent;
    final at =
        'level $level${parentName == null ? '' : ' in $parentName'}, position $position of $total';
    return switch (type) {
      ReorderEvent.grab => 'Picked up $label, $at.',
      ReorderEvent.move => '$label, $at.',
      ReorderEvent.drop => 'Dropped $label at $at.',
      ReorderEvent.cancel => 'Moved $label back to $at.',
    };
  }
}

int _index(List<TreeReorderRow> rows, String key) =>
    rows.indexWhere((r) => r.key == key);
bool _same(List<TreeReorderRow> a, List<TreeReorderRow> b) =>
    identical(a, b) ||
    a.length == b.length && a.indexed.every((e) => e.$2 == b[e.$1]);

/// Fits the entire branch between the two adjacent rows. Hidden descendants
/// still move with their parent and count towards the maximum depth.
List<TreeReorderRow> _place(
  List<TreeReorderRow> rows,
  String key,
  String? before,
  int depth,
  int? maxDepth, {
  Set<String>? visible,
}) {
  final start = _index(rows, key);
  if (start < 0) return rows;
  final end = subtreeEnd(rows, start);
  final block = rows.sublist(start, end);
  final rest = [...rows.take(start), ...rows.skip(end)];
  final at = before == null ? rest.length : _index(rest, before);
  if (at < 0) return rows;
  final above = rest
      .take(at)
      .where((r) => visible == null || visible.contains(r.key))
      .lastOrNull;
  final minimum = at < rest.length ? rest[at].depth : 0;
  var maximum = above == null ? 0 : above.depth + 1;
  if (maxDepth != null) {
    final height =
        block.map((r) => r.depth).reduce(math.max) - block.first.depth;
    maximum = math.min(maximum, math.max(0, maxDepth - height));
  }
  if (minimum > maximum) return rows;
  final delta = depth.clamp(minimum, maximum) - block.first.depth;
  if (delta == 0 && at == start) return rows;
  rest.insertAll(
    at,
    delta == 0 ? block : block.map((r) => (key: r.key, depth: r.depth + delta)),
  );
  return List.unmodifiable(rest);
}

typedef _Anchor = ({String? before, int depth});

/// Retains the nearest sibling under the intended parent when owner updates
/// move that parent, remove siblings or add children to the held branch.
_Anchor? _anchor(
  List<TreeReorderRow> shown,
  int at,
  List<TreeReorderRow> rest,
) {
  final depth = shown[at].depth, parent = treePlaceOf(shown, at).parent;
  int sibling(TreeReorderRow row) {
    if (row.depth != depth) return -1;
    final i = _index(rest, row.key);
    return i >= 0 && treePlaceOf(rest, i).parent == parent ? i : -1;
  }

  for (var i = at - 1; i >= 0 && shown[i].depth >= depth; i--) {
    final found = sibling(shown[i]);
    if (found >= 0) {
      return (
        before: rest.elementAtOrNull(subtreeEnd(rest, found))?.key,
        depth: rest[found].depth,
      );
    }
  }
  for (var i = at + 1; i < shown.length && shown[i].depth >= depth; i++) {
    final found = sibling(shown[i]);
    if (found >= 0) return (before: rest[found].key, depth: rest[found].depth);
  }
  if (parent == null) return (before: rest.firstOrNull?.key, depth: 0);
  final p = _index(rest, parent);
  if (p < 0) return null;
  return (before: rest.elementAtOrNull(p + 1)?.key, depth: rest[p].depth + 1);
}

/// Reorders a flat, pre-order outline. Depth is zero at the root.
/// Pass [visible] when the renderer omits descendants of collapsed branches.
class TreeReorderController extends SortableController<TreeReorderMessage> {
  TreeReorderController({
    required Iterable<TreeReorderRow> initial,
    this.maxDepth,
    this.indent = 24,
    this.visible,
    this.disabled,
    this.onChange,
    this.controlled = false,
  }) : assert(indent > 0 && indent < double.infinity),
       _value = _snapshot(initial);
  final int Function()? maxDepth;
  final double indent;
  @override
  ReorderOrientation get orientation => ReorderOrientation.vertical;
  @override
  List<String> get order => [
    for (final row in rows)
      if (visible?.call(row.key) != false) row.key,
  ];

  /// Positions among siblings and disclosure state for rendered outline rows.
  Map<String, TreeRowPosition> get positions {
    final path = <String>[];
    final counts = <String?, int>{};
    final parentOf = <String, String?>{}, positionOf = <String, int>{};
    final expanded = <String, bool>{};
    for (final row in rows) {
      path.length = row.depth;
      final parent = path.lastOrNull;
      parentOf[row.key] = parent;
      positionOf[row.key] = counts.update(
        parent,
        (n) => n + 1,
        ifAbsent: () => 1,
      );
      if (parent != null) {
        expanded[parent] =
            expanded[parent] == true || visible?.call(row.key) != false;
      }
      path.add(row.key);
    }
    return {
      for (final row in rows)
        row.key: (
          depth: row.depth,
          position: positionOf[row.key]!,
          total: counts[parentOf[row.key]]!,
          expanded: expanded[row.key],
        ),
    };
  }

  @override
  bool placePointer(int slot, double sideways, {bool rtl = false}) => place(
    slot,
    _aim + (((rtl ? -sideways : sideways) / indent) + 0.5).floor(),
  );
  final bool Function(String key)? visible, disabled;
  final void Function(TreeReorderChange change)? onChange;
  final bool controlled;
  List<TreeReorderRow> _value;
  List<TreeReorderRow> get value => _value;
  final _state = DraftMove<TreeReorderDraft, List<TreeReorderRow>>(
    (draft) => draft.rows,
    _same,
  );
  TreeReorderDraft? get draft => _state.current;
  List<TreeReorderRow> get rows => draft?.rows ?? _state.shown(value);
  final _request = ChangeRequest();
  TreeReorderMessage? _message;
  TreeReorderMessage? get message => _message;
  int _aim = 0;

  static List<TreeReorderRow> _snapshot(Iterable<TreeReorderRow> initial) {
    final copy = List<TreeReorderRow>.unmodifiable(initial);
    final keys = <String>{};
    var previous = -1;
    for (final r in copy) {
      if (!keys.add(r.key) || r.depth < 0 || r.depth > previous + 1) {
        throw ArgumentError(
          'Invalid outline row "${r.key}" at depth ${r.depth}.',
        );
      }
      previous = r.depth;
    }
    return copy;
  }

  static List<String> _keys(List<TreeReorderRow> rows, int at) =>
      List<String>.unmodifiable(
        rows.getRange(at, subtreeEnd(rows, at)).map((r) => r.key),
      );

  void syncRows(Iterable<TreeReorderRow> rows) {
    final next = _snapshot(rows);
    _request.sync(() {
      if (_same(value, next)) return;
      _value = next;
      _state.ownerUpdated(next, _previewExpired);
      _rebase();
      notifyListeners();
    });
  }

  void _previewExpired() {
    _rebase();
    notifyListeners();
  }

  void _rebase() {
    final held = draft;
    if (held == null) return;
    final base = _state.shown(value);
    final index = _index(base, held.key);
    if (_state.settling || index < 0) {
      _state.clearActive();
      return;
    }
    final keys = _keys(base, index);
    var next = base;
    if (_state.moved) {
      final at = _index(held.rows, held.key), moving = keys.toSet();
      final rest = base.where((r) => !moving.contains(r.key)).toList();
      final siblings = rest.map((r) => r.key).toSet()..removeAll(held.keys);
      final anchor =
          _anchor(held.rows, at, rest) ??
          (
            before: held.rows
                .skip(at)
                .where((r) => siblings.contains(r.key))
                .firstOrNull
                ?.key,
            depth: held.rows[at].depth,
          );
      next = _place(
        base,
        held.key,
        anchor.before,
        anchor.depth,
        maxDepth?.call(),
      );
    }
    _state.current = TreeReorderDraft._(held.key, keys, next, held.pointer);
  }

  void _say(ReorderEvent type, String key, List<TreeReorderRow> shown) {
    final index = _index(shown, key);
    if (index >= 0) {
      final place = treePlaceOf(shown, index), depth = shown[index].depth;
      final start = place.parent == null ? 0 : _index(shown, place.parent!) + 1;
      final total = shown
          .skip(start)
          .takeWhile((r) => r.depth >= depth)
          .where((r) => r.depth == depth)
          .length;
      _message = TreeReorderMessage(
        type,
        key,
        place.parent,
        depth + 1,
        place.index + 1,
        total,
      );
    }
    notifyListeners();
  }

  bool grab(String key, {bool pointer = false}) {
    final base = _state.shown(value);
    final index = _index(base, key);
    if (draft != null || index < 0 || disabled?.call(key) == true) return false;
    _aim = base[index].depth;
    _state.current = TreeReorderDraft._(key, _keys(base, index), base, pointer);
    _say(ReorderEvent.grab, key, base);
    return true;
  }

  List<TreeReorderRow> get stationaryRows {
    final moving = draft?.keys.toSet() ?? {};
    return rows
        .where((r) => !moving.contains(r.key) && visible?.call(r.key) != false)
        .toList();
  }

  bool place(int slot, int depth) {
    final held = draft;
    if (held == null || _state.settling) return false;
    final others = stationaryRows;
    final at = slot.clamp(0, others.length);
    final next = _place(
      rows,
      held.key,
      others.elementAtOrNull(at)?.key,
      depth,
      maxDepth?.call(),
      visible: visible == null ? null : others.map((r) => r.key).toSet(),
    );
    if (identical(rows, next)) return false;
    _state.current = TreeReorderDraft._(
      held.key,
      held.keys,
      next,
      held.pointer,
    );
    _state.moved = true;
    _say(ReorderEvent.move, held.key, next);
    return true;
  }

  bool _commit(
    List<TreeReorderRow> next,
    String key,
    ReorderReason reason,
    ActionInput input,
  ) {
    final change = TreeReorderChange(
      next,
      reason,
      key,
      treePlaceOf(next, _index(next, key)),
      input,
    );
    return _request.run(
      () {
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (!controlled) {
          _value = next;
          _rebase();
        }
      },
    );
  }

  bool drop({ActionInput input = const ActionInput()}) {
    final held = draft;
    if (held == null || _state.settling) return false;
    final accepted = _state.drop(
      changed: !_same(_state.shown(value), held.rows),
      controlled: controlled,
      commit: () => _commit(
        held.rows,
        held.key,
        held.pointer ? ReorderReason.drag : ReorderReason.moveKey,
        input,
      ),
      cancel: cancel,
      refresh: _previewExpired,
    );
    _say(
      accepted ? ReorderEvent.drop : ReorderEvent.cancel,
      held.key,
      accepted ? held.rows : _state.shown(value),
    );
    return accepted;
  }

  bool cancel() {
    final held = draft;
    if (held == null) return false;
    _state.clearActive();
    _say(ReorderEvent.cancel, held.key, _state.shown(value));
    return true;
  }

  bool move(String key, String? before, int depth) {
    final next = _place(value, key, before, depth, maxDepth?.call());
    if (identical(value, next) ||
        !_commit(next, key, ReorderReason.imperative, const ActionInput())) {
      return false;
    }
    _say(ReorderEvent.drop, key, next);
    return true;
  }

  bool handleKey(
    String key,
    String pressed, {
    bool rtl = false,
    int columns = 1,
    ActionInput input = const ActionInput(),
  }) {
    final held = draft;
    final activate = pressed == ' ' || pressed == 'Enter',
        modified = input.alt || input.control || input.meta;
    if (held == null) return activate && !modified && grab(key);
    if (held.pointer || _state.settling) return true;
    if (pressed == 'Tab') {
      cancel();
      return false;
    }
    if (activate) {
      drop(input: input);
      return true;
    }
    if (pressed == 'Escape') {
      cancel();
      return true;
    }
    if (modified) return true;
    final at = _index(rows, held.key);
    final slot = rows
        .take(at)
        .where((r) => visible?.call(r.key) != false)
        .length;
    final last = stationaryRows.length;
    switch (pressed) {
      case 'ArrowUp':
      case 'ArrowDown':
        final step = pressed == 'ArrowUp' ? -1 : 1;
        for (var i = slot + step; i >= 0 && i <= last; i += step) {
          if (place(i, _aim)) break;
        }
      case 'Home':
      case 'End':
        place(pressed == 'Home' ? 0 : last, _aim);
      case 'ArrowRight':
      case 'ArrowLeft':
        final inward = (pressed == 'ArrowRight') != rtl;
        if (place(slot, rows[at].depth + (inward ? 1 : -1))) {
          _aim = rows[_index(rows, held.key)].depth;
        }
    }
    return true;
  }

  void dispose() => _state.clear();
}
