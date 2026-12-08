import 'canvas_viewport.dart';
import 'change_request.dart';
import 'controller.dart';
import 'draft_move.dart';
import 'reorder.dart';

typedef TransferLists = Map<String, List<String>>;

/// An item a transfer moved, with the list it came from.
typedef TransferMoved = ({String key, String from});

class TransferDraft {
  const TransferDraft._(
    this.key,
    this.keys,
    this.from,
    this.lists,
    this.pointer,
  );

  /// The item picked up, and the list it started in.
  final String key, from;

  /// Every key moving together, in the order they show, [key] included.
  final List<String> keys;

  /// Every list as it shows now, the moving items included.
  final TransferLists lists;
  final bool pointer;
}

class TransferChange extends ValueChange<TransferLists, ReorderReason> {
  TransferChange(
    super.value,
    super.reason,
    this.key,
    this.from,
    this.to,
    this.index,
    ActionInput input, {
    List<TransferMoved>? moved,
  }) : details = ActionDetails(input),
       moved = List.unmodifiable(moved ?? [(key: key, from: from)]);

  /// The item picked up: the list it came from, where it went and its index there.
  final String key, from, to;
  final int index;

  /// Every item that moved, the picked-up one included, with the list it came from.
  final List<TransferMoved> moved;
  final ActionDetails details;
}

class TransferMessage {
  const TransferMessage(
    this.type,
    this.key,
    this.list,
    this.position,
    this.total, {
    this.count = 1,
  });
  final ReorderEvent type;
  final String key, list;
  final int position, total;

  /// How many items move together. A group reads as "3 items".
  final int count;

  String describe(String name, String listLabel) {
    final label = count > 1 ? '$count items' : name;
    final at = '$listLabel, position $position of $total';
    return switch (type) {
      ReorderEvent.grab => 'Picked up $label, $at.',
      ReorderEvent.move => '$label, $at.',
      ReorderEvent.drop => 'Dropped $label in $at.',
      ReorderEvent.cancel => 'Moved $label back to $at.',
    };
  }
}

/// Finds the containing list, or the nearest list across a gap between them.
String? transferListAt(Map<String, CanvasRect> boxes, CanvasPoint pointer) {
  String? nearest;
  var distance = double.infinity;
  for (final entry in boxes.entries) {
    final box = entry.value;
    final dx = pointer.x - pointer.x.clamp(box.left, box.right);
    final dy = pointer.y - pointer.y.clamp(box.top, box.bottom);
    final squared = dx * dx + dy * dy;
    if (squared < distance) {
      distance = squared;
      nearest = entry.key;
    }
  }
  return nearest;
}

/// Transfer an item, or a group of items, between lists, including empty
/// destinations. Item keys identify an item across the entire board and list
/// keys retain their order.
class TransferController with ControllerNotifications {
  TransferController({
    required Map<String, Iterable<String>> initial,
    this.order,
    this.accepts,
    this.group,
    this.disabled,
    this.controlled = false,
    this.onChange,
    this.step,
  }) : _value = _snapshot(initial);

  final Iterable<String> Function()? order;

  /// Whether a list takes an item. A list that refuses any item of a moving
  /// group is skipped.
  final bool Function(String key, String list)? accepts;

  /// The keys that move with the item picked up, like the selection that holds
  /// it. Read on pickup. The group gathers into one block where the item is;
  /// disabled keys, and keys the item's list doesn't take, stay behind.
  final Iterable<String> Function(String key)? group;
  final bool Function(String key)? disabled;
  final bool controlled;

  /// Wraps a pickup, preview move, drop or cancellation. Call its commit
  /// synchronously, once. Owner updates and imperative moves run separately.
  final void Function(void Function() commit)? step;
  final void Function(TransferChange change)? onChange;
  late final _state = DraftMove<TransferDraft, TransferLists>(
    (draft) => draft.lists,
    _same,
    step: step,
  );
  final _request = ChangeRequest();
  TransferLists _value;
  TransferLists get value => _value;
  TransferDraft? get draft => _state.current;
  TransferLists get lists => draft?.lists ?? _state.shown(value);
  TransferMessage? _message;
  TransferMessage? get message => _message;

  static TransferLists _snapshot(Map<String, Iterable<String>> lists) {
    final seen = <String>{};
    final result = <String, List<String>>{};
    for (final entry in lists.entries) {
      final keys = List<String>.unmodifiable(entry.value);
      for (final key in keys) {
        if (!seen.add(key)) {
          throw ArgumentError('Duplicate transfer item "$key".');
        }
      }
      result[entry.key] = keys;
    }
    return Map.unmodifiable(result);
  }

  static String? _listWith(TransferLists lists, String key) =>
      lists.keys.where((list) => lists[list]!.contains(key)).firstOrNull;

  static bool _same(TransferLists a, TransferLists b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final other = b[entry.key], keys = entry.value;
      if (other == null || keys.length != other.length) return false;
      if (!identical(other, keys) &&
          !keys.indexed.every((e) => other[e.$1] == e.$2)) {
        return false;
      }
    }
    return true;
  }

  /// The lists with [keys] taken out and put in [to] at [index], as one block.
  static TransferLists _transfer(
    TransferLists src,
    List<String> keys,
    String to,
    int index,
  ) {
    final moving = keys.toSet();
    final next = <String, List<String>>{};
    for (final entry in src.entries) {
      next[entry.key] = entry.value.any(moving.contains)
          ? List.unmodifiable(entry.value.where((k) => !moving.contains(k)))
          : entry.value;
    }
    final target = [...?next[to]];
    target.insertAll(index.clamp(0, target.length), keys);
    next[to] = List.unmodifiable(target);
    return _same(next, src) ? src : Map.unmodifiable(next);
  }

  /// [lists] with [keys] gathered into one block where [key] is in [list].
  static TransferLists _gathered(
    TransferLists lists,
    String list,
    String key,
    List<String> keys,
  ) {
    if (keys.length < 2) return lists;
    final before = lists[list]!
        .takeWhile((k) => k != key)
        .where((k) => !keys.contains(k))
        .length;
    return _transfer(lists, keys, list, before);
  }

  bool _takes(TransferLists current, String list, List<String> keys) =>
      accepts == null ||
      keys.every(
        (key) => current[list]?.contains(key) == true || accepts!(key, list),
      );

  void syncLists(Map<String, Iterable<String>> lists) {
    final next = _snapshot(lists);
    _request.sync(() {
      // The order of the list keys also sets keyboard traversal order.
      final names = value.keys.toList();
      if (_same(value, next) &&
          next.keys.indexed.every((e) => names[e.$1] == e.$2)) {
        return;
      }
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
    final from = _listWith(base, held.key);
    if (_state.settling || from == null) {
      _state.clearActive();
      return;
    }
    final moving = held.keys.toSet();
    final keys = List<String>.unmodifiable(
      base.values.expand((items) => items).where(moving.contains),
    );
    var next = _gathered(base, from, held.key, keys);
    if (_state.moved) {
      final to = _listWith(held.lists, held.key)!;
      final target = base[to];
      if (target == null || !_takes(base, to, keys)) {
        _state.clearActive();
        return;
      }
      final before = held.lists[to]!.takeWhile((k) => k != held.keys.first);
      next = _transfer(base, keys, to, before.where(target.contains).length);
    }
    _state.current = TransferDraft._(held.key, keys, from, next, held.pointer);
  }

  void _say(ReorderEvent type, String key, TransferLists shown, int count) {
    final list = _listWith(shown, key) ?? '';
    final items = shown[list];
    _message = TransferMessage(
      type,
      key,
      list,
      (items?.indexOf(key) ?? 0) + 1,
      items?.length ?? 0,
      count: count,
    );
    notifyListeners();
  }

  /// Whether [key] is picked up, by itself or with its group.
  bool moving(String key) => draft?.keys.contains(key) == true;

  /// Whether a pointer drags [key], by itself or with its group.
  bool dragging(String key) => draft?.pointer == true && moving(key);

  bool grab(String key, {bool pointer = false}) {
    final current = _state.shown(value);
    final from = _listWith(current, key);
    if (draft != null || from == null || disabled?.call(key) == true) {
      return false;
    }
    final together = group?.call(key).toSet() ?? const <String>{};
    final keys = List<String>.unmodifiable(
      current.values
          .expand((items) => items)
          .where(
            (k) =>
                k == key ||
                together.contains(k) &&
                    disabled?.call(k) != true &&
                    _takes(current, from, [k]),
          ),
    );
    final shown = _gathered(current, from, key, keys);
    _state.inStep(() {
      _state.current = TransferDraft._(key, keys, from, shown, pointer);
      _say(ReorderEvent.grab, key, shown, keys.length);
    });
    return true;
  }

  bool moveTo(String list, int index) {
    final held = draft;
    if (held == null || _state.settling || !_takes(lists, list, held.keys)) {
      return false;
    }
    final next = _transfer(lists, held.keys, list, index);
    if (identical(lists, next)) return false;
    _state.inStep(() {
      _state.current = TransferDraft._(
        held.key,
        held.keys,
        held.from,
        next,
        held.pointer,
      );
      _state.moved = true;
      _say(ReorderEvent.move, held.key, next, held.keys.length);
    });
    return true;
  }

  bool _commit(TransferChange change) => _request.run(
    () {
      onChange?.call(change);
      return !change.cancelled;
    },
    () {
      if (!controlled) {
        _value = change.value;
        _rebase();
      }
    },
  );

  bool drop({ActionInput input = const ActionInput()}) {
    final held = draft;
    if (held == null || _state.settling) return false;
    final to = _listWith(held.lists, held.key)!;
    final moving = held.keys.toSet();
    final before = _state.shown(value);
    late bool accepted;
    _state.inStep(() {
      accepted = _state.drop(
        changed: !_same(held.lists, before),
        controlled: controlled,
        commit: () => _commit(
          TransferChange(
            held.lists,
            held.pointer ? ReorderReason.drag : ReorderReason.moveKey,
            held.key,
            held.from,
            to,
            held.lists[to]!.indexOf(held.key),
            input,
            moved: [
              for (final entry in before.entries)
                for (final key in entry.value)
                  if (moving.contains(key)) (key: key, from: entry.key),
            ],
          ),
        ),
        cancel: cancel,
        refresh: _previewExpired,
      );
      _say(
        accepted ? ReorderEvent.drop : ReorderEvent.cancel,
        held.key,
        accepted ? held.lists : _state.shown(value),
        held.keys.length,
      );
    });
    return accepted;
  }

  bool cancel() {
    final held = draft;
    if (held == null) return false;
    _state.inStep(() {
      _state.clearActive();
      _say(
        ReorderEvent.cancel,
        held.key,
        _state.shown(value),
        held.keys.length,
      );
    });
    return true;
  }

  bool move(String key, String list, int index) {
    final from = _listWith(value, key);
    if (from == null || !_takes(value, list, [key])) return false;
    final next = _transfer(value, [key], list, index);
    if (identical(next, value) ||
        !_commit(
          TransferChange(
            next,
            ReorderReason.imperative,
            key,
            from,
            list,
            index,
            const ActionInput(),
          ),
        )) {
      return false;
    }
    _say(ReorderEvent.drop, key, next, 1);
    return true;
  }

  /// Returning false on Tab lets the renderer perform its normal focus traversal.
  bool handleKey(
    String key,
    String pressed, {
    bool rtl = false,
    ActionInput input = const ActionInput(),
  }) {
    final held = draft;
    final modified = input.control || input.alt || input.meta;
    final activate = pressed == ' ' || pressed == 'Enter';
    if (held == null) return !modified && activate && grab(key);
    if (held.pointer || _state.settling) return true;
    final list = _listWith(lists, held.key)!;
    // The block's place among the other items in its list.
    final index = lists[list]!.indexOf(held.keys.first);
    switch (pressed) {
      case 'Tab':
        cancel();
        return false;
      case ' ':
      case 'Enter':
        drop(input: input);
      case 'Escape':
        cancel();
      case 'ArrowUp':
        moveTo(list, index - 1);
      case 'ArrowDown':
        moveTo(list, index + 1);
      case 'Home':
        moveTo(list, 0);
      case 'End':
        moveTo(list, lists[list]!.length);
      case 'ArrowLeft':
      case 'ArrowRight':
        if (modified) break;
        final direction = (pressed == 'ArrowRight') != rtl ? 1 : -1;
        final names = (order?.call() ?? value.keys).toList();
        for (
          var i = names.indexOf(list) + direction;
          i >= 0 && i < names.length;
          i += direction
        ) {
          if (moveTo(names[i], index)) break;
        }
    }
    return true;
  }

  void dispose() => _state.clear();
}
