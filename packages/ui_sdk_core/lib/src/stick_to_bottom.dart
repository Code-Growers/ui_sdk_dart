import 'controller.dart';

/// Where a log stands.
class StickToBottomState {
  const StickToBottomState({
    required this.following,
    required this.atBottom,
    required this.unseen,
  });

  /// Whether new content scrolls into view.
  final bool following;

  /// Whether the end is in view now.
  final bool atBottom;

  /// Whether content arrived below while not following. Clears at the bottom.
  final bool unseen;

  @override
  bool operator ==(Object other) =>
      other is StickToBottomState &&
      other.following == following &&
      other.atBottom == atBottom &&
      other.unseen == unseen;

  @override
  int get hashCode => Object.hash(following, atBottom, unseen);

  @override
  String toString() =>
      'StickToBottomState(following: $following, atBottom: $atBottom, '
      'unseen: $unseen)';
}

/// The scroller a [StickToBottom] follows, as a renderer exposes it. [R] is
/// a rendered row.
abstract interface class StickToBottomScroller<R extends Object> {
  double get scrollTop;

  /// Sets the scroll position, clamped as the platform clamps it.
  set scrollTop(double value);
  double get scrollHeight;
  double get clientHeight;

  /// Scrolls smoothly to [top].
  void smoothScrollTo(double top);

  /// The rows in content order, inside any wrapper of their own, like a
  /// scroll area's content.
  List<R> get rows;

  /// A row's top and bottom relative to the scroller's top edge, or null
  /// when it draws no box, like a hidden one.
  ({double top, double bottom})? rowBox(R row);

  /// Whether [row] is still in the scroller.
  bool contains(R row);
}

/// Keeps a growing log scrolled to its end: a chat streaming a reply, a
/// build log, a terminal. While the reader is at the bottom it follows new
/// content; once they scroll up it stops, so they can read, and says how far
/// behind they are; scrolling back down, or [scrollToBottom], follows again.
/// Older content loaded above keeps what's in view still.
///
/// The renderer calls [connect] once the scroller mounts, [scrolled] on each
/// scroll event, [resized] when the scroller or its rows change size or rows
/// come and go, and [wheel], [touchMove] and [keydown] for the reader's
/// intent. It turns the platform's own scroll anchoring off.
class StickToBottom<R extends Object> with ControllerNotifications {
  StickToBottom({this.threshold = 24, bool initial = true, this.onChange})
    : _state = StickToBottomState(
        following: initial,
        atBottom: true,
        unseen: false,
      );

  /// How close to the end, in pixels, still counts as at the bottom.
  final double threshold;

  /// Runs when [state] changes.
  final void Function(StickToBottomState state)? onChange;

  StickToBottomState _state;
  StickToBottomScroller<R>? _scroller;
  // The scroll position set here last, so its own scrolls don't read as the
  // reader's.
  double? _ours;
  double _lastTop = 0, _lastHeight = 0;
  // The distance from the end saved by prepend, kept until content grows.
  double? _anchor;
  // The first row in view while not following, and where it sits in the
  // content.
  ({R row, double top})? _pinned;

  /// Where the log stands now. The same object until something changes.
  StickToBottomState get state => _state;

  double _distance(StickToBottomScroller<R> el) =>
      el.scrollHeight - el.clientHeight - el.scrollTop;

  void _set({bool? following, bool? atBottom, bool? unseen}) {
    final at = atBottom ?? _state.atBottom;
    final next = StickToBottomState(
      following: following ?? _state.following,
      atBottom: at,
      unseen: !at && (unseen ?? _state.unseen),
    );
    if (next == _state) return;
    _state = next;
    onChange?.call(next);
    notifyListeners();
  }

  void _pin(StickToBottomScroller<R> el) {
    _pinned = null;
    if (_state.following) return;
    final rows = el.rows;
    ({R row, ({double top, double bottom}) box})? found;
    var low = 0, high = rows.length - 1;
    while (low <= high) {
      final middle = (low + high) >> 1;
      var probe = middle;
      ({double top, double bottom})? box;
      while (probe <= high && (box = el.rowBox(rows[probe])) == null) {
        probe++;
      }
      if (box == null) {
        high = middle - 1;
        continue;
      }
      if (box.bottom <= 0) {
        low = probe + 1;
      } else {
        found = (row: rows[probe], box: box);
        high = middle - 1;
      }
    }
    if (found != null && found.box.top < el.clientHeight) {
      _pinned = (row: found.row, top: found.box.top + el.scrollTop);
    }
  }

  void _toEnd(StickToBottomScroller<R> el, {bool smooth = false}) {
    final top = el.scrollHeight - el.clientHeight;
    _ours = top < 0 ? 0 : top.roundToDouble();
    if (smooth) {
      el.smoothScrollTo(top);
    } else {
      el.scrollTop = top;
    }
  }

  /// Follows [scroller]'s end until the returned cleanup runs.
  void Function() connect(StickToBottomScroller<R> scroller) {
    _scroller = scroller;
    _lastHeight = scroller.scrollHeight;
    if (_state.following) _toEnd(scroller);
    _lastTop = scroller.scrollTop;
    return () {
      if (identical(_scroller, scroller)) {
        _scroller = null;
        _pinned = null;
      }
    };
  }

  /// Reads the scroller again after its content changed size or rows went in
  /// or out.
  void resized() {
    final el = _scroller;
    if (el == null) return;
    var unseen = false;
    final anchor = _anchor;
    if (anchor != null && el.scrollHeight != _lastHeight) {
      // Older content went in above: keep the same distance from the end.
      final ours = (el.scrollHeight - el.clientHeight - anchor).roundToDouble();
      _ours = ours;
      el.scrollTop = ours;
      _anchor = null;
    } else if (_state.following) {
      _toEnd(el);
    } else {
      final pinned = _pinned;
      final box = pinned != null && el.contains(pinned.row)
          ? el.rowBox(pinned.row)
          : null;
      final moved = box == null ? 0.0 : box.top + el.scrollTop - pinned!.top;
      if (moved.abs() >= 1) {
        // Content that shrank below the scroll position pulled it back
        // already.
        final clamped = el.scrollTop < _lastTop && _distance(el) < 1;
        final ours = ((clamped ? _lastTop : el.scrollTop) + moved)
            .roundToDouble();
        _ours = ours;
        el.scrollTop = ours;
      }
      unseen = el.scrollHeight - moved > _lastHeight;
    }
    _lastHeight = el.scrollHeight;
    _lastTop = el.scrollTop;
    _pin(el);
    // One change, so content that pushes the end out of view stays unseen.
    _set(atBottom: _distance(el) <= threshold, unseen: unseen ? true : null);
  }

  /// Reads a scroll, the reader's or the platform's.
  ///
  /// Pass false for [fromReader] when no input of the reader came near it, as
  /// when the platform cuts the position short because content shrinks and
  /// grows back within one frame. A scroll up like that goes back to the end
  /// while following. Call [release] before scrolling up from code.
  void scrolled({bool fromReader = true}) {
    final el = _scroller;
    if (el == null) return;
    final top = el.scrollTop;
    final atBottom = _distance(el) <= threshold;
    final ours = _ours;
    if (ours != null && (top - ours).abs() <= 1) {
      // Its own scroll, or the platform finishing it smoothly.
      if (atBottom) _ours = null;
    } else if (top < _lastTop - 1 && !atBottom) {
      if (_state.following && !fromReader) {
        _toEnd(el);
        _lastTop = el.scrollTop;
        return;
      }
      _set(following: false);
    } else if (atBottom) {
      _set(following: true);
    }
    _lastTop = top;
    _set(atBottom: atBottom);
    _pin(el);
  }

  void _intent({bool touch = false}) {
    final el = _scroller;
    if (el == null || el.scrollHeight <= el.clientHeight) return;
    _ours = null;
    if (!touch) _set(following: false);
  }

  /// A wheel going up stops following at once, before any frame lands.
  void wheel(double deltaY) {
    if (deltaY < 0) _intent();
  }

  /// A touch move forgets the scroll set here, so the scroll it makes reads
  /// as the reader's.
  void touchMove() => _intent(touch: true);

  /// A key going up, ArrowUp, PageUp or Home, stops following, unless a
  /// field takes it ([editing]) or a widget inside used it
  /// ([defaultPrevented]).
  void keydown(
    String key, {
    bool defaultPrevented = false,
    bool editing = false,
  }) {
    if (const ['ArrowUp', 'PageUp', 'Home'].contains(key) &&
        !defaultPrevented &&
        !editing) {
      _intent();
    }
  }

  /// Scrolls to the end and follows again.
  void scrollToBottom({bool smooth = false}) {
    _set(following: true);
    final el = _scroller;
    if (el != null) _toEnd(el, smooth: smooth);
  }

  /// Stops following, as if the reader scrolled up.
  void release() {
    _set(following: false);
    final el = _scroller;
    if (el != null) _pin(el);
  }

  /// Keeps the distance from the end through the next growth. Rows added
  /// above keep their place without it; call it right before adding content
  /// whose rows it can't track, like one block that grows at its top.
  void prepend() {
    final el = _scroller;
    // The height as of the last resize, so a call made just after the
    // content changed, or while a change is still unmeasured, keeps the same
    // place.
    if (el != null) _anchor = _lastHeight - el.clientHeight - el.scrollTop;
  }
}
