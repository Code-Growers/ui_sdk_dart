import 'dart:async';
import 'dart:math' as math;
import 'change_request.dart';
import 'controller.dart';
import 'drawer.dart' show DrawerPhysics;
import 'observation.dart';
import 'spring.dart';

enum CarouselAlign { start, center, end }

enum CarouselReason {
  previous,
  next,
  indicator,
  itemPress,
  keyboard,
  drag,
  autoplay,
  focus,
  toggle,
  imperative,
  scroll;

  /// Touch swipes and mouse or pen drags share the same page-change reason.
  static const swipe = drag;
}

enum CarouselPause { hover, hidden, offscreen, touch, drag }

typedef CarouselScrollMargin = ({double start, double end});
typedef CarouselSlideBox = ({double start, double size});

/// A slide is in view when at least half the smaller of it and the viewport is visible.
bool carouselSlideInView(double start, double size, double viewport) {
  final overlap = math.min(start + size, viewport) - math.max(start, 0.0);
  return size > 0 &&
      viewport > 0 &&
      overlap >= math.min(size, viewport) / 2 - .5;
}

/// A page spring retargets from the current scroll offset and keeps its velocity.
class CarouselPageSpring {
  SpringMotion? _motion;
  double _start = 0;
  bool get moving => _motion != null;

  SpringMotion move(
    double from,
    double to,
    double now, {
    double? releaseVelocity,
  }) {
    final previous = _motion;
    final elapsed = now - _start;
    final velocity =
        releaseVelocity ??
        (previous != null &&
                elapsed >= 0 &&
                elapsed < previous.duration.inMilliseconds
            ? previous.velocity(elapsed)
            : 0.0);
    _start = now;
    return _motion = SpringMotion(
      from: from,
      to: to,
      response: .34,
      dampingRatio: velocity.abs() >= .5 ? .88 : 1,
      initialVelocity: velocity,
    );
  }

  void stop() => _motion = null;
}

class CarouselPage {
  const CarouselPage(this.slides, this.position);
  final List<int> slides;
  final double position;
}

List<CarouselPage> carouselPages(
  List<CarouselSlideBox> slides, {
  required double viewport,
  required double maxScroll,
  double paddingStart = 0,
  List<CarouselScrollMargin>? margins,
  int? perPage = 1,
  CarouselAlign align = CarouselAlign.start,
  bool clampToTrack = true,
}) {
  final groups = <List<int>>[];
  for (var i = 0; i < slides.length; i++) {
    final group = groups.lastOrNull, slide = slides[i];
    if (group != null &&
        (perPage == null
            ? slide.start + slide.size - slides[group.first].start <=
                  viewport + .5
            : group.length < perPage)) {
      group.add(i);
    } else {
      groups.add([i]);
    }
  }
  final pages = <CarouselPage>[];
  for (final group in groups) {
    final first = slides[group.first], last = slides[group.last];
    // Group leaders already represent the snap area for their entire page.
    final margin = perPage == 1 && margins != null
        ? margins[group.first]
        : null;
    final start = first.start - (margin?.start ?? 0);
    final end = last.start + last.size + (margin?.end ?? 0);
    final spare = viewport - (end - start);
    final shift = switch (align) {
      CarouselAlign.start => 0.0,
      CarouselAlign.center => spare / 2,
      CarouselAlign.end => spare,
    };
    final natural = start - shift - paddingStart;
    final pos = clampToTrack
        ? natural.clamp(0.0, math.max(0.0, maxScroll))
        : natural;
    if (pages.isNotEmpty && (pages.last.position - pos).abs() < 1) {
      final previous = pages.removeLast();
      pages.add(
        CarouselPage(
          List.unmodifiable([...previous.slides, ...group]),
          previous.position,
        ),
      );
    } else {
      pages.add(CarouselPage(List.unmodifiable(group), pos.toDouble()));
    }
  }
  return List.unmodifiable(pages);
}

/// A circular track keeps each slide mounted once. Coordinates are measured in
/// logical slide order, independently of the renderer’s current rotation.
class _LoopTrack {
  _LoopTrack(this.pages, this.starts, this.length, this.maxScroll);
  final List<CarouselPage> pages;
  final List<double> starts;
  final double length, maxScroll;
  double position(int page, int first) {
    final delta = (starts[page] - starts[first]) % length;
    return delta + pages[page].position - starts[page];
  }

  final _first = <int, int>{};
  int firstFor(int page) => _first.putIfAbsent(page, () {
    var best = 0, room = -double.infinity;
    for (var first = 0; first < pages.length; first++) {
      final at = position(page, first);
      final space = math.min(at, maxScroll - at);
      if (space > room) {
        room = space;
        best = first;
      }
    }
    return best;
  });
}

/// Page numbers in a spring may extend past either end of a looping track.
class CarouselLoopMotion {
  CarouselLoopMotion(this._controller, int page)
    : _center = page,
      _target = page,
      _pageCount = _controller.pageCount,
      _track = _controller._loopTrack;
  final CarouselController _controller;
  final _LoopTrack? _track;
  final int _pageCount;
  bool get matchesLayout =>
      _pageCount == _controller.pageCount &&
      identical(_track, _controller._loopTrack);
  int _center, _target;
  int get originPage => _center % _controller.pageCount;

  void follow(int page) {
    final count = _controller.pageCount;
    final delta = (page - _target) % count;
    _target += delta * 2 > count ? delta - count : delta;
  }

  double _anchor(int turn, double extent) {
    final track = _controller._loopTrack;
    if (track == null) return turn * extent;
    final page = turn % _controller.pageCount;
    final laps = (turn - page) ~/ _controller.pageCount;
    return laps * track.length +
        track.pages[page].position -
        track.pages.first.position;
  }

  double targetOffset(double extent) => _anchor(_target, extent);

  double _centerOffset(double extent) {
    final track = _controller._loopTrack;
    return track == null
        ? extent
        : track.position(originPage, track.firstFor(originPage));
  }

  double fromViewport(double offset, double extent) =>
      _anchor(_center, extent) + offset - _centerOffset(extent);

  int _nearestTurn(double at, double extent) {
    final track = _controller._loopTrack;
    if (track == null) return (at / extent).round();
    final count = _controller.pageCount;
    var low = (at / track.length).floor() * count;
    var high = low + count;
    while (high - low > 1) {
      final mid = low + (high - low) ~/ 2;
      if (_anchor(mid, extent) > at) {
        high = mid;
      } else {
        low = mid;
      }
    }
    return at - _anchor(low, extent) <= _anchor(high, extent) - at ? low : high;
  }

  int catchAt(double offset, double extent) {
    _target = _nearestTurn(fromViewport(offset, extent), extent);
    return _target % _controller.pageCount;
  }

  /// Pick a rotation with room around the visible page and compensate its scroll offset.
  double toViewport(double at, double extent) {
    _center = _nearestTurn(at, extent);
    return _centerOffset(extent) + at - _anchor(_center, extent);
  }
}

class CarouselController with ControllerNotifications {
  CarouselController({
    required int slideCount,
    int? perPage = 1,
    bool variableSize = false,
    this.align = CarouselAlign.start,
    this.dragFree = false,
    this.skipSnaps = false,
    this.onPageChangeComplete,
    int initial = 0,
    bool playing = false,
    this.loop = false,
    this.vertical = false,
    this.drag = true,
    bool disabled = false,
    this.interval = const Duration(seconds: 5),
    this.controlled = false,
    this.controlledPlaying = false,
    this.onPageChange,
    this.onPlayingChange,
  }) : assert(slideCount >= 0),
       assert(perPage == null || perPage > 0),
       perPage = perPage ?? 1,
       autoGroup = perPage == null,
       variableSize = variableSize || perPage == null || dragFree,
       _disabled = disabled,
       _playing = playing,
       _count = slideCount {
    if (interval <= Duration.zero) {
      throw ArgumentError.value(interval, 'interval');
    }
    _page = initial.clamp(0, math.max(0, pageCount - 1));
    _remaining = interval;
  }
  final int perPage;
  final bool variableSize, autoGroup, dragFree, skipSnaps;
  final CarouselAlign align;
  final void Function(int page)? onPageChangeComplete;
  List<CarouselPage>? _layout;
  _LoopTrack? _loopTrack;
  List<CarouselPage>? get layout => _layout;
  void measure(
    List<CarouselSlideBox> slides, {
    required double viewport,
    required double maxScroll,
    List<CarouselScrollMargin>? margins,
  }) {
    if (disabled || slides.length != visibleSlideCount || viewport <= 0) return;
    var next = carouselPages(
      slides,
      viewport: viewport,
      maxScroll: maxScroll,
      margins: margins,
      perPage: autoGroup ? null : perPage,
      align: align,
    );
    final previousLoop = _loopTrack;
    _LoopTrack? track;
    if (loop && slides.length > 1) {
      final circular = carouselPages(
        slides,
        viewport: viewport,
        maxScroll: maxScroll,
        margins: margins,
        perPage: autoGroup ? null : perPage,
        align: align,
        clampToTrack: false,
      );
      final starts = [
        for (final page in circular) slides[page.slides.first].start,
      ];
      final gap = slides[1].start - slides[0].start - slides[0].size;
      final length =
          slides.last.start + slides.last.size - slides.first.start + gap;
      if (starts.length >= 3 && length > 0) {
        final maxStep = List.generate(
          starts.length,
          (i) => (starts[(i + 1) % starts.length] - starts[i]) % length,
        ).reduce(math.max);
        if (maxScroll >= 2 * maxStep - 1) {
          track = _LoopTrack(circular, starts, length, maxScroll);
          next = circular;
        }
      }
    }
    if (_visible != null) {
      next = List.unmodifiable(
        next.map(
          (p) => CarouselPage(
            List.unmodifiable(p.slides.map(slideAtVisibleIndex)),
            p.position,
          ),
        ),
      );
    }
    final old = _layout;
    if (old != null &&
        (track == null) == (previousLoop == null) &&
        (track == null ||
            previousLoop != null &&
                (track.length - previousLoop.length).abs() < .01 &&
                (track.maxScroll - previousLoop.maxScroll).abs() < .01 &&
                track.starts.length == previousLoop.starts.length &&
                track.starts.indexed.every(
                  (e) => (e.$2 - previousLoop.starts[e.$1]).abs() < .01,
                )) &&
        old.length == next.length &&
        next.indexed.every(
          (e) =>
              (e.$2.position - old[e.$1].position).abs() < 0.01 &&
              e.$2.slides.length == old[e.$1].slides.length &&
              e.$2.slides.indexed.every(
                (slide) => old[e.$1].slides[slide.$1] == slide.$2,
              ),
        )) {
      return;
    }
    _loopTrack = track;
    final previousSlide =
        _pendingSlide ??
        (old != null && page < old.length ? old[page].slides.first : null);
    _pendingSlide = null;
    _layout = next;
    final found = previousSlide == null
        ? -1
        : next.indexWhere((p) => p.slides.contains(previousSlide));
    _page = found >= 0 ? found : page.clamp(0, math.max(0, pageCount - 1));
    _restart();
    notifyListeners();
  }

  /// Keep the current fixed-size page between its previous and next pages.
  /// Both renderers retain the original slide instances while rotating the track.
  bool get rotatesTrack => loop && !variableSize && pageCount >= 3;
  int trackIndex(int logical, {int? origin}) =>
      rotatesTrack ? (logical - (origin ?? page) + 1) % pageCount : logical;
  int logicalIndex(int physical, {int? origin}) =>
      rotatesTrack ? (physical + (origin ?? page) - 1) % pageCount : physical;
  int _firstSlide(int? origin) {
    final track = _loopTrack;
    return track == null
        ? 0
        : track.pages[track.firstFor(origin ?? page)].slides.first;
  }

  int slideAtTrackIndex(int index, {int? origin}) => slideAtVisibleIndex(
    _loopTrack == null
        ? index
        : (index + _firstSlide(origin)) % visibleSlideCount,
  );
  int slideTrackIndex(int index, {int? origin}) {
    final visible = visibleIndexOf(index);
    return visible < 0 || _loopTrack == null
        ? visible
        : (visible - _firstSlide(origin)) % visibleSlideCount;
  }

  bool get rotatesMeasuredTrack => _loopTrack != null;

  /// Preserve the position within the target slide when free scrolling rotates the track.
  double offsetAfterRotation(int target, double offset) {
    final track = _loopTrack;
    if (track == null) return offset;
    final before = track.position(target, track.firstFor(page));
    final after = track.position(target, track.firstFor(target));
    return (after + offset - before).clamp(0.0, track.maxScroll);
  }

  /// Native scrolling and interrupted springs may rest several pages away.
  int pageAfterScroll(
    double offset,
    double extent, {
    bool interrupted = false,
    CarouselReason reason = CarouselReason.drag,
  }) {
    final allowSkip =
        skipSnaps || interrupted || reason == CarouselReason.scroll;
    if (_loopTrack case final track?) {
      final first = track.firstFor(page);
      var best = page;
      for (var i = 0; i < pageCount; i++) {
        if (!allowSkip &&
            i != (page + 1) % pageCount &&
            i != (page - 1) % pageCount) {
          continue;
        }
        if ((track.position(i, first) - offset).abs() <
            (track.position(best, first) - offset).abs()) {
          best = i;
        }
      }
      return best;
    }
    if (!rotatesTrack) {
      return nearestPage(offset, extent, interrupted: allowSkip);
    }
    final physical = extent > 0
        ? (offset / extent).round().clamp(0, pageCount - 1)
        : 1;
    return logicalIndex(allowSkip ? physical : physical.clamp(0, 2));
  }

  List<({int page, double at})> _visualSnaps(double extent, int? origin) {
    final count = pageCount;
    if (count == 0) return [];
    final track = _loopTrack;
    final first =
        track?.firstFor(origin ?? page) ?? logicalIndex(0, origin: origin);
    return List.generate(count, (i) {
      final logical = (first + i) % count;
      final at = track != null
          ? track.position(logical, first)
          : (_layout == null ? i * extent : _layout![logical].position);
      return (page: logical, at: at);
    });
  }

  /// Fraction along the track and each page's signed distance from the viewport.
  ({double value, List<double> pages}) progressAt(
    double offset,
    double extent,
    double maxScroll, {
    int? origin,
  }) {
    if (disabled || variableSize && _layout == null) {
      return (value: 0.0, pages: const <double>[]);
    }
    final snaps = _visualSnaps(extent, origin);
    if (extent <= 0 || snaps.isEmpty) {
      return (value: 0.0, pages: const <double>[]);
    }
    var value = maxScroll > 0 ? (offset / maxScroll).clamp(0.0, 1.0) : 0.0;
    final distances = List.filled(snaps.length, 0.0);
    for (var i = 0; i < snaps.length; i++) {
      final snap = snaps[i];
      final before = i == 0 ? null : snap.at - snaps[i - 1].at;
      final after = i + 1 == snaps.length ? null : snaps[i + 1].at - snap.at;
      final delta = snap.at - offset;
      final gap = (delta > 0 ? before ?? after : after ?? before) ?? extent;
      distances[snap.page] = (delta / (gap > 0 ? gap : extent)).clamp(
        -1.0,
        1.0,
      );
      if ((rotatesTrack || rotatesMeasuredTrack) &&
          (i == 0 || snap.at <= offset + .5)) {
        final fraction = after != null && after > 0
            ? (-delta / after).clamp(0.0, 1.0)
            : 0.0;
        value = ((snap.page + fraction) / snaps.length) % 1;
      }
    }
    return (value: value, pages: distances);
  }

  /// Resolve a pointer release against the snap offsets in their current visual order.
  int pageAfterPointerDrag(
    double offset,
    double extent,
    double velocity, {
    int? origin,
  }) {
    final snaps = _visualSnaps(extent, origin);
    if (snaps.isEmpty) return 0;
    final index = DrawerPhysics(
      skipSnapPoints: skipSnaps,
    ).target([for (final snap in snaps) snap.at], offset, velocity);
    return snaps[index].page;
  }

  double offsetFor(double extent) => _loopTrack != null
      ? _loopTrack!.position(page, _loopTrack!.firstFor(page))
      : _layout != null && page < _layout!.length
      ? _layout![page].position
      : extent * page;
  int nearestPage(double offset, double extent, {bool interrupted = false}) {
    final pages = _layout;
    var target = 0;
    if (pages == null) {
      target = extent > 0 ? (offset / extent).round() : 0;
    } else {
      for (var i = 1; i < pages.length; i++) {
        if ((pages[i].position - offset).abs() <
            (pages[target].position - offset).abs()) {
          target = i;
        }
      }
    }
    return skipSnaps || interrupted ? target : target.clamp(page - 1, page + 1);
  }

  final bool loop, vertical, drag, controlled, controlledPlaying;
  bool _disabled;
  bool get disabled => _disabled;

  /// Switch between static slides and an interactive carousel on the same controller.
  void setDisabled(bool value) {
    if (value == _disabled) return;
    _disabled = value;
    if (value) {
      if (_layout case final pages? when pages.isNotEmpty) {
        _pendingSlide = pages[page].slides.first;
      }
      _layout = null;
      _loopTrack = null;
      _pauses.removeAll({
        CarouselPause.touch,
        CarouselPause.drag,
        CarouselPause.hover,
      });
    }
    _restart();
    notifyListeners();
  }

  final Duration interval;
  final void Function(ValueChange<int, CarouselReason>)? onPageChange;
  final void Function(ValueChange<bool, CarouselReason>)? onPlayingChange;
  int _count;
  int get slideCount => _count;
  List<int>? _visible;
  Map<int, int>? _ordinals;
  int? _pendingSlide;
  int get visibleSlideCount => _visible?.length ?? slideCount;
  int slideAtVisibleIndex(int index) =>
      _visible == null ? index : _visible![index];
  int visibleIndexOf(int slide) => _ordinals == null
      ? (slide >= 0 && slide < slideCount ? slide : -1)
      : _ordinals![slide] ?? -1;

  Set<int> _omitted = {}, _withoutLayout = {};
  bool get hasExcludedSlides => _omitted.isNotEmpty;
  bool includesSlide(int slide) => !_omitted.contains(slide);

  /// Limits navigation to these source indexes. The original source indexes
  /// continue to identify each slide in a builder and in page membership.
  void setVisibleSlides(Iterable<int> indexes) {
    final shown = indexes.toSet();
    if (shown.any((i) => i < 0 || i >= slideCount)) {
      throw ArgumentError.value(shown, 'indexes');
    }
    final omitted = {
      for (var i = 0; i < slideCount; i++)
        if (!shown.contains(i)) i,
    };
    if (omitted.length == _omitted.length && _omitted.containsAll(omitted)) {
      return;
    }
    _omitted = omitted;
    _updateVisibility();
  }

  /// Renderer measurement for slides with no layout box in a visible track.
  void setSlidesWithoutLayout(Set<int> hidden) {
    if (hidden.length == _withoutLayout.length &&
        _withoutLayout.containsAll(hidden)) {
      return;
    }
    _withoutLayout = Set.of(hidden);
    _updateVisibility();
  }

  List<int> _visibleIndexes() => [
    for (var i = 0; i < slideCount; i++)
      if (includesSlide(i) && !_withoutLayout.contains(i)) i,
  ];

  void _updateVisibility() {
    final visible = _visibleIndexes();
    if (visible.length == visibleSlideCount &&
        visible.indexed.every((e) => e.$2 == slideAtVisibleIndex(e.$1))) {
      notifyListeners();
      return;
    }
    final anchor = pageCount > 0 ? slidesOnPage(page).first : null;
    _setVisible(visible);
    _layout = null;
    _loopTrack = null;
    final ordinal = anchor == null ? -1 : visibleIndexOf(anchor);
    _pendingSlide = variableSize && ordinal >= 0 ? anchor : null;
    _page = ordinal >= 0
        ? ordinal ~/ perPage
        : page.clamp(0, math.max(0, pageCount - 1));
    _restart();
    notifyListeners();
  }

  void _setVisible(List<int> visible) {
    _visible = visible.length == slideCount ? null : visible;
    _ordinals = _visible == null
        ? null
        : {for (final (i, slide) in visible.indexed) slide: i};
  }

  List<int> slidesOnPage(int index) => _layout != null
      ? _layout![index].slides
      : [
          for (
            var i = index * perPage;
            i < math.min(visibleSlideCount, (index + 1) * perPage);
            i++
          )
            slideAtVisibleIndex(i),
        ];

  int? pageOfSlide(int slide) {
    final ordinal = visibleIndexOf(slide);
    if (ordinal < 0) return null;
    final layout = _layout;
    if (layout == null) return ordinal ~/ perPage;
    final index = layout.indexWhere((page) => page.slides.contains(slide));
    return index < 0 ? null : index;
  }

  int? indicatorTarget(int index, String key, {bool rtl = false}) {
    if (pageCount == 0) return null;
    if (key == 'Home') return 0;
    if (key == 'End') return pageCount - 1;
    final delta = switch (key) {
      'ArrowUp' => -1,
      'ArrowDown' => 1,
      'ArrowLeft' => rtl ? 1 : -1,
      'ArrowRight' => rtl ? -1 : 1,
      _ => 0,
    };
    return delta == 0 ? null : (index + delta) % pageCount;
  }

  int get pageCount => _layout?.length ?? (visibleSlideCount / perPage).ceil();
  late int _page;
  int get page => _page;
  bool _playing;
  bool get playing => _playing;
  bool get paused => playing && _pauses.isNotEmpty;
  final _pauses = <CarouselPause>{};
  final _clock = Stopwatch();
  late Duration _remaining;
  Timer? _timer;
  bool _attached = false;
  bool get attached => _attached;
  final _subscribers = <void Function()>{};
  void Function(void Function())? _scheduleSubscribers;

  /// Listen across mounts. The returned function cancels this subscription.
  void Function() subscribe(void Function() listener) {
    void registered() => listener();
    _subscribers.add(registered);
    return () => _subscribers.remove(registered);
  }

  void _publish(void Function(void Function())? schedule) {
    if (_subscribers.isEmpty) return;
    final snapshot = _subscribers.toList();
    void deliver() {
      for (final listener in snapshot) {
        if (_subscribers.contains(listener)) listener();
      }
    }

    if (schedule == null) {
      deliver();
    } else {
      schedule(deliver);
    }
  }

  @override
  void notifyListeners() {
    super.notifyListeners();
    if (_attached) _publish(_scheduleSubscribers);
  }

  double Function()? _readProgress;
  double get progress => disabled ? 0 : _readProgress?.call() ?? 0;
  void attach({
    bool reducedMotion = false,
    double Function()? readProgress,
    void Function(void Function())? scheduleSubscribers,
  }) {
    if (_attached) return;
    _attached = true;
    _scheduleSubscribers = scheduleSubscribers;
    _readProgress = readProgress;
    if (reducedMotion && !controlledPlaying) _playing = false;
    _restart();
    _publish(scheduleSubscribers);
  }

  void detach() {
    final wasAttached = _attached;
    final schedule = _scheduleSubscribers;
    _scheduleSubscribers = null;
    _attached = false;
    _readProgress = null;
    _timer?.cancel();
    _clock.stop();
    _pauses.clear();
    if (wasAttached) _publish(schedule);
  }

  void setCount(int next) {
    if (next < 0) throw RangeError.value(next);
    if (next == _count) return;
    _layout = null;
    _loopTrack = null;
    _count = next;
    _pendingSlide = null;
    _omitted.removeWhere((i) => i >= next);
    _withoutLayout.removeWhere((i) => i >= next);
    if (_visible != null) _setVisible(_visibleIndexes());
    _page = _page.clamp(0, math.max(0, pageCount - 1));
    _restart();
    notifyListeners();
  }

  final _pageRequest = ChangeRequest();
  final _playingRequest = ChangeRequest();
  late final _latestPage = LatestValue<int>(() => _page);
  late final _latestPlaying = LatestValue<bool>(() => _playing);

  void syncPage(int next) {
    _pageRequest.sync(() {
      _latestPage.clear();
      if (next == page || next < 0 || next >= pageCount) return;
      _pendingSlide = null;
      _page = next;
      _restart();
      notifyListeners();
    });
  }

  void syncPlaying(bool next) {
    _playingRequest.sync(() {
      _latestPlaying.clear();
      if (playing == next) return;
      _playing = next;
      _restart();
      notifyListeners();
    });
  }

  bool setPlaying(bool next, {CarouselReason reason = CarouselReason.toggle}) {
    if (disabled || next == _latestPlaying.value) return false;
    final change = ValueChange(next, reason);
    return _playingRequest.run(
      () {
        onPlayingChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlledPlaying) {
          _latestPlaying.ask(next);
        } else {
          syncPlaying(next);
        }
      },
    );
  }

  /// Starts or stops the rotation.
  bool togglePlaying({CarouselReason reason = CarouselReason.toggle}) =>
      setPlaying(!_latestPlaying.value, reason: reason);

  bool go(int next, {CarouselReason reason = CarouselReason.imperative}) {
    if (disabled || pageCount == 0) return false;
    if (reason != CarouselReason.autoplay &&
        reason != CarouselReason.imperative) {
      setPlaying(false, reason: reason);
    }
    next = next.clamp(0, pageCount - 1);
    if (next == _latestPage.value) return false;
    final change = ValueChange(next, reason);
    return _pageRequest.run(
      () {
        onPageChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlled) {
          _latestPage.ask(next);
        } else {
          syncPage(next);
        }
      },
    );
  }

  Map<String, AgentMethod> observationActions() {
    bool playback(bool next) =>
        playing == next ||
        setPlaying(next, reason: CarouselReason.imperative) && playing == next;
    return {
      'next': agentCommand(
        () => page,
        () => step(1, reason: CarouselReason.imperative),
      ),
      'previous': agentCommand(
        () => page,
        () => step(-1, reason: CarouselReason.imperative),
      ),
      'setPlaying': (args) =>
          args.length == 1 &&
          args.single is bool &&
          playback(args.single as bool),
      'play': (args) => args.isEmpty && playback(true),
      'pause': (args) => args.isEmpty && playback(false),
    };
  }

  bool step(int delta, {CarouselReason? reason}) {
    final target = _latestPage.value + delta;
    return go(
      loop && pageCount > 0 ? target % pageCount : target,
      reason:
          reason ?? (delta < 0 ? CarouselReason.previous : CarouselReason.next),
    );
  }

  /// Whether navigation can move one page backward or forward.
  bool get canPrevious => canStep(-1);
  bool get canNext => canStep(1);

  /// Whether the pages wait for [measure]: sized slides group into pages only
  /// once they're measured.
  bool get measuring =>
      variableSize && _layout == null && visibleSlideCount > 0;

  // Before measuring, as upstream's, there's always a next page and no
  // previous one on the first, even when it loops.
  bool canStep(int delta) =>
      !disabled &&
      (measuring
          ? delta > 0 || page + delta >= 0
          : pageCount > 1 &&
                (loop || page + delta >= 0 && page + delta < pageCount));
  void pause(CarouselPause cause, bool value) {
    if (value == _pauses.contains(cause)) return;
    if (value) {
      if (_pauses.isEmpty && _clock.isRunning) {
        _remaining -= _clock.elapsed;
        if (_remaining.isNegative) _remaining = Duration.zero;
        _clock.stop();
      }
      _pauses.add(cause);
      _timer?.cancel();
    } else {
      _pauses.remove(cause);
      if (_pauses.isEmpty) _arm();
    }
    notifyListeners();
  }

  void _restart() {
    _remaining = interval;
    _arm();
  }

  void _arm() {
    _timer?.cancel();
    _clock.stop();
    if (!_attached || !playing || disabled || paused || pageCount < 2) return;
    _clock
      ..reset()
      ..start();
    _timer = Timer(_remaining, () {
      go((_latestPage.value + 1) % pageCount, reason: CarouselReason.autoplay);
      _restart();
    });
  }

  int? viewportKeyTarget(String key, {bool rtl = false}) {
    if (disabled || pageCount == 0) return null;
    if (key == 'Home') return 0;
    if (key == 'End') return pageCount - 1;
    final next = vertical
        ? 'ArrowDown'
        : rtl
        ? 'ArrowLeft'
        : 'ArrowRight';
    final previous = vertical
        ? 'ArrowUp'
        : rtl
        ? 'ArrowRight'
        : 'ArrowLeft';
    if (key != next && key != previous) return null;
    final target = _latestPage.value + (key == next ? 1 : -1);
    return loop ? target % pageCount : target.clamp(0, pageCount - 1);
  }

  bool key(String key, {bool rtl = false}) {
    final target = viewportKeyTarget(key, rtl: rtl);
    return target != null && go(target, reason: CarouselReason.keyboard);
  }
}
