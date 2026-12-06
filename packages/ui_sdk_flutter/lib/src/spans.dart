import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'auto_scroll.dart';
import 'direct_drag.dart';
import 'sortable_item.dart' show sortableBounds;

/// Marks a span's start or end resize handle. Its child supplies the hit area.
class SdkSpanHandle extends StatelessWidget {
  const SdkSpanHandle({super.key, required this.edge, required this.child});
  final SpanEdge edge;
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      MetaData(metaData: edge, behavior: HitTestBehavior.opaque, child: child);
}

/// A group of parallel tracks with draggable intervals. The span builder can
/// include editable fields and [SdkSpanHandle]s. Track sizes use logical pixels.
class SdkSpanBoard<T> extends StatefulWidget {
  const SdkSpanBoard({
    super.key,
    required this.label,
    required this.controller,
    required this.tracks,
    required this.spanBuilder,
    this.spanLabel,
    this.trackLabel,
    this.trackSize,
    this.boardBuilder,
    this.message,
    this.autoScroll = true,
    this.scrollInset,
  });
  final String label;
  final SpansController<T> controller;
  final List<String> tracks;
  final Widget Function(TrackSpan<T>) spanBuilder;
  final String Function(TrackSpan<T>)? spanLabel;
  final String Function(String)? trackLabel;
  final Size Function(String)? trackSize;
  final Widget Function(List<Widget> tracks)? boardBuilder;
  final String Function(SpanMessage<T>)? message;
  final bool autoScroll;
  final ViewportPadding? Function(ScrollPosition scroller)? scrollInset;
  @override
  State<SdkSpanBoard<T>> createState() => _Board<T>();
}

class _TrackHit {
  const _TrackHit(this.owner, this.track);
  final Object owner;
  final String track;
}

class _SpanHit {
  const _SpanHit(this.id);
  final String id;
}

class _Board<T> extends State<SdkSpanBoard<T>> {
  SpansController<T> get c => widget.controller;
  final tracks = <String, GlobalKey>{}, items = <String, GlobalKey>{};
  SpanDrag<T>? active;
  SdkDragAutoScroller? scroll;
  PointerMoveEvent? lastMove;
  SpanMessage<T>? heard;
  String announcement = '';
  @override
  void initState() {
    super.initState();
    heard = c.message;
    c.addListener(changed);
  }

  void changed() {
    if (active?.active == false) clear();
    final m = c.message;
    if (m != null && heard != m) {
      heard = m;
      announcement =
          widget.message?.call(m) ?? m.describe(widget.spanLabel?.call(m.span));
    }
    setState(() {});
  }

  void clear() {
    final previous = active;
    active = null;
    lastMove = null;
    scroll?.stop();
    scroll = null;
    previous?.detach();
  }

  @override
  void didUpdateWidget(SdkSpanBoard<T> old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(changed);
      clear();
      heard = c.message;
      announcement = '';
      c.addListener(changed);
    }
  }

  @override
  void deactivate() {
    c.removeListener(changed);
    clear();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    c.addListener(changed);
  }

  bool rtl(String track) =>
      Directionality.of(tracks[track]!.currentContext!) == TextDirection.rtl;
  CanvasRect? box(String track) {
    final r = sortableBounds(tracks[track]);
    return r == null
        ? null
        : (left: r.left, top: r.top, right: r.right, bottom: r.bottom);
  }

  bool press(PointerDownEvent event) {
    final hit = HitTestResult();
    GestureBinding.instance.hitTestInView(hit, event.position, event.viewId);
    String? id;
    SpanEdge? edge;
    for (final entry in hit.path) {
      final target = entry.target;
      if (target is! RenderMetaData) continue;
      final data = target.metaData;
      if (data is SpanEdge) edge ??= data;
      if (data is _SpanHit) id ??= data.id;
      if (data is _TrackHit) {
        if (data.owner != this) return false;
        final bounds = box(data.track);
        if (bounds == null) return false;
        active = c.press(
          data.track,
          bounds,
          dragPoint(event),
          id: id,
          edge: edge,
          rtl: rtl(data.track),
          event: event,
        );
        return active != null;
      }
    }
    return false;
  }

  bool place(PointerMoveEvent e) =>
      active?.move(
        dragPoint(e),
        {
          for (final track in widget.tracks)
            if (box(track) case final rect?) track: rect,
        },
        trackRtl: rtl,
        event: e,
      ) ??
      false;
  bool move(PointerMoveEvent e) {
    lastMove = e;
    if (!place(e)) return false;
    if (widget.autoScroll) {
      scroll ??= SdkDragAutoScroller(
        context: context,
        inset: widget.scrollInset,
        onScroll: (_) {
          if (lastMove case final move?) place(move);
        },
      );
      scroll!.update(e.position.dx, e.position.dy);
    }
    return true;
  }

  void end(bool cancelled, Object? event) {
    final pending = active;
    active = null;
    clear();
    pending?.end(cancelled: cancelled, event: event);
  }

  KeyEventResult key(TrackSpan<T> span, FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final target = FocusManager.instance.primaryFocus?.context;
    if (target?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return KeyEventResult.ignored;
    }
    final name =
        dragArrow(e.logicalKey) ??
        switch (e.logicalKey) {
          LogicalKeyboardKey.delete => 'Delete',
          LogicalKeyboardKey.backspace => 'Backspace',
          _ => null,
        };
    final mods = dragModifiers;
    if (name != null &&
        c.handleKey(
          span.id,
          name,
          tracks: widget.tracks,
          rtl: rtl(span.track),
          shift: mods.shift,
          modified: mods.alt || mods.meta || mods.control,
          event: e,
        )) {
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget item(TrackSpan<T> s, Size size, SpanLane lane) {
    final range = c.range.max - c.range.min, v = c.vertical;
    final start = (s.start - c.range.min) / range,
        length = (s.end - s.start) / range;
    final across = lane.lane / lane.lanes,
        breadth = 1 / lane.lanes,
        enabled = c.disabled?.call(s) != true;
    return PositionedDirectional(
      start: size.width * (v ? across : start),
      top: size.height * (v ? start : across),
      width: size.width * (v ? breadth : length),
      height: size.height * (v ? length : breadth),
      child: Focus(
        key: items.putIfAbsent(s.id, GlobalKey.new),
        canRequestFocus: enabled,
        onKeyEvent: (node, e) => key(s, node, e),
        child: Semantics(
          container: true,
          label: widget.spanLabel?.call(s) ?? s.id,
          enabled: enabled,
          child: MetaData(
            metaData: _SpanHit(s.id),
            behavior: HitTestBehavior.opaque,
            child: widget.spanBuilder(s),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spans = c.spans,
        lanes = stackSpans(spans),
        ids = spans.map((s) => s.id).toSet();
    items.removeWhere((k, _) => !ids.contains(k));
    tracks.removeWhere((k, _) => !widget.tracks.contains(k));
    Widget track(String name) {
      final size =
          widget.trackSize?.call(name) ??
          (c.vertical ? const Size(120, 240) : const Size(240, 120));
      return MetaData(
        key: tracks.putIfAbsent(name, GlobalKey.new),
        metaData: _TrackHit(this, name),
        behavior: HitTestBehavior.opaque,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          label: widget.trackLabel?.call(name) ?? name,
          child: SizedBox.fromSize(
            size: size,
            child: LayoutBuilder(
              builder: (_, constraints) => Stack(
                children: [
                  for (final s in spans)
                    if (s.track == name)
                      item(s, constraints.biggest, lanes[s.id]!),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final children = widget.tracks.map(track).toList();
    final layout =
        widget.boardBuilder?.call(children) ??
        Flex(
          direction: c.vertical ? Axis.horizontal : Axis.vertical,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.label,
      child: Stack(
        children: [
          DirectDragSurface(
            start: press,
            move: move,
            endWithEvent: end,
            escapeAfterThreshold: true,
            child: layout,
          ),
          Positioned(
            left: 0,
            top: 0,
            child: Semantics(
              container: true,
              liveRegion: true,
              label: announcement,
              child: const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}
