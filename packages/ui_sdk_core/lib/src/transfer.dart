import 'canvas_viewport.dart';
import 'change_request.dart';
import 'controller.dart';
import 'draft_move.dart';
import 'reorder.dart';

typedef TransferLists = Map<String, List<String>>;

class TransferDraft {
  const TransferDraft._(this.key, this.from, this.lists, this.pointer);
  final String key, from;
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
    ActionInput input,
  ) : details = ActionDetails(input);
  final String key, from, to;
  final int index;
  final ActionDetails details;
}

class TransferMessage {
  const TransferMessage(
    this.type,
    this.key,
    this.list,
    this.position,
    this.total,
  );
  final ReorderEvent type;
  final String key, list;
  final int position, total;

  String describe(String label, String listLabel) {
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

/// Transfer one item between lists, including empty destinations. Item keys
/// identify an item across the entire board and list keys retain their order.
class TransferController with ControllerNotifications {
  TransferController({
    required Map<String, Iterable<String>> initial,
    this.order,
    this.accepts,
    this.disabled,
    this.controlled = false,
    this.onChange,
  }) : _value = _snapshot(initial);

  final Iterable<String> Function()? order;
  final bool Function(String key, String list)? accepts;
  final bool Function(String key)? disabled;
  final bool controlled;
  final void Function(TransferChange change)? onChange;
  final _state = DraftMove<TransferDraft>();
  final _request = ChangeRequest();
  TransferLists _value;
  TransferLists get value => _value;
  TransferDraft? get draft => _state.current;
  TransferLists get lists => draft?.lists ?? value;
  TransferMessage? _message;
  TransferMessage? get message => _message;

  static TransferLists _snapshot(Map<String, Iterable<String>> lists) {
    final seen = <String>{};
    final result = <String, List<String>>{};
    for (final entry in lists.entries) {
      final keys = List<String>.unmodifiable(entry.value);
      for (final key in keys) {
        if (!seen.add(key))
          throw ArgumentError('Duplicate transfer item "$key".');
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
          !keys.indexed.every((e) => other[e.$1] == e.$2))
        return false;
    }
    return true;
  }

  static TransferLists _transfer(
    TransferLists src,
    String key,
    String from,
    String to,
    int index,
  ) {
    final target = [...?src[to]]..remove(key);
    final at = index.clamp(0, target.length);
    if (from == to && src[from]!.indexOf(key) == at) return src;
    target.insert(at, key);
    return Map.unmodifiable({
      ...src,
      if (from != to)
        from: List<String>.unmodifiable(src[from]!.where((k) => k != key)),
      to: List<String>.unmodifiable(target),
    });
  }

  bool _allowed(String key, String from, String to) =>
      from == to || accepts?.call(key, to) != false;

  void syncLists(Map<String, Iterable<String>> lists) {
    final next = _snapshot(lists);
    _request.sync(() {
      // The order of the list keys also sets keyboard traversal order.
      final names = value.keys.toList();
      if (_same(value, next) &&
          next.keys.indexed.every((e) => names[e.$1] == e.$2))
        return;
      _value = next;
      _rebase();
      notifyListeners();
    });
  }

  void _rebase() {
    final held = draft;
    if (held == null) return;
    final from = _listWith(value, held.key);
    if (_state.settling || from == null) {
      _state.clear();
      return;
    }
    var next = value;
    if (_state.moved) {
      final to = _listWith(held.lists, held.key)!;
      final target = value[to];
      if (target == null || !_allowed(held.key, from, to)) {
        _state.clear();
        return;
      }
      final before = held.lists[to]!.takeWhile((k) => k != held.key);
      next = _transfer(
        value,
        held.key,
        from,
        to,
        before.where(target.contains).length,
      );
    }
    _state.current = TransferDraft._(held.key, from, next, held.pointer);
  }

  void _say(ReorderEvent type, String key, TransferLists shown) {
    final list = _listWith(shown, key) ?? '';
    final items = shown[list];
    _message = TransferMessage(
      type,
      key,
      list,
      (items?.indexOf(key) ?? 0) + 1,
      items?.length ?? 0,
    );
    notifyListeners();
  }

  bool grab(String key, {bool pointer = false}) {
    final from = _listWith(value, key);
    if (draft != null || from == null || disabled?.call(key) == true)
      return false;
    _state.current = TransferDraft._(key, from, value, pointer);
    _say(ReorderEvent.grab, key, value);
    return true;
  }

  bool moveTo(String list, int index) {
    final held = draft;
    if (held == null || _state.settling) return false;
    final from = _listWith(lists, held.key)!;
    if (!_allowed(held.key, from, list)) return false;
    final next = _transfer(lists, held.key, from, list, index);
    if (identical(lists, next)) return false;
    _state.current = TransferDraft._(held.key, held.from, next, held.pointer);
    _state.moved = true;
    _say(ReorderEvent.move, held.key, next);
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
    final accepted = _state.drop(
      changed: !_same(held.lists, value),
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
        ),
      ),
      cancel: cancel,
      refresh: notifyListeners,
    );
    _say(
      accepted ? ReorderEvent.drop : ReorderEvent.cancel,
      held.key,
      accepted ? held.lists : value,
    );
    return accepted;
  }

  bool cancel() {
    final held = draft;
    if (held == null) return false;
    _state.clear();
    _say(ReorderEvent.cancel, held.key, value);
    return true;
  }

  bool move(String key, String list, int index) {
    final from = _listWith(value, key);
    if (from == null || !_allowed(key, from, list)) return false;
    final next = _transfer(value, key, from, list, index);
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
        ))
      return false;
    _say(ReorderEvent.drop, key, next);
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
    final index = lists[list]!.indexOf(held.key);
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
