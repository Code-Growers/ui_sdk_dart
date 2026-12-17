import 'dart:async';

/// A key pressed on an item of a roving group, with its modifiers.
class RovingKey {
  const RovingKey(
    this.key, {
    this.shift = false,
    this.alt = false,
    this.control = false,
    this.meta = false,
  });
  final String key;
  final bool shift, alt, control, meta;
}

/// A bound item of a roving group: its key, the props of its newest render,
/// and its element.
class RovingEntry<P, E extends Object> {
  RovingEntry._(this.key, this.props, this.element);
  final String key;
  final E element;
  P props;
}

/// What a custom [RovingFocus.move] gets besides the key.
typedef RovingMoveContext<P, E extends Object> = ({
  RovingEntry<P, E> from,
  List<RovingEntry<P, E>> items,
  bool rtl,
});

/// Where a key press moved focus: the key it went to, the key it left, and
/// whether Shift was held, so a list can extend its selection.
typedef RovingMove = ({String key, String from, bool shift});

/// Which arrows move focus in a roving group without a custom move.
enum RovingOrientation { horizontal, vertical, both }

/// One tab stop for a group of items and arrow keys between them, as the
/// WAI-ARIA practices ask of toolbars, listboxes and trees. Items join with
/// [bind] in document order. The stop goes to the item focused last (with
/// [remembers]), else the first preferred enabled item, else the first
/// enabled one, else the first that can take focus.
///
/// A custom [move] serves any other shape, like a grid or a board of cards
/// (see `spatialMove`): it names the key focus goes to for a press, or null
/// to leave the press alone. The key may be one that isn't bound or can't
/// take focus yet: the stop moves to it at once, and focus follows when it
/// binds or, after a re-render, at [check], as long as focus is still where
/// the move left it ([activeElement]). A key no item takes by the next task
/// gives the stop back to the group's rules.
class RovingFocus<P, E extends Object> {
  RovingFocus({
    required this.focusElement,
    this.activeElement,
    this.orientation,
    this.loop,
    this.remembers = true,
    this.disabled,
    this.focusable,
    this.preferred,
    this.move,
    this.reveal,
    this.reportsBlur = false,
  });

  /// Whether the renderer calls [blurred] when an item loses focus, so the
  /// group knows an item removed with focus had it after focus dropped to the
  /// page, and takes focus back when its element binds again under a new key.
  final bool reportsBlur;

  /// Moves platform focus to an element, and returns whether it took it.
  final bool Function(E element) focusElement;

  /// The element with platform focus, or null while the page has it, like
  /// after the focused element left. A pending move only takes focus that is
  /// still where the move left it. Without it, a pending move always does.
  final E? Function()? activeElement;
  final RovingOrientation Function()? orientation;
  final bool Function()? loop;

  /// Whether the item focused last keeps the stop, like a toolbar, rather
  /// than the preferred one, like tabs. Defaults to true.
  final bool remembers;
  final bool Function(RovingEntry<P, E> item)? disabled;
  final bool Function(RovingEntry<P, E> item)? focusable;
  final bool Function(RovingEntry<P, E> item)? preferred;
  final String? Function(RovingKey key, RovingMoveContext<P, E> context)? move;

  /// Requests the rendering of a target that cannot take focus yet.
  final void Function(String key)? reveal;

  final _order = <RovingEntry<P, E>>[];
  String? _remembered, _stop;
  _PendingMove<E>? _pending;
  // The item element with focus, from [focused] until [blurred].
  E? _holder;

  bool _focusable(RovingEntry<P, E> item) => focusable?.call(item) ?? true;
  bool _disabled(RovingEntry<P, E> item) => disabled?.call(item) ?? false;

  /// The items that can take focus now, in document order.
  List<RovingEntry<P, E>> get items =>
      List.unmodifiable(_order.where(_focusable));

  /// The key of the item with the tab stop, as the group's rules put it.
  String? get stop {
    if (_stop != null) return _stop;
    if (!remembers) {
      final active = activeElement?.call() ?? _holder;
      if (active != null) {
        for (final item in _order) {
          if (item.element == active && _focusable(item)) return item.key;
        }
      }
    }
    String? firstFocusable, firstEnabled, firstPreferred;
    for (final item in _order) {
      if (!_focusable(item)) continue;
      if (_remembered != null && item.key == _remembered) return _remembered;
      firstFocusable ??= item.key;
      if (!_disabled(item)) {
        firstEnabled ??= item.key;
        if (firstPreferred == null && preferred?.call(item) == true) {
          firstPreferred = item.key;
        }
      }
    }
    return firstPreferred ?? firstEnabled ?? firstFocusable;
  }

  /// `0` for the item with the stop, else `-1`, for a tab index.
  int tabIndex(String key) => stop == key ? 0 : -1;

  /// Joins a bound item. Returns its cleanup.
  void Function() bind(E element, String key, P props) {
    final entry = RovingEntry<P, E>._(key, props, element);
    _order.add(entry);
    // The same element joining again under a new key, like an item whose
    // value changed while it had focus, keeps the stop it had and takes
    // focus back.
    final left = _pending;
    if (left != null && left.left && left.from == element) {
      final was = left.key;
      left.key = key;
      if (_remembered == was) _remembered = key;
      if (_stop == was) _stop = key;
    }
    if (_pending?.key == key) _focusPending();
    return () {
      // An element removed with focus fires no blur, and focus drops to the
      // page.
      final active = activeElement?.call();
      final had = active == element || (active == null && _holder == element);
      final hadStop = stop == key;
      if (_holder == element) _holder = null;
      _order.remove(entry);
      if (_stop == key && !_order.any((item) => item.key == key)) {
        _stop = null;
      }
      // The item with the stop may render again as a new element, or the
      // same one under a new key: focus follows it there if it binds by the
      // next task, unless a move already sends focus elsewhere.
      if (had && (_pending == null || _pending!.late) && hadStop) {
        final waiting = _pending;
        final wait = _pending = _PendingMove<E>(key, element, left: true);
        _stop = key;
        Timer.run(() {
          if (!identical(_pending, wait)) return;
          _pending = waiting;
          if (_stop == wait.key) _stop = null;
        });
      }
    };
  }

  /// Reports that an item took focus, so a group that remembers keeps it.
  void focused(String key) {
    if (reportsBlur) {
      _holder = _order.where((item) => item.key == key).firstOrNull?.element;
    }
    if (remembers) remember(key);
  }

  /// Reports that an item's element lost focus. Some browsers blur an
  /// element as it leaves the page, so a renderer reports a blur a microtask
  /// later: an item that leaves first keeps the focus it had, and takes it
  /// back if its element binds again by the next task.
  void blurred(String key) {
    final item = _order.where((item) => item.key == key).firstOrNull;
    if (item != null && _holder == item.element) _holder = null;
    final pending = _pending;
    final active = activeElement?.call();
    if (pending != null &&
        active != null &&
        active != pending.from &&
        !_order.any(
          (item) => item.key == pending.key && item.element == active,
        )) {
      _pending = null;
      if (_stop == pending.key) _stop = null;
    }
  }

  /// Moves the stop to an item as if focus had landed on it, for an item
  /// whose focus went elsewhere.
  void remember(String key) {
    if (!remembers) return;
    _remembered = key;
    _stop = null;
  }

  // Focuses the item a move waits for, once it's bound and can take focus,
  // unless focus went elsewhere since the move.
  void _focusPending() {
    final pending = _pending;
    if (pending == null) return;
    final active = activeElement?.call();
    final item = _order.where((item) => item.key == pending.key).firstOrNull;
    final untouched = active == null || active == pending.from;
    if (untouched) {
      if (item == null || !_focusable(item) || !focusElement(item.element)) {
        return;
      }
      if (!identical(_pending, pending)) return;
      if (remembers) _remembered = pending.key;
    } else if (active == item?.element && remembers) {
      _remembered = pending.key;
    }
    _pending = null;
    if (_stop == pending.key) _stop = null;
  }

  void _moveTo(String key, E? from) {
    final item = _order.where((item) => item.key == key).firstOrNull;
    if (item != null && _focusable(item) && focusElement(item.element)) {
      _pending = null;
      if (remembers) _remembered = key;
      _stop = null;
      return;
    }
    final move = _PendingMove<E>(key, from);
    _pending = move;
    _stop = key;
    reveal?.call(key);
    // Keep an available tab stop if the target takes longer to render.
    Timer.run(() {
      if (!identical(_pending, move)) return;
      _focusPending();
      if (!identical(_pending, move)) return;
      move.late = true;
      if (_stop == key) _stop = null;
    });
  }

  /// Focuses an item; one that isn't bound or focusable yet takes the stop
  /// now and focus once it binds.
  void focus(String key) => _moveTo(key, activeElement?.call());

  /// Re-reads the items after a render that may have changed whether one can
  /// take focus, and focuses the item a move waits for once it can.
  void check() => _focusPending();

  /// Moves focus for a key pressed on [element]. Returns where it went, or
  /// null when the key isn't the group's. At either end without [loop], the
  /// key is the one it left.
  RovingMove? keydown(E element, RovingKey press, {bool rtl = false}) {
    if (press.alt) return null;
    final list = items;
    final from = list.where((item) => item.element == element).firstOrNull;
    if (from == null) return null;
    final custom = move;
    if (custom != null) {
      final to = custom(press, (from: from, items: list, rtl: rtl));
      if (to == null) return null;
      if (to != from.key) {
        _moveTo(to, element);
      } else {
        _pending = null;
        _stop = null;
      }
      return (key: to, from: from.key, shift: press.shift);
    }
    if (press.control || press.meta) return null;
    final dir = orientation?.call() ?? RovingOrientation.vertical;
    final forward = rtl ? 'ArrowLeft' : 'ArrowRight';
    final backward = rtl ? 'ArrowRight' : 'ArrowLeft';
    final Object? step = switch (press.key) {
      'Home' => 'first',
      'End' => 'last',
      'ArrowDown' when dir != RovingOrientation.horizontal => 1,
      'ArrowUp' when dir != RovingOrientation.horizontal => -1,
      final k when k == forward && dir != RovingOrientation.vertical => 1,
      final k when k == backward && dir != RovingOrientation.vertical => -1,
      _ => null,
    };
    if (step == null) return null;
    final index = list.indexOf(from), count = list.length;
    final int next;
    if (step == 'first') {
      next = 0;
    } else if (step == 'last') {
      next = count - 1;
    } else if (loop?.call() ?? false) {
      next = ((index + (step as int)) % count + count) % count;
    } else {
      next = (index + (step as int)).clamp(0, count - 1);
    }
    final to = list[next];
    if (to != from) {
      _moveTo(to.key, element);
    } else {
      _pending = null;
      _stop = null;
    }
    return (key: to.key, from: from.key, shift: press.shift);
  }
}

class _PendingMove<E> {
  _PendingMove(this.key, this.from, {this.left = false});
  String key;
  final E? from;

  /// Whether the move waits for the item that left with focus.
  final bool left;
  bool late = false;
}
