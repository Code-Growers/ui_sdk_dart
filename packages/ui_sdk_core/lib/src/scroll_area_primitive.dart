import 'primitive.dart';
import 'primitive_schema.dart';
import 'scroll_area.dart';

class SdkScrollAreaOptions {
  const SdkScrollAreaOptions({
    this.controller,
    this.type = ScrollAreaType.hover,
    this.scrollHideDelay = const Duration(milliseconds: 600),
    this.stickToEnd = false,
  });

  /// A supplied controller keeps its own configuration.
  final ScrollAreaController? controller;
  final ScrollAreaType type;
  final Duration scrollHideDelay;

  /// Follows new content at the end until the user scrolls away.
  final bool stickToEnd;
}

/// The renderer reports the viewport's scroll metrics with [measure] and
/// moves it through the scroll function it gives [attach].
typedef ScrollAreaViewportState = ({
  bool overflowX,
  bool overflowY,
  bool atStart,
  bool atEnd,
  void Function(ScrollAreaMetrics x, ScrollAreaMetrics y, {bool scrolled})
  measure,
});
typedef ScrollAreaRootState = ({
  ScrollAreaType type,
  bool hovering,
  bool atStart,
  bool atEnd,
  void Function(bool hovering) hover,
});

/// A scrollbar for one axis. [track] converts a press at a point along the
/// track, of the given length, into a page step toward it.
typedef ScrollAreaScrollbarState = ({
  ScrollAreaAxis axis,
  String orientation,
  bool visible,
  bool scrolling,
  bool dragging,
  bool hovering,
  void Function(double point, double length) track,
});

/// The thumb's [geometry] for a track length. Drags report their start and
/// the pointer's travel along the track.
typedef ScrollAreaThumbState = ({
  ScrollAreaAxis axis,
  bool dragging,
  ({double size, double offset}) Function(double track) geometry,
  void Function() start,
  void Function(double startOffset, double delta, double track) move,
  void Function() end,
});
typedef ScrollToEndState = ({bool visible, void Function() press});
typedef ScrollAreaParts = ({
  PrimitiveSlot<void, ScrollAreaRootState> root,
  PrimitiveSlot<void, ScrollAreaViewportState> viewport,
  PrimitiveSlot<void, ({bool overflowX, bool overflowY})> content,
  PrimitiveSlot<String, ScrollAreaScrollbarState> scrollbar,
  PrimitiveSlot<String, ScrollAreaThumbState> thumb,
  PrimitiveSlot<void, ({bool visible})> corner,
  PrimitiveSlot<void, ScrollToEndState> scrollToEnd,
});

ScrollAreaAxis _axis(String orientation) =>
    orientation == 'horizontal' ? ScrollAreaAxis.x : ScrollAreaAxis.y;

class ScrollAreaApi {
  ScrollAreaApi._(this._context) {
    ScrollAreaController? supplied;
    void Function()? detach;
    void bind(SdkScrollAreaOptions options) {
      if (detach == null || !identical(options.controller, supplied)) {
        detach?.call();
        supplied = options.controller;
        _controller = supplied ?? _owned;
        detach = _context.listenTo(_controller, _context.notifyListeners);
      }
      if (supplied == null) {
        _owned.configure(
          type: options.type,
          hideDelay: options.scrollHideDelay,
          stickToEnd: options.stickToEnd,
        );
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      detach?.call();
      if (_move case final move?) _controller.detach(move);
    });
  }

  final PrimitiveContext<SdkScrollAreaOptions, void> _context;
  late final _owned = ScrollAreaController(
    type: _context.options.type,
    hideDelay: _context.options.scrollHideDelay,
    stickToEnd: _context.options.stickToEnd,
  );
  late ScrollAreaController _controller;
  ScrollAreaController get controller => _controller;
  void Function(ScrollAreaAxis, double)? _move;

  /// Connects the rendered viewport, which [move] scrolls instantly and
  /// [animate] smoothly.
  void attach(
    void Function(ScrollAreaAxis axis, double offset) move, {
    void Function(ScrollAreaAxis axis, double offset)? animate,
  }) {
    if (!_context.mounted) return;
    if (_move case final old?) _controller.detach(old);
    _move = move;
    _controller.attach(move, animate: animate);
  }

  void scrollToEnd({bool smooth = false}) =>
      _controller.scrollToEnd(smooth: smooth);

  ScrollAreaScrollbarState _scrollbar(String? orientation) {
    final o = orientation ?? 'vertical', axis = _axis(o), c = _controller;
    return (
      axis: axis,
      orientation: o,
      visible: c.visible(axis),
      scrolling: c.scrolling(axis),
      dragging: c.dragging == axis,
      hovering: c.hovering,
      track: (point, length) {
        final m = c.metrics(axis);
        if (axis == c.mainAxis && m.pageDirection(point, length) < 0) {
          c.releaseEnd();
        }
        c.scrollTo(axis, m.pageAt(point, length));
      },
    );
  }

  ScrollAreaThumbState _thumb(String? orientation) {
    final axis = _axis(orientation ?? 'vertical'), c = _controller;
    return (
      axis: axis,
      dragging: c.dragging == axis,
      geometry: (track) => c.metrics(axis).thumb(track),
      start: () {
        if (axis == c.mainAxis) c.releaseEnd();
        c.drag(axis);
      },
      move: (startOffset, delta, track) =>
          c.scrollTo(axis, c.metrics(axis).dragged(startOffset, delta, track)),
      end: () {
        if (c.dragging == axis) c.drag(null);
      },
    );
  }
}

final scrollAreaPrimitive =
    PrimitiveDefinition<
      SdkScrollAreaOptions,
      void,
      ScrollAreaApi,
      ScrollAreaParts
    >(
      name: 'scroll-area',
      schema: primitiveSchemas['scrollArea']!,
      initial: (_) {},
      api: ScrollAreaApi._,
      parts: (_, api) => (
        root: PrimitiveSlot<void, ScrollAreaRootState>((_) {
          final c = api.controller;
          return (
            type: c.type,
            hovering: c.hovering,
            atStart: c.atStart,
            atEnd: c.atEnd,
            hover: c.hover,
          );
        }),
        viewport: PrimitiveSlot<void, ScrollAreaViewportState>((_) {
          final c = api.controller;
          return (
            overflowX: c.metrics(ScrollAreaAxis.x).overflows,
            overflowY: c.metrics(ScrollAreaAxis.y).overflows,
            atStart: c.atStart,
            atEnd: c.atEnd,
            measure: (x, y, {scrolled = false}) =>
                c.measure(x, y, scrolled: scrolled),
          );
        }),
        content: PrimitiveSlot<void, ({bool overflowX, bool overflowY})>(
          (_) => (
            overflowX: api.controller.metrics(ScrollAreaAxis.x).overflows,
            overflowY: api.controller.metrics(ScrollAreaAxis.y).overflows,
          ),
        ),
        scrollbar: PrimitiveSlot<String, ScrollAreaScrollbarState>(
          api._scrollbar,
        ),
        thumb: PrimitiveSlot<String, ScrollAreaThumbState>(api._thumb),
        corner: PrimitiveSlot<void, ({bool visible})>(
          (_) => (
            visible:
                api.controller.visible(ScrollAreaAxis.x) &&
                api.controller.visible(ScrollAreaAxis.y),
          ),
        ),
        scrollToEnd: PrimitiveSlot<void, ScrollToEndState>(
          (_) => (
            visible: !api.controller.atEnd,
            press: () => api.scrollToEnd(smooth: true),
          ),
        ),
      ),
    );
