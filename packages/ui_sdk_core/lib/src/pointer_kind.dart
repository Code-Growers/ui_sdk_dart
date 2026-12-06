/// A media query a renderer watches, like the browser's `MediaQueryList`.
abstract interface class MediaQueryWatch {
  /// Whether the query matches now.
  bool get matches;

  /// The query as the browser parsed it, which is `not all` for a feature it
  /// doesn't know.
  String get media;

  /// Hears each change. Returns the function that stops it.
  void Function() listen(void Function() onChange);
}

/// Where media queries come from, like a window's `matchMedia`. Pointer kinds
/// on the same view share its queries and their listeners.
abstract interface class MediaQueryView {
  MediaQueryWatch matchMedia(String query);
}

/// How precise a pointer is: [fine] for a mouse, trackpad or stylus, [coarse]
/// for a finger, [none] without one, or [unknown] before it's known.
enum PointerPrecision { fine, coarse, none, unknown }

/// Whether a pointer can hover, or [unknown] before it's known.
enum PointerHover { hover, none, unknown }

/// Everything a pointer kind knows, named after the media features it reads.
typedef PointerKindState = ({
  PointerPrecision pointer,
  PointerHover hover,
  PointerPrecision anyPointer,
  PointerHover anyHover,
});

/// What a server or the first render assumes: fields left null are unknown.
typedef PointerKindGuess = ({PointerPrecision? pointer, PointerHover? hover});

const _features = {
  'pointerFine': '(pointer: fine)',
  'pointerCoarse': '(pointer: coarse)',
  'pointerNone': '(pointer: none)',
  'hover': '(hover: hover)',
  'hoverNone': '(hover: none)',
  'anyFine': '(any-pointer: fine)',
  'anyCoarse': '(any-pointer: coarse)',
  'anyNone': '(any-pointer: none)',
  'anyHover': '(any-hover: hover)',
  'anyHoverNone': '(any-hover: none)',
};

final class _Shared {
  _Shared(MediaQueryView view)
    : queries = {
        for (final MapEntry(:key, :value) in _features.entries)
          key: view.matchMedia(value),
      };

  final Map<String, MediaQueryWatch> queries;
  final listeners = <void Function()>{};
  final stops = <void Function()>[];

  void notify() {
    for (final listener in [...listeners]) {
      listener();
    }
  }
}

final _sharedByView = Expando<_Shared>('pointer kind queries');

_Shared? _sharedOf(MediaQueryView? view) {
  if (view == null) return null;
  return _sharedByView[view] ??= _Shared(view);
}

// A browser that doesn't know a feature matches none of its values, which
// reads as unknown.
PointerPrecision _precision(
  MediaQueryWatch fine,
  MediaQueryWatch coarse,
  MediaQueryWatch none,
) => fine.matches
    ? PointerPrecision.fine
    : coarse.matches
    ? PointerPrecision.coarse
    : none.matches
    ? PointerPrecision.none
    : PointerPrecision.unknown;

PointerHover _hovering(MediaQueryWatch hover, MediaQueryWatch none) =>
    hover.matches
    ? PointerHover.hover
    : none.matches
    ? PointerHover.none
    : PointerHover.unknown;

PointerKindState _read(_Shared shared) {
  final q = shared.queries;
  return (
    pointer: _precision(
      q['pointerFine']!,
      q['pointerCoarse']!,
      q['pointerNone']!,
    ),
    hover: _hovering(q['hover']!, q['hoverNone']!),
    anyPointer: _precision(q['anyFine']!, q['anyCoarse']!, q['anyNone']!),
    anyHover: _hovering(q['anyHover']!, q['anyHoverNone']!),
  );
}

/// The device's pointer: whether it's a finger or a mouse, and whether it can
/// hover, for behavior like opening on tap where nothing hovers. Upstream's
/// `createPointerKind`.
///
/// Without a [view], like on a server, it stays at [initialState], which is
/// [initial] with unknown for the rest. Every pointer kind on a view shares
/// its queries and one set of listeners.
final class PointerKind {
  PointerKind({PointerKindGuess? initial, MediaQueryView? view})
    : _view = view,
      initialState = (
        pointer: initial?.pointer ?? PointerPrecision.unknown,
        hover: initial?.hover ?? PointerHover.unknown,
        anyPointer: PointerPrecision.unknown,
        anyHover: PointerHover.unknown,
      ) {
    _state = initialState;
  }

  final MediaQueryView? _view;

  /// What the server and the first render show.
  final PointerKindState initialState;
  late PointerKindState _state;
  final _listeners = <void Function(PointerKindState)>[];

  /// What the pointer kind knows now. The same record until something
  /// changes.
  PointerKindState get() {
    final shared = _sharedOf(_view);
    if (shared == null) return _state;
    final next = _read(shared);
    if (next != _state) _state = next;
    return _state;
  }

  void _notify() {
    final next = get();
    for (final listener in [..._listeners]) {
      listener(next);
    }
  }

  /// Hears every change, like a mouse plugged into a tablet. Returns the
  /// function that stops it.
  void Function() subscribe(void Function(PointerKindState state) listener) {
    // A wrapper per subscription, so the same listener subscribed twice
    // stops once per call.
    void entry(PointerKindState state) => listener(state);
    _listeners.add(entry);
    final shared = _sharedOf(_view);
    if (_listeners.length == 1 && shared != null) {
      if (shared.listeners.isEmpty) {
        for (final query in shared.queries.values) {
          shared.stops.add(query.listen(shared.notify));
        }
      }
      shared.listeners.add(_notify);
    }
    var stopped = false;
    return () {
      if (stopped) return;
      stopped = true;
      _listeners.remove(entry);
      if (_listeners.isNotEmpty || shared == null) return;
      if (!shared.listeners.remove(_notify) || shared.listeners.isNotEmpty) {
        return;
      }
      for (final stop in shared.stops) {
        stop();
      }
      shared.stops.clear();
    };
  }
}

/// A guess at the pointer from a request's `Sec-CH-UA-Mobile` header, for
/// [PointerKind]'s `initial`: a finger without hover on a phone, a mouse
/// otherwise. Only Chromium browsers send it, so it's empty without one.
PointerKindGuess pointerKindOf(String? mobileHint) =>
    switch (mobileHint?.trim()) {
      '?1' => (pointer: PointerPrecision.coarse, hover: PointerHover.none),
      '?0' => (pointer: PointerPrecision.fine, hover: PointerHover.hover),
      _ => (pointer: null, hover: null),
    };
