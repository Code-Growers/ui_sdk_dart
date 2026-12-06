import 'dart:async';

import 'carousel.dart';
import 'controller.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

class SdkCarouselOptions {
  /// Renders [controller]'s pages; its slide count follows the item parts.
  const SdkCarouselOptions({
    required this.id,
    required CarouselController this.controller,
    this.label = 'Carousel',
  }) : page = null,
       defaultPage = 0,
       onPageChange = null,
       playing = null,
       defaultPlaying = false,
       onPlayingChange = null,
       interval = const Duration(seconds: 5),
       slidesPerPage = 1,
       vertical = false,
       loop = false,
       drag = true,
       disabled = false;

  /// Non-null [page] or [playing] give ownership of that state to the caller.
  const SdkCarouselOptions.declarative({
    required this.id,
    this.label = 'Carousel',
    this.page,
    this.defaultPage = 0,
    this.onPageChange,
    this.playing,
    this.defaultPlaying = false,
    this.onPlayingChange,
    this.interval = const Duration(seconds: 5),
    this.slidesPerPage = 1,
    this.vertical = false,
    this.loop = false,
    this.drag = true,
    this.disabled = false,
  }) : controller = null;

  /// Prefixes the content, slide and indicator ids.
  final String id;
  final CarouselController? controller;
  final String label;
  final int? page;
  final int defaultPage;
  final void Function(ValueChange<int, CarouselReason> change)? onPageChange;
  final bool? playing;
  final bool defaultPlaying;
  final void Function(ValueChange<bool, CarouselReason> change)?
  onPlayingChange;
  final Duration interval;
  final int slidesPerPage;
  final bool vertical, loop, drag, disabled;
}

typedef CarouselRootState = ({
  String label,
  bool vertical,
  bool playing,
  bool paused,
  bool disabled,
  Duration interval,

  /// Whether there's a previous page, always with `loop`.
  bool canPrevious,

  /// Whether there's a next page, always with `loop`.
  bool canNext,
  void Function(CarouselPause cause, bool value) pause,
});

/// The scroll container. Report keys with [key] and settled scroll offsets
/// with [settle]; read the page offset with [offset].
typedef CarouselViewportState = ({
  bool vertical,
  bool drag,
  int page,
  bool Function(String key, {bool rtl}) key,
  double Function(double extent) offset,
  void Function(double offset, double extent) settle,
});
typedef CarouselItemState = ({
  int index,
  int count,
  bool active,
  String label,
  bool vertical,
});
typedef CarouselStepState = ({
  bool disabled,
  String controls,
  void Function() press,
});
typedef CarouselIndicatorState = ({
  int page,
  bool selected,
  String id,
  String controls,
  void Function() press,
  bool Function(String key, {bool rtl}) key,
});
typedef CarouselParts = ({
  PrimitiveSlot<void, CarouselRootState> root,
  PrimitiveSlot<void, CarouselViewportState> viewport,
  PrimitiveSlot<void, ({String id, bool playing, bool vertical})> content,
  PrimitiveSlot<int, CarouselItemState> item,
  PrimitiveSlot<void, CarouselStepState> previous,
  PrimitiveSlot<void, CarouselStepState> next,
  PrimitiveSlot<void, ({int count, String label})> indicatorGroup,
  PrimitiveSlot<int, CarouselIndicatorState> indicator,
  PrimitiveSlot<void, ({bool playing, bool paused, void Function() press})>
  playToggle,
});

class CarouselApi {
  CarouselApi._(this._context) {
    SdkCarouselOptions? previous;
    void bind(SdkCarouselOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          (old.page == null) != (options.page == null) ||
          (old.playing == null) != (options.playing == null) ||
          old.interval != options.interval ||
          old.slidesPerPage != options.slidesPerPage ||
          old.vertical != options.vertical ||
          old.loop != options.loop ||
          old.drag != options.drag) {
        _create(keep: old != null);
      } else {
        if (options.page case final page?) _controller.syncPage(page);
        if (options.playing case final playing?) {
          _controller.syncPlaying(playing);
        }
        _controller.setDisabled(options.disabled);
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      _controller.detach();
      _detach?.call();
    });
  }

  final PrimitiveContext<SdkCarouselOptions, int> _context;
  late CarouselController _controller;
  void Function()? _detach;
  final _items = <Object>[];
  bool _syncing = false;

  CarouselController get controller => _controller;
  SdkCarouselOptions get options => _context.options;
  String get id => options.id;
  String get contentId => '$id-content';
  String itemId(int index) => '$id-slide-$index';
  String indicatorId(int page) => '$id-indicator-$page';

  /// Starts autoplay once the renderer has mounted.
  void attach({bool reducedMotion = false}) {
    if (_context.mounted && !_controller.attached) {
      _controller.attach(reducedMotion: reducedMotion);
    }
  }

  bool go(int page) => _context.mounted && _controller.go(page);

  void _use(CarouselController next) {
    if (_detach != null && identical(next, _controller)) return;
    final wasAttached = _detach != null && _controller.attached;
    if (_detach != null) _controller.detach();
    _detach?.call();
    _controller = next;
    if (options.controller == null) next.setCount(_count());
    _detach = _context.listenTo(next, () {
      if (!_context.setState(next.page)) _context.notifyListeners();
    });
    _context.setState(next.page);
    if (wasAttached) next.attach();
  }

  int _count() => _items.length;

  void _create({required bool keep}) {
    final o = options;
    final before = keep ? _controller : null;
    _use(
      CarouselController(
        slideCount: _count(),
        perPage: o.slidesPerPage,
        initial: o.page ?? before?.page ?? o.defaultPage,
        playing: o.playing ?? before?.playing ?? o.defaultPlaying,
        loop: o.loop,
        vertical: o.vertical,
        drag: o.drag,
        disabled: o.disabled,
        interval: o.interval,
        controlled: o.page != null,
        controlledPlaying: o.playing != null,
        onPageChange: (change) => _context.options.onPageChange?.call(change),
        onPlayingChange: (change) =>
            _context.options.onPlayingChange?.call(change),
      ),
    );
  }

  /// Follows the mounted item parts' count.
  void syncItems() {
    if (!_context.mounted || options.controller != null) return;
    final count = _count();
    if (count == _controller.slideCount) return;
    final wanted = options.page ?? options.defaultPage;
    final first = _controller.slideCount == 0;
    _controller.setCount(count);
    // A default page waiting for its slides opens once they arrive.
    if (first && wanted > 0) _controller.syncPage(wanted);
  }

  PrimitivePartBinding _bindItem(Map<String, Object?> _) {
    final token = Object();
    _items.add(token);
    _schedule();
    return (
      update: (_) {},
      dispose: () {
        if (_items.remove(token)) _schedule();
      },
    );
  }

  void _schedule() {
    if (_syncing) return;
    _syncing = true;
    scheduleMicrotask(() {
      _syncing = false;
      syncItems();
    });
  }

  bool get _off => !_context.mounted || _controller.disabled;

  String _controls(int page) => _controller.pageCount == 0
      ? ''
      : _controller.slidesOnPage(page).map(itemId).join(' ');

  CarouselStepState _step(int delta) => (
    disabled: !_controller.canStep(delta),
    controls: contentId,
    press: () {
      if (!_off && _controller.canStep(delta)) _controller.step(delta);
    },
  );

  CarouselItemState _item(int index) {
    final c = _controller;
    final active =
        c.pageCount > 0 &&
        !c.disabled &&
        c.slidesOnPage(c.page).contains(index);
    return (
      index: index,
      count: c.slideCount,
      active: active,
      label: '${index + 1} of ${c.slideCount}',
      vertical: c.vertical,
    );
  }

  CarouselIndicatorState _indicator(int page) => (
    page: page,
    selected: page == _controller.page,
    id: indicatorId(page),
    controls: _controls(page),
    press: () {
      if (!_off) _controller.go(page, reason: CarouselReason.indicator);
    },
    key: (key, {rtl = false}) {
      if (_off) return false;
      final to = _controller.indicatorTarget(page, key, rtl: rtl);
      if (to == null) return false;
      _controller.go(to, reason: CarouselReason.keyboard);
      return true;
    },
  );
}

final carouselPrimitive =
    PrimitiveDefinition<SdkCarouselOptions, int, CarouselApi, CarouselParts>(
      name: 'carousel',
      schema: primitiveSchemas['carousel']!,
      initial: (options) =>
          options.controller?.page ?? options.page ?? options.defaultPage,
      api: CarouselApi._,
      observedKey: 'page',
      restore: (api, page) => api.go(page),
      agentActions: (_, api) => api.controller.disabled
          ? const {}
          : {
              ...api.controller.observationActions(),
              'setPage': (args) =>
                  args.length == 1 &&
                  args.single is int &&
                  (api.controller.page == args.single ||
                      api.go(args.single as int) &&
                          api.controller.page == args.single),
            },
      bindings: (api) => {'item': api._bindItem},
      parts: (_, api) => (
        root: PrimitiveSlot<void, CarouselRootState>(
          (_) => (
            label: api.options.label,
            vertical: api.controller.vertical,
            playing: api.controller.playing,
            paused: api.controller.paused,
            disabled: api.controller.disabled,
            interval: api.controller.interval,
            canPrevious: api.controller.canPrevious,
            canNext: api.controller.canNext,
            pause: (cause, value) {
              if (!api._off) api.controller.pause(cause, value);
            },
          ),
        ),
        viewport: PrimitiveSlot<void, CarouselViewportState>(
          (_) => (
            vertical: api.controller.vertical,
            drag: api.controller.drag,
            page: api.controller.page,
            key: (key, {rtl = false}) =>
                !api._off && api.controller.key(key, rtl: rtl),
            offset: (extent) => api.controller.page * extent,
            settle: (offset, extent) {
              if (api._off || extent <= 0) return;
              api.controller.go(
                api.controller.nearestPage(offset, extent, interrupted: true),
                reason: CarouselReason.scroll,
              );
            },
          ),
        ),
        content:
            PrimitiveSlot<void, ({String id, bool playing, bool vertical})>(
              (_) => (
                id: api.contentId,
                playing: api.controller.playing,
                vertical: api.controller.vertical,
              ),
            ),
        item: PrimitiveSlot<int, CarouselItemState>(api._item),
        previous: PrimitiveSlot<void, CarouselStepState>((_) => api._step(-1)),
        next: PrimitiveSlot<void, CarouselStepState>((_) => api._step(1)),
        indicatorGroup: PrimitiveSlot<void, ({int count, String label})>(
          (_) => (count: api.controller.pageCount, label: api.options.label),
        ),
        indicator: PrimitiveSlot<int, CarouselIndicatorState>(api._indicator),
        playToggle:
            PrimitiveSlot<
              void,
              ({bool playing, bool paused, void Function() press})
            >(
              (_) => (
                playing: api.controller.playing,
                paused: api.controller.paused,
                press: () {
                  if (!api._off) {
                    api.controller.setPlaying(!api.controller.playing);
                  }
                },
              ),
            ),
      ),
    );
