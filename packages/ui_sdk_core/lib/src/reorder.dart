import 'dart:math' as math;

import 'canvas_viewport.dart';
import 'change_request.dart';
import 'controller.dart';
import 'drag_pointer.dart';
import 'draft_move.dart';

enum ReorderOrientation { horizontal, vertical, grid }

enum ReorderReason { drag, moveKey, imperative }

enum ReorderEvent { grab, move, drop, cancel }

abstract interface class SortableMessage {
  String get key;
  String describe(String label);
}

abstract interface class SortableDraft {
  String get key;
  List<String> get keys;
  bool get pointer;
}

/// Shared renderer contract for list, grid and outline reorder gestures.
abstract class SortableController<M extends SortableMessage>
    with ControllerNotifications {
  List<String> get order;
  ReorderOrientation get orientation;
  bool Function(String key)? get disabled;
  SortableDraft? get draft;
  M? get message;
  bool grab(String key, {bool pointer = false});
  bool drop({ActionInput input = const ActionInput()});
  bool cancel();
  bool handleKey(
    String key,
    String pressed, {
    bool rtl = false,
    int columns = 1,
    ActionInput input = const ActionInput(),
  });
  bool placePointer(int slot, double sideways, {bool rtl = false});

  int? _keyIndex(String pressed, int index, int last, bool rtl, int columns) {
    final stride = orientation == ReorderOrientation.grid && columns > 0
        ? columns
        : 1;
    return switch (pressed) {
      'Home' => 0,
      'End' => last,
      'ArrowDown' when orientation != ReorderOrientation.horizontal =>
        index + stride,
      'ArrowUp' when orientation != ReorderOrientation.horizontal =>
        index - stride,
      'ArrowRight' when orientation != ReorderOrientation.vertical =>
        index + (rtl ? -1 : 1),
      'ArrowLeft' when orientation != ReorderOrientation.vertical =>
        index + (rtl ? 1 : -1),
      _ => null,
    };
  }

  /// Roving focus for adapters that own their list's tab stop.
  String? focusTarget(
    String key,
    String pressed, {
    bool rtl = false,
    int columns = 1,
  }) {
    final enabled = order
        .where((value) => disabled?.call(value) != true)
        .toList();
    final index = enabled.indexOf(key);
    if (index < 0) return null;
    final target = _keyIndex(pressed, index, enabled.length - 1, rtl, columns);
    if (target == null) return null;
    return enabled[target.clamp(0, enabled.length - 1)];
  }
}

class ReorderMessage implements SortableMessage {
  const ReorderMessage(
    this.type,
    this.key,
    this.count,
    this.position,
    this.total,
  );
  final ReorderEvent type;
  final String key;
  final int count, position, total;

  String describe(String label) {
    final subject = count > 1 ? '$count items' : label;
    final at = 'position $position of $total';
    return switch (type) {
      ReorderEvent.grab => 'Picked up $subject, $at.',
      ReorderEvent.move => '$subject, $at.',
      ReorderEvent.drop => 'Dropped $subject at $at.',
      ReorderEvent.cancel => 'Moved $subject back to $at.',
    };
  }
}

class ReorderChange extends ValueChange<List<String>, ReorderReason> {
  ReorderChange(super.value, super.reason, ActionInput input)
    : details = ActionDetails(input);
  final ActionDetails details;
}

class ReorderDraft implements SortableDraft {
  const ReorderDraft._(this.key, this.keys, this.order, this.pointer);
  final String key;
  final List<String> keys, order;
  final bool pointer;
}

/// Insertion index among the stationary rows. Supply their boxes in list order.
int reorderDropIndex(
  Iterable<CanvasRect> boxes,
  CanvasPoint point,
  ReorderOrientation orientation, {
  bool rtl = false,
}) {
  return boxes.where((box) {
    if (orientation == ReorderOrientation.vertical) {
      return point.y > (box.top + box.bottom) / 2;
    }
    final middle = (box.left + box.right) / 2;
    final passed = rtl ? point.x < middle : point.x > middle;
    if (orientation == ReorderOrientation.horizontal) return passed;
    return point.y > box.bottom || point.y >= box.top && passed;
  }).length;
}

/// Finds where a pointer drag puts its item, from the item's box rather than
/// the pointer: past another item once the box's leading edge passes that
/// item's middle, so where it was grabbed doesn't matter. Create one per drag.
class ReorderDragPosition {
  ReorderDragPosition({required this.box, required this.origin});

  /// The dragged item's box when the press at [origin] began.
  final CanvasRect box;
  final CanvasPoint origin;

  // Where the pointer was when the drag last moved the item, and which way.
  ({double x, double y, bool forward})? _turn;

  /// The item's insertion index among the [stationary] boxes, in list order,
  /// for a pointer at [point]. [index] is the one it has now, and [scrolled]
  /// how far the content scrolled under the drag.
  int indexAt(
    Iterable<CanvasRect> stationary,
    CanvasPoint point,
    ReorderOrientation orientation, {
    required int index,
    bool rtl = false,
    CanvasPoint scrolled = (x: 0, y: 0),
  }) {
    final boxes = stationary.toList();
    int at(double x, double y) =>
        reorderDropIndex(boxes, (x: x, y: y), orientation, rtl: rtl);
    final left = box.left + point.x - origin.x,
        top = box.top + point.y - origin.y;
    final width = box.right - box.left, height = box.bottom - box.top;
    final centerX = left + width / 2, centerY = top + height / 2;
    final edges = orientation == ReorderOrientation.vertical
        ? (at(centerX, top), at(centerX, top + height))
        : (at(left, centerY), at(left + width, centerY));
    final back = math.min(edges.$1, edges.$2),
        ahead = math.max(edges.$1, edges.$2);
    final next = ahead > index && back < index
        ? at(centerX, centerY)
        : ahead > index
        ? ahead
        : math.min(back, index);
    if (next == index) return index;
    // Items still gliding or not yet rendered in their new places read as if
    // the last move hadn't happened, so turning back waits for the pointer, or
    // the content scrolling under it, to.
    final forward = next > index;
    final x = point.x + scrolled.x, y = point.y + scrolled.y;
    if (_turn case final turn? when turn.forward != forward) {
      final dx = (rtl ? -1 : 1) * (x - turn.x), dy = y - turn.y;
      final along =
          orientation == ReorderOrientation.vertical ||
              orientation == ReorderOrientation.grid && dy.abs() >= height / 2
          ? dy
          : dx;
      if ((forward ? along : -along) <= dragThreshold) return index;
    }
    _turn = (x: x, y: y, forward: forward);
    return next;
  }
}

int reorderGridColumns(Iterable<CanvasRect> boxes) {
  final top = boxes.firstOrNull?.top;
  if (top == null) return 1;
  return boxes.takeWhile((box) => (box.top - top).abs() < 1).length;
}

bool _same(List<String> a, List<String> b) =>
    identical(a, b) ||
    a.length == b.length && a.indexed.every((entry) => b[entry.$1] == entry.$2);

/// Moves keys as a block in their source order. The index counts stationary items.
List<String> _move(List<String> order, List<String> keys, int index) {
  final to = index.clamp(0, order.length - keys.length);
  if (keys.indexed.every((e) => order[to + e.$1] == e.$2)) return order;
  final moving = keys.toSet();
  return List.unmodifiable(
    order.where((k) => !moving.contains(k)).toList()..insertAll(to, keys),
  );
}

class ReorderController extends SortableController<ReorderMessage> {
  ReorderController({
    required Iterable<String> initial,
    this.orientation = ReorderOrientation.vertical,
    this.group,
    this.disabled,
    this.onChange,
    this.step,
    this.controlled = false,
  }) : _value = _order(initial);

  final ReorderOrientation orientation;
  final Iterable<String> Function(String key)? group;
  final bool Function(String key)? disabled;
  final void Function(ReorderChange change)? onChange;
  final bool controlled;

  /// Wraps a pickup, preview move, drop or cancellation. Call its commit
  /// synchronously, once. Owner updates and imperative moves run separately.
  final void Function(void Function() commit)? step;
  List<String> _value;
  List<String> get value => _value;
  List<String> get order =>
      _moveState.current?.order ?? _moveState.shown(_value);
  late final _moveState = DraftMove<ReorderDraft, List<String>>(
    (draft) => draft.order,
    _same,
    step: step,
  );
  ReorderDraft? get draft => _moveState.current;
  ReorderMessage? _message;
  ReorderMessage? get message => _message;
  final _request = ChangeRequest();

  static List<String> _order(Iterable<String> order) {
    final copy = List<String>.unmodifiable(order);
    if (copy.length != copy.toSet().length) {
      throw ArgumentError('Reorder item keys must be unique.');
    }
    return copy;
  }

  static int _before(List<String> order, String key, Set<String> moving) =>
      order.takeWhile((v) => v != key).where((v) => !moving.contains(v)).length;

  void syncOrder(Iterable<String> order) {
    final next = _order(order);
    _request.sync(() {
      if (_same(_value, next)) return;
      _value = next;
      _moveState.ownerUpdated(next, _previewExpired);
      _rebase();
      notifyListeners();
    });
  }

  void _previewExpired() {
    _rebase();
    notifyListeners();
  }

  void _rebase() {
    final current = _moveState.current;
    if (current == null) return;
    final base = _moveState.shown(_value);
    if (_moveState.settling || !base.contains(current.key)) {
      _moveState.clearActive();
      return;
    }
    final moving = current.keys.toSet();
    final keys = List<String>.unmodifiable(base.where(moving.contains));
    final membership = base.toSet();
    final index = _moveState.moved
        ? current.order
              .takeWhile((v) => v != current.keys.first)
              .where(membership.contains)
              .length
        : _before(base, current.key, moving);
    _moveState.current = ReorderDraft._(
      current.key,
      keys,
      _move(base, keys, index),
      current.pointer,
    );
  }

  bool grab(String key, {bool pointer = false}) {
    final base = _moveState.shown(_value);
    if (_moveState.current != null ||
        !base.contains(key) ||
        disabled?.call(key) == true) {
      return false;
    }
    final groupKeys = group?.call(key).toSet() ?? {};
    final keys = List<String>.unmodifiable(
      base.where(
        (v) => v == key || groupKeys.contains(v) && disabled?.call(v) != true,
      ),
    );
    final index = _before(base, key, keys.toSet());
    final shown = _move(base, keys, index);
    _moveState.inStep(() {
      _moveState.current = ReorderDraft._(key, keys, shown, pointer);
      _say(ReorderEvent.grab, key, keys.length, shown);
    });
    return true;
  }

  bool moveTo(int index) {
    final current = _moveState.current;
    if (current == null || _moveState.settling) return false;
    final next = _move(current.order, current.keys, index);
    if (identical(current.order, next)) return false;
    _moveState.inStep(() {
      _moveState.moved = true;
      _moveState.current = ReorderDraft._(
        current.key,
        current.keys,
        next,
        current.pointer,
      );
      _say(ReorderEvent.move, current.key, current.keys.length, next);
    });
    return true;
  }

  void _say(ReorderEvent type, String key, int count, List<String> order) {
    _message = ReorderMessage(
      type,
      key,
      count,
      order.indexOf(key) + 1,
      order.length,
    );
    notifyListeners();
  }

  bool _commit(
    List<String> next,
    ReorderReason reason, [
    ActionInput input = const ActionInput(),
  ]) {
    final change = ReorderChange(next, reason, input);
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

  /// A controlled drop keeps the preview until the owner responds or one second passes.
  bool drop({ActionInput input = const ActionInput()}) {
    final current = _moveState.current;
    if (current == null || _moveState.settling) return false;
    final changed = !_same(current.order, _moveState.shown(_value));
    late bool accepted;
    _moveState.inStep(() {
      accepted = _moveState.drop(
        changed: changed,
        controlled: controlled,
        commit: () => _commit(
          current.order,
          current.pointer ? ReorderReason.drag : ReorderReason.moveKey,
          input,
        ),
        cancel: cancel,
        refresh: _previewExpired,
      );
      _say(
        accepted ? ReorderEvent.drop : ReorderEvent.cancel,
        current.key,
        current.keys.length,
        accepted ? current.order : _moveState.shown(_value),
      );
    });
    return accepted;
  }

  bool cancel() {
    final current = _moveState.current;
    if (current == null) return false;
    _moveState.inStep(() {
      _moveState.clearActive();
      _say(
        ReorderEvent.cancel,
        current.key,
        current.keys.length,
        _moveState.shown(_value),
      );
    });
    return true;
  }

  bool move(String key, int index) {
    if (!_value.contains(key)) return false;
    final next = _move(_value, [key], index);
    if (identical(next, _value) || !_commit(next, ReorderReason.imperative)) {
      return false;
    }
    _say(ReorderEvent.drop, key, 1, next);
    return true;
  }

  @override
  bool placePointer(int slot, double sideways, {bool rtl = false}) =>
      moveTo(slot);

  /// Tab cancels and returns false to let normal focus traversal continue.
  bool handleKey(
    String key,
    String pressed, {
    bool rtl = false,
    int columns = 1,
    ActionInput input = const ActionInput(),
  }) {
    final current = _moveState.current;
    final modified = input.meta || input.control || input.alt;
    final activate = pressed == ' ' || pressed == 'Enter';
    if (current == null) return !modified && activate && grab(key);
    if (current.pointer || _moveState.settling) return true;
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
    final index = current.order.indexOf(current.keys.first),
        last = order.length - current.keys.length;
    final target = _keyIndex(pressed, index, last, rtl, columns);
    if (target != null && target >= 0 && target <= last) moveTo(target);
    return true;
  }

  void dispose() => _moveState.clear();
}
