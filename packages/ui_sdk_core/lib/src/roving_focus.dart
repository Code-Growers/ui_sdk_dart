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
/// binds.
class RovingFocus<P, E extends Object> {
  RovingFocus({
    required this.focusElement,
    this.orientation,
    this.loop,
    this.remembers = true,
    this.disabled,
    this.focusable,
    this.preferred,
    this.move,
  });

  /// Moves platform focus to an element, and returns whether it took it.
  final bool Function(E element) focusElement;
  final RovingOrientation Function()? orientation;
  final bool Function()? loop;

  /// Whether the item focused last keeps the stop, like a toolbar, rather
  /// than the preferred one, like tabs. Defaults to true.
  final bool remembers;
  final bool Function(RovingEntry<P, E> item)? disabled;
  final bool Function(RovingEntry<P, E> item)? focusable;
  final bool Function(RovingEntry<P, E> item)? preferred;
  final String? Function(RovingKey key, RovingMoveContext<P, E> context)? move;

  final _order = <RovingEntry<P, E>>[];
  String? _remembered, _pending, _stop;

  bool _focusable(RovingEntry<P, E> item) => focusable?.call(item) ?? true;
  bool _disabled(RovingEntry<P, E> item) => disabled?.call(item) ?? false;

  /// The items that can take focus now, in document order.
  List<RovingEntry<P, E>> get items =>
      List.unmodifiable(_order.where(_focusable));

  /// The key of the item with the tab stop, as the group's rules put it.
  String? get stop {
    if (_stop != null) return _stop;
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
    if (_pending == key && _focusable(entry) && focusElement(element)) {
      _pending = null;
      if (_stop == key) _stop = null;
    }
    return () {
      _order.remove(entry);
      if (_stop == key && !_order.any((item) => item.key == key)) {
        _stop = null;
      }
    };
  }

  /// Reports that an item took focus, so a group that remembers keeps it.
  void focused(String key) {
    if (remembers) remember(key);
  }

  /// Moves the stop to an item as if focus had landed on it, for an item
  /// whose focus went elsewhere.
  void remember(String key) {
    if (!remembers) return;
    _remembered = key;
    _stop = null;
  }

  void _moveTo(String key) {
    final item = _order.where((item) => item.key == key).firstOrNull;
    if (item != null && _focusable(item) && focusElement(item.element)) {
      _pending = null;
      if (remembers) _remembered = key;
      _stop = null;
      return;
    }
    _pending = key;
    if (remembers) _remembered = key;
    _stop = key;
  }

  /// Focuses an item; one that isn't bound or focusable yet takes the stop
  /// now and focus once it binds.
  void focus(String key) => _moveTo(key);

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
      if (to != from.key) _moveTo(to);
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
    if (to != from) _moveTo(to.key);
    return (key: to.key, from: from.key, shift: press.shift);
  }
}
