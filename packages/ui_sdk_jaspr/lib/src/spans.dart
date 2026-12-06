// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'input_event.dart' show isKeyEvent;

import 'client_render.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'announce.dart';
import 'auto_scroll.dart';
import 'drag_focus.dart';
import 'drag_session.dart';
import 'pointer_position.dart';

/// Marks the part of a span that resizes its start or end.
class SdkSpanHandle extends StatelessComponent {
  const SdkSpanHandle({super.key, required this.edge, required this.child});
  final SpanEdge edge;
  final Component child;
  @override
  Component build(BuildContext context) =>
      span(attributes: {'data-span-edge': edge.name}, [child]);
}

/// Positions intervals on parallel tracks, including fractional widths for
/// overlapping spans. Place [SdkSpanHandle]s in the span builder for resizing.
class SdkSpanBoard<T> extends StatefulComponent {
  const SdkSpanBoard({
    super.key,
    this.id,
    required this.label,
    required this.controller,
    required this.tracks,
    required this.spanBuilder,
    this.spanLabel,
    this.trackLabel,
    this.trackStyle,
    this.boardBuilder,
    this.message,
    this.autoScroll = true,
    this.scrollInset,
  });
  final String? id;
  final String label;
  final SpansController<T> controller;
  final List<String> tracks;
  final Component Function(TrackSpan<T>) spanBuilder;
  final String Function(TrackSpan<T>)? spanLabel;
  final String Function(String)? trackLabel, trackStyle;
  final Component Function(List<Component> tracks)? boardBuilder;
  final String Function(SpanMessage<T>)? message;
  final bool autoScroll;
  final ViewportPadding? Function(web.Element scroller)? scrollInset;
  @override
  State<SdkSpanBoard<T>> createState() => _Board<T>();
}

class _Board<T> extends State<SdkSpanBoard<T>> {
  SpansController<T> get c => component.controller;
  final tracks = <String, GlobalNodeKey<web.HTMLElement>>{},
      items = <String, GlobalNodeKey<web.HTMLElement>>{};
  late final DomDragSession drag = DomDragSession(
    move: move,
    end: end,
    thresholded: true,
  );
  SpanDrag<T>? active;
  SdkDragAutoScroller? scroll;
  web.PointerEvent? lastMove;
  SpanMessage<T>? heard;
  @override
  void initState() {
    super.initState();
    heard = c.message;
    if (rendersOnClient(context)) c.addListener(changed);
  }

  void changed() {
    if (kIsWeb) {
      if (active?.active == false) drag.cancel();
      final message = c.message,
          id = c.draftId ?? active?.base.id ?? message?.span.id;
      if (id != null) {
        final restore = keepDragFocus(
          items[id]?.currentNode,
          () => items[id]?.currentNode,
        );
        if (restore != null) {
          context.binding.addPostFrameCallback(() {
            if (mounted) restore();
          });
        }
      }
      if (message != null && message != heard) {
        heard = message;
        announce(
          component.message?.call(message) ??
              message.describe(component.spanLabel?.call(message.span)),
        );
      }
    }
    setState(() {});
  }

  void detach() {
    active?.detach();
    active = null;
    if (kIsWeb) drag.dispose();
    scroll?.stop();
    scroll = null;
    lastMove = null;
  }

  @override
  void didUpdateComponent(SdkSpanBoard<T> old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(changed);
      detach();
      heard = c.message;
      if (rendersOnClient(context)) c.addListener(changed);
    }
  }

  @override
  void dispose() {
    c.removeListener(changed);
    detach();
    super.dispose();
  }

  CanvasRect bounds(web.Element el) {
    final r = el.getBoundingClientRect();
    return (left: r.left, top: r.top, right: r.right, bottom: r.bottom);
  }

  bool rtl(String track) =>
      web.window.getComputedStyle(tracks[track]!.currentNode!).direction ==
      'rtl';
  void press(String track, web.PointerEvent e) {
    final el = tracks[track]?.currentNode, target = e.target as web.Element?;
    if (el == null ||
        target == null ||
        target.closest('[data-span-track]') != el) {
      return;
    }
    final id = target.closest('[data-span-id]')?.getAttribute('data-span-id');
    final edge = target
        .closest('[data-span-edge]')
        ?.getAttribute('data-span-edge');
    if (drag.start(e, () {
          active = c.press(
            track,
            bounds(el),
            (x: e.viewportX, y: e.viewportY),
            id: id,
            edge: edge == 'start'
                ? SpanEdge.start
                : edge == 'end'
                ? SpanEdge.end
                : null,
            rtl: rtl(track),
            event: e,
          );
          return active != null;
        }) &&
        id == null) {
      e.preventDefault();
    }
  }

  bool place(web.PointerEvent e) =>
      active?.move(
        (x: e.viewportX, y: e.viewportY),
        {
          for (final name in component.tracks)
            if (tracks[name]?.currentNode case final el? when el.isConnected)
              name: bounds(el),
        },
        trackRtl: rtl,
        event: e,
      ) ??
      false;
  bool move(web.PointerEvent e) {
    lastMove = e;
    if (!place(e)) return false;
    e.preventDefault();
    if (component.autoScroll) {
      scroll ??= SdkDragAutoScroller(
        ignore: () => items[active?.base.id]?.currentNode,
        inset: component.scrollInset,
        onScroll: (_) {
          if (lastMove case final move?) place(move);
        },
      );
      scroll!.update(e.viewportX, e.viewportY);
    }
    return true;
  }

  void end(bool cancelled) {
    final current = active;
    active = null;
    lastMove = null;
    scroll?.stop();
    scroll = null;
    current?.end(cancelled: cancelled, event: drag.endEvent);
  }

  void key(TrackSpan<T> span, web.KeyboardEvent e) {
    final target = e.target as web.HTMLElement?;
    if (e.defaultPrevented ||
        target == null ||
        target.isContentEditable ||
        target.matches('input,textarea,select') ||
        target.closest('[data-span-id]') != items[span.id]?.currentNode) {
      return;
    }
    if (c.handleKey(
      span.id,
      e.key,
      tracks: component.tracks,
      rtl: rtl(span.track),
      shift: e.shiftKey,
      modified: e.altKey || e.ctrlKey || e.metaKey,
      event: e,
    )) {
      e.preventDefault();
      e.stopPropagation();
    }
  }

  Component item(TrackSpan<T> span, SpanLane lane) {
    final v = c.vertical, range = c.range.max - c.range.min;
    final start = (span.start - c.range.min) / range,
        size = (span.end - span.start) / range;
    String pct(double n) => '${(n * 10000).round() / 100}%';
    final action = c.action(span.id);
    return div(
      key: items.putIfAbsent(span.id, GlobalNodeKey.new),
      attributes: {
        'data-span-id': span.id,
        'tabindex': c.disabled?.call(span) == true ? '-1' : '0',
        'role': 'group',
        'aria-label': component.spanLabel?.call(span) ?? span.id,
        if (c.disabled?.call(span) == true) 'aria-disabled': 'true',
        if (action == SpanAction.draw) 'data-drawing': '',
        if (action == SpanAction.move) 'data-dragging': '',
        if (action == SpanAction.resize) 'data-resizing': '',
        'style':
            'position:absolute;${v ? "top" : "inset-inline-start"}:${pct(start)};'
            '${v ? "height" : "width"}:${pct(size)};${v ? "inset-inline-start" : "top"}:${pct(lane.lane / lane.lanes)};'
            '${v ? "width" : "height"}:${pct(1 / lane.lanes)};--span-start:$start;--span-size:$size',
      },
      events: {
        'keydown': (e) {
          if (isKeyEvent(e)) key(span, e as web.KeyboardEvent);
        },
      },
      [component.spanBuilder(span)],
    );
  }

  @override
  Component build(BuildContext context) {
    final w = component, spans = c.spans, lanes = stackSpans(spans);
    final ids = spans.map((s) => s.id).toSet();
    items.removeWhere((k, _) => !ids.contains(k));
    tracks.removeWhere((k, _) => !w.tracks.contains(k));
    final children = [
      for (final track in w.tracks)
        div(
          key: tracks.putIfAbsent(track, GlobalNodeKey.new),
          attributes: {
            'data-span-track': track,
            'role': 'group',
            'aria-label': w.trackLabel?.call(track) ?? track,
            'style':
                'position:relative;touch-action:none;${w.trackStyle?.call(track) ?? (c.vertical ? "width:120px;height:240px" : "width:240px;height:120px")}',
          },
          events: {'pointerdown': (e) => press(track, e as web.PointerEvent)},
          [
            for (final span in spans)
              if (span.track == track) item(span, lanes[span.id]!),
          ],
        ),
    ];
    return div(
      id: w.id,
      attributes: {
        'role': 'group',
        'aria-label': w.label,
        if (w.boardBuilder == null)
          'style':
              'display:flex;flex-direction:${c.vertical ? "row" : "column"}',
      },
      w.boardBuilder == null ? children : [w.boardBuilder!(children)],
    );
  }
}
