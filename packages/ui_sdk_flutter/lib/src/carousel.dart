import 'primitive.dart';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';

class SdkCarousel extends StatefulWidget {
  const SdkCarousel({
    super.key,
    required this.label,
    required this.controller,
    required this.slideBuilder,
    this.height = 200,
    this.slideExtent,
    this.showPlay = true,
    this.previousLabel = 'Previous',
    this.nextLabel = 'Next',
    this.playLabel = 'Play',
    this.stopLabel = 'Stop',
  });
  final String label, previousLabel, nextLabel, playLabel, stopLabel;
  final CarouselController controller;
  final Widget Function(int index) slideBuilder;
  final double height;
  final double Function(int index)? slideExtent;
  final bool showPlay;
  @override
  State<SdkCarousel> createState() => _Carousel();
}

class _Carousel extends State<SdkCarousel> with WidgetsBindingObserver {
  final observation = ValueObservationBinding<int>();

  CarouselController get c => widget.controller;
  late final pages = PageController(initialPage: c.trackIndex(c.page));
  final scroll = ScrollController();
  final slideKeys = <int, GlobalKey>{};
  final indicators = <int, FocusNode>{};
  int pageRevision = 0;
  final spring = CarouselPageSpring();
  bool freeScroll = false;
  bool attached = false;
  final touches = <int>{};
  void endTouch(PointerEvent event) {
    if (touches.remove(event.pointer) && touches.isEmpty)
      c.pause(CarouselPause.touch, false);
  }

  void measure() {
    if (!mounted ||
        !c.variableSize ||
        !scroll.hasClients ||
        !scroll.position.hasContentDimensions)
      return;
    final geometry = <CarouselSlideBox>[];
    double start = 0;
    for (var ordinal = 0; ordinal < c.visibleSlideCount; ordinal++) {
      final i = c.slideAtVisibleIndex(ordinal);
      final size = slideKeys[i]?.currentContext?.size;
      if (size == null) return;
      final extent = c.vertical ? size.height : size.width;
      geometry.add((start: start, size: extent));
      start += extent;
    }
    final old = c.layout;
    c.measure(
      geometry,
      viewport: scroll.position.viewportDimension,
      maxScroll: scroll.position.maxScrollExtent,
    );
    if (!identical(old, c.layout)) position();
  }

  Widget measuredViewport() {
    WidgetsBinding.instance.addPostFrameCallback((_) => measure());
    slideKeys.removeWhere((key, _) => key >= c.slideCount);
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback((_) => measure());
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n is ScrollStartNotification && n.dragDetails != null) {
            spring.stop();
            c.pause(CarouselPause.drag, true);
          }
          if (n is ScrollEndNotification && !spring.moving) {
            final owner = c, revision = pageRevision;
            final offset = n.metrics.pixels,
                extent = n.metrics.viewportDimension;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || c != owner || !c.variableSize) return;
              c.pause(CarouselPause.drag, false);
              if (revision != pageRevision) return;
              final target = c.pageAfterScroll(offset, extent);
              final before = c.page;
              final rotated = c.offsetAfterRotation(target, offset);
              freeScroll = c.dragFree;
              try {
                if (target != before) c.go(target, reason: CarouselReason.drag);
              } finally {
                freeScroll = false;
              }
              if (!c.dragFree || c.page != target) {
                position();
              } else if (c.page != before) {
                if (c.rotatesMeasuredTrack) {
                  final rotation = pageRevision;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted ||
                        pageRevision != rotation ||
                        c.page != target)
                      return;
                    position(rotated);
                    c.onPageChangeComplete?.call(target);
                  });
                } else {
                  c.onPageChangeComplete?.call(target);
                }
              }
            });
          }
          return false;
        },
        child: SingleChildScrollView(
          controller: scroll,
          scrollDirection: c.vertical ? Axis.vertical : Axis.horizontal,
          physics: c.drag ? null : const NeverScrollableScrollPhysics(),
          child: Flex(
            direction: c.vertical ? Axis.vertical : Axis.horizontal,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final i in List.generate(
                c.visibleSlideCount,
                c.slideAtTrackIndex,
              ))
                SizeChangedLayoutNotifier(
                  key: ValueKey(i),
                  child: SizedBox(
                    key: slideKeys.putIfAbsent(i, GlobalKey.new),
                    width: c.vertical ? null : widget.slideExtent?.call(i),
                    height: c.vertical ? widget.slideExtent?.call(i) : null,
                    child: Semantics(
                      container: true,
                      label:
                          '${c.visibleIndexOf(i) + 1} of ${c.visibleSlideCount}',
                      child: widget.slideBuilder(i),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  late int lastPage;
  late int visibleCount;
  void attach() {
    c.attach(
      reducedMotion: MediaQuery.maybeOf(context)?.disableAnimations ?? false,
    );
    attached = true;
  }

  @override
  void initState() {
    super.initState();
    lastPage = c.page;
    visibleCount = c.visibleSlideCount;
    WidgetsBinding.instance.addObserver(this);
    c.addListener(update);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!attached) attach();
    c.pause(CarouselPause.offscreen, !TickerMode.valuesOf(context).enabled);
  }

  @override
  void didUpdateWidget(SdkCarousel old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      old.controller.detach();
      touches.clear();
      spring.stop();
      final revision = ++pageRevision;
      lastPage = c.page;
      visibleCount = c.visibleSlideCount;
      c.addListener(update);
      attach();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && revision == pageRevision) position();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      c.pause(CarouselPause.hidden, state != AppLifecycleState.resumed);
  ScrollController get track => c.variableSize ? scroll : pages;

  double targetOffset(ScrollPosition position) {
    final extent = position.viewportDimension;
    return (c.rotatesTrack
            ? extent * c.trackIndex(c.page)
            : c.offsetFor(extent))
        .clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  void position([double? restored]) {
    if (!mounted || !track.hasClients || !track.position.hasContentDimensions)
      return;
    final offset = restored ?? targetOffset(track.position);
    if ((offset - track.offset).abs() > .01) track.jumpTo(offset);
  }

  Future<void> movePage(int revision) async {
    if (!track.hasClients || !track.position.hasContentDimensions) return;
    final from = track.offset, to = targetOffset(track.position);
    if (c.rotatesTrack ||
        c.rotatesMeasuredTrack ||
        (from - to).abs() <= .5 ||
        (MediaQuery.maybeOf(context)?.disableAnimations ?? false)) {
      spring.stop();
      position();
    } else {
      final time =
          WidgetsBinding.instance.currentFrameTimeStamp.inMicroseconds / 1000;
      final motion = spring.move(from, to, time);
      await track.animateTo(
        to,
        duration: motion.duration,
        curve: _PageSpringCurve(motion),
      );
      if (!mounted || revision != pageRevision || !spring.moving) return;
      spring.stop();
      if (!track.hasClients ||
          (track.offset - targetOffset(track.position)).abs() >= 1)
        return;
    }
    c.onPageChangeComplete?.call(c.page);
  }

  void update() {
    if (!mounted) return;
    setState(() {});
    final changedPage = lastPage != c.page;
    if (changedPage) pageRevision++;
    final revision = pageRevision;
    if (changedPage || visibleCount != c.visibleSlideCount) {
      visibleCount = c.visibleSlideCount;
      lastPage = c.page;
      if (!freeScroll)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && revision == pageRevision) {
            if (changedPage) {
              movePage(revision);
            } else {
              position();
            }
          }
        });
    }
  }

  @override
  void dispose() {
    observation.dispose();
    WidgetsBinding.instance.removeObserver(this);
    c.removeListener(update);
    c.detach();
    for (final node in indicators.values) node.dispose();
    pages.dispose();
    scroll.dispose();
    super.dispose();
  }

  Widget button(String label, VoidCallback? action, {bool? selected}) =>
      SdkActionControl(
        button: true,
        activate: action,
        selected: selected,
        child: Text(label),
      );
  Widget indicator(int index) {
    final node = indicators.putIfAbsent(index, FocusNode.new)
      ..skipTraversal = index != c.page;
    return Focus(
      canRequestFocus: false,
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        final target = c.indicatorTarget(
          index,
          event.logicalKey.keyLabel.replaceAll(' ', ''),
          rtl: Directionality.of(context) == TextDirection.rtl,
        );
        if (target == null) return KeyEventResult.ignored;
        c.go(target, reason: CarouselReason.keyboard);
        indicators[c.page]?.requestFocus();
        return KeyEventResult.handled;
      },
      child: SdkActionControl(
        focusNode: node,
        button: true,
        selected: index == c.page,
        activate: () => c.go(index, reason: CarouselReason.indicator),
        child: Text('Page ${index + 1}'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.controller;
    observation.bind(
      SdkObservationScope.of(context, placement: observation),
      m,
      component: 'carousel',
      extraActions: m.observationActions,
      key: 'page',
      action: 'setPage',
      read: () => m.page,
      write: m.go,
      locked: () => m.disabled,
      label: widget.label,
    );

    if (c.disabled)
      return Column(
        children: [
          for (var i = 0; i < c.visibleSlideCount; i++)
            widget.slideBuilder(c.slideAtVisibleIndex(i)),
        ],
      );
    return Semantics(
      container: true,
      label: widget.label,
      child: MouseRegion(
        onEnter: (event) {
          if (event.kind == PointerDeviceKind.mouse)
            c.pause(CarouselPause.hover, true);
        },
        onExit: (event) {
          if (event.kind == PointerDeviceKind.mouse)
            c.pause(CarouselPause.hover, false);
        },
        child: Focus(
          onFocusChange: (focus) {
            if (focus &&
                FocusManager.instance.highlightMode ==
                    FocusHighlightMode.traditional)
              c.setPlaying(false, reason: CarouselReason.focus);
          },
          onKeyEvent: (_, e) {
            if (e is KeyUpEvent) return KeyEventResult.ignored;
            final key = {
              LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
              LogicalKeyboardKey.arrowRight: 'ArrowRight',
              LogicalKeyboardKey.arrowDown: 'ArrowDown',
              LogicalKeyboardKey.arrowUp: 'ArrowUp',
              LogicalKeyboardKey.home: 'Home',
              LogicalKeyboardKey.end: 'End',
            }[e.logicalKey];
            return key != null &&
                    c.key(
                      key,
                      rtl: Directionality.of(context) == TextDirection.rtl,
                    )
                ? KeyEventResult.handled
                : KeyEventResult.ignored;
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.showPlay)
                button(
                  c.playing ? widget.stopLabel : widget.playLabel,
                  () => c.setPlaying(!c.playing),
                ),
              Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (event) {
                  if (event.kind == PointerDeviceKind.touch &&
                      touches.add(event.pointer))
                    c.pause(CarouselPause.touch, true);
                },
                onPointerUp: endTouch,
                onPointerCancel: endTouch,
                child: SizedBox(
                  height: widget.height,
                  child: c.variableSize
                      ? measuredViewport()
                      : NotificationListener<ScrollNotification>(
                          onNotification: (n) {
                            if (n is ScrollStartNotification &&
                                n.dragDetails != null) {
                              spring.stop();
                              c.pause(CarouselPause.drag, true);
                            }
                            if (n is ScrollEndNotification && !spring.moving) {
                              final owner = c, revision = pageRevision;
                              final next = pages.hasClients
                                  ? c.pageAfterScroll(
                                      pages.offset,
                                      pages.position.viewportDimension,
                                    )
                                  : null;
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!mounted || c != owner) return;
                                c.pause(CarouselPause.drag, false);
                                if (revision != pageRevision) return;
                                if (next != null && next != c.page) {
                                  c.go(next, reason: CarouselReason.drag);
                                  position();
                                }
                              });
                            }
                            return false;
                          },
                          child: PageView.builder(
                            controller: pages,
                            scrollDirection: c.vertical
                                ? Axis.vertical
                                : Axis.horizontal,
                            physics: c.drag
                                ? null
                                : const NeverScrollableScrollPhysics(),
                            itemCount: c.pageCount,
                            findChildIndexCallback: (key) =>
                                key is ValueKey<int> && key.value < c.pageCount
                                ? c.trackIndex(key.value)
                                : null,
                            itemBuilder: (_, physical) {
                              final p = c.logicalIndex(physical);
                              return Flex(
                                key: ValueKey(p),
                                direction: c.vertical
                                    ? Axis.vertical
                                    : Axis.horizontal,
                                children: [
                                  for (final i in c.slidesOnPage(p))
                                    Expanded(
                                      child: Semantics(
                                        container: true,
                                        label:
                                            '${c.visibleIndexOf(i) + 1} of ${c.visibleSlideCount}',
                                        child: widget.slideBuilder(i),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  button(
                    widget.previousLabel,
                    c.canStep(-1) ? () => c.step(-1) : null,
                  ),
                  button(
                    widget.nextLabel,
                    c.canStep(1) ? () => c.step(1) : null,
                  ),
                  for (var i = 0; i < c.pageCount; i++) indicator(i),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageSpringCurve extends Curve {
  const _PageSpringCurve(this.motion);
  final SpringMotion motion;
  @override
  double transformInternal(double t) => motion.progress(t);
}
