import 'primitive.dart';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/gestures.dart' show GestureBinding, PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';

/// A row of slides that scrolls one page at a time, with previous and next
/// controls.
class SdkCarousel extends StatefulWidget {
  const SdkCarousel({
    super.key,
    required this.label,
    required this.controller,
    required this.slideBuilder,
    this.height = 200,
    this.slideExtent,
    this.disabled,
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

  /// When supplied, updates the controller as the parent changes layout.
  final bool? disabled;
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
  late final viewportFocus = _ViewportFocusNode(slideFocus);
  final slideFocus = <int, FocusNode>{};
  Set<int>? inView;
  int? focusedSlide;
  bool visibilityQueued = false;
  void queueVisibility() {
    if (visibilityQueued || !mounted) return;
    visibilityQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      visibilityQueued = false;
      if (!mounted) return;
      final viewportContext = viewportFocus.context;
      if (viewportContext == null || !viewportContext.mounted) return;
      final viewportBox = viewportContext.findRenderObject();
      if (viewportBox is! RenderBox ||
          !viewportBox.hasSize ||
          !viewportBox.attached) {
        return;
      }
      final extent = c.vertical
          ? viewportBox.size.height
          : viewportBox.size.width;
      slideFocus.removeWhere((_, node) {
        if (node.context?.mounted != false || node.parent != null) return false;
        node.dispose();
        return true;
      });
      final visible = <int>{};
      int? focused;
      for (final entry in slideFocus.entries) {
        final node = entry.value;
        final context = node.context;
        if (context == null || !context.mounted || node.parent == null) {
          continue;
        }
        final box = context.findRenderObject();
        if (box is! RenderBox || !box.attached || !box.hasSize) continue;
        final start = box.localToGlobal(Offset.zero, ancestor: viewportBox);
        if (carouselSlideInView(
          c.vertical ? start.dy : start.dx,
          c.vertical ? box.size.height : box.size.width,
          extent,
        )) {
          visible.add(entry.key);
        }
        if (node.hasFocus) focused = entry.key;
      }
      if (!setEquals(visible, inView) || focused != focusedSlide) {
        setState(() {
          inView = visible;
          focusedSlide = focused;
        });
      }
    });
  }

  int? pendingFocus;
  int pageRevision = 0;
  final spring = CarouselPageSpring();
  CarouselLoopMotion? loopMotion;
  int? loopFrame;
  bool writingLoop = false, nativeSettlement = false;
  void cancelLoopFrame() {
    if (loopFrame case final id?) {
      WidgetsBinding.instance.cancelFrameCallbackWithId(id);
    }
    loopFrame = null;
  }

  bool freeScroll = false;
  bool attached = false;
  final touches = <int>{};
  bool caughtSpring = false, draggedSpring = false, userDragged = false;

  void startTouch(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.touch || !touches.add(event.pointer)) {
      return;
    }
    if (spring.moving) {
      caughtSpring = true;
      cancelLoopFrame();
      spring.stop();
      if (!c.drag && track.position is ScrollPositionWithSingleContext) {
        (track.position as ScrollPositionWithSingleContext).goIdle();
      }
    }
    c.pause(CarouselPause.touch, true);
  }

  void endTouch(PointerEvent event) {
    if (!touches.remove(event.pointer) || touches.isNotEmpty) return;
    c.pause(CarouselPause.touch, false);
    if (!caughtSpring || !track.hasClients) return;
    if (track.position case final ScrollPositionWithSingleContext position) {
      position.goIdle();
    }
    caughtSpring = false;
    c.pause(CarouselPause.drag, false);
    final target =
        loopMotion?.catchAt(track.offset, track.position.viewportDimension) ??
        c.pageAfterScroll(
          track.offset,
          track.position.viewportDimension,
          interrupted: true,
        );
    freeScroll = true;
    try {
      if (target != c.page) c.go(target, reason: CarouselReason.drag);
    } finally {
      freeScroll = false;
    }
    loopMotion?.follow(c.page);
    if (!c.dragFree || c.page != target) {
      final revision = pageRevision;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && revision == pageRevision) movePage(revision);
      });
    } else {
      if (loopMotion case final loop?) {
        final size = track.position.viewportDimension;
        positionLoop(loop, loop.fromViewport(track.offset, size), size);
        loopMotion = null;
      }
      c.onPageChangeComplete?.call(c.page);
    }
  }

  void measure() {
    if (!mounted ||
        !c.variableSize ||
        !scroll.hasClients ||
        !scroll.position.hasContentDimensions) {
      return;
    }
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

  bool onScroll(ScrollNotification n) {
    if (c.disabled || n.depth != 0) return false;
    queueVisibility();
    if (writingLoop) return false;
    if (caughtSpring &&
        n is ScrollUpdateNotification &&
        n.dragDetails != null &&
        n.scrollDelta != 0) {
      caughtSpring = false;
      draggedSpring = true;
    }
    if (n is ScrollStartNotification) {
      userDragged = n.dragDetails != null;
      if (userDragged) {
        spring.stop();
        c.pause(CarouselPause.drag, true);
      }
    }
    if (n is ScrollUpdateNotification && n.dragDetails != null) {
      userDragged = true;
    }
    if (n is ScrollEndNotification && !spring.moving && !caughtSpring) {
      final owner = c, revision = pageRevision;
      final interrupted = draggedSpring;
      final reason = userDragged ? CarouselReason.swipe : CarouselReason.scroll;
      userDragged = draggedSpring = false;
      final offset = n.metrics.pixels, extent = n.metrics.viewportDimension;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || c != owner) return;
        c.pause(CarouselPause.drag, false);
        if (revision != pageRevision) return;
        final loop = loopMotion;
        final target =
            loop?.catchAt(offset, extent) ??
            c.pageAfterScroll(
              offset,
              extent,
              interrupted: interrupted,
              reason: reason,
            );
        final before = c.page;
        final rotated = c.offsetAfterRotation(target, offset);
        nativeSettlement = true;
        freeScroll = c.dragFree || loop != null;
        try {
          if (target != before) c.go(target, reason: reason);
        } finally {
          nativeSettlement = freeScroll = false;
        }
        if (loop != null) {
          loop.follow(c.page);
          if (!c.dragFree || c.page != target) {
            movePage(pageRevision);
          } else {
            positionLoop(loop, loop.fromViewport(offset, extent), extent);
            loopMotion = null;
            c.onPageChangeComplete?.call(c.page);
          }
          return;
        }
        if (!c.dragFree || c.page != target) {
          if (c.variableSize || before != target) position();
        } else if (c.page != before) {
          if (c.rotatesMeasuredTrack) {
            final rotation = pageRevision;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || pageRevision != rotation || c.page != target) {
                return;
              }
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
  }

  KeyEventResult viewportKey(FocusNode _, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final primary = FocusManager.instance.primaryFocus;
    if (primary?.context?.findAncestorWidgetOfExactType<EditableText>() !=
        null) {
      return KeyEventResult.ignored;
    }
    final next = c.viewportKeyTarget(
      event.logicalKey.keyLabel.replaceAll(' ', ''),
      rtl: Directionality.of(context) == TextDirection.rtl,
    );
    if (next == null) return KeyEventResult.ignored;
    final before = c.page;
    final inSlide = slideFocus.values.any((node) => node.hasFocus);
    if (c.go(next, reason: CarouselReason.keyboard) &&
        c.page != before &&
        inSlide) {
      final first = c.slidesOnPage(c.page).first;
      final node = slideFocus[first];
      if (node?.context?.mounted == true && node!.parent != null) {
        node.requestFocus();
      } else {
        // A lazy PageView builds the destination as it scrolls into view.
        pendingFocus = first;
        viewportFocus.requestFocus();
      }
    }
    return KeyEventResult.handled;
  }

  Widget content(int i) => KeyedSubtree(
    key: slideKeys.putIfAbsent(i, GlobalKey.new),
    child: widget.slideBuilder(i),
  );

  Widget slide(int i) {
    final node = slideFocus.putIfAbsent(i, FocusNode.new);
    if (pendingFocus == i) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || pendingFocus != i) return;
        pendingFocus = null;
        if (viewportFocus.hasPrimaryFocus && node.context != null) {
          node.requestFocus();
        }
      });
    }
    final inactive = inView != null && !inView!.contains(i) && !node.hasFocus;
    return ExcludeSemantics(
      excluding: inactive,
      child: Focus(
        focusNode: node,
        skipTraversal: true,
        onFocusChange: (_) => queueVisibility(),
        descendantsAreFocusable: !inactive,
        child: GestureDetector(
          excludeFromSemantics: true,
          behavior: inactive
              ? HitTestBehavior.opaque
              : HitTestBehavior.deferToChild,
          onTap: inactive
              ? () {
                  final page = c.pageOfSlide(i);
                  if (page != null) {
                    c.go(page, reason: CarouselReason.itemPress);
                  }
                }
              : null,
          child: IgnorePointer(
            ignoring: inactive,
            child: Semantics(
              container: true,
              label: '${c.visibleIndexOf(i) + 1} of ${c.visibleSlideCount}',
              child: content(i),
            ),
          ),
        ),
      ),
    );
  }

  ScrollBehavior get viewportBehavior {
    final inherited = ScrollConfiguration.of(context);
    return inherited.copyWith(
      dragDevices: {
        ...inherited.dragDevices,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      },
    );
  }

  Widget measuredViewport() {
    WidgetsBinding.instance.addPostFrameCallback((_) => measure());
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback((_) => measure());
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: onScroll,
        child: ScrollConfiguration(
          behavior: viewportBehavior,
          child: SingleChildScrollView(
            controller: scroll,
            scrollDirection: c.vertical ? Axis.vertical : Axis.horizontal,
            physics: c.drag ? null : const NeverScrollableScrollPhysics(),
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context),
              child: Flex(
                direction: c.vertical ? Axis.vertical : Axis.horizontal,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final i in List.generate(
                    c.visibleSlideCount,
                    (index) => c.slideAtTrackIndex(
                      index,
                      origin: loopMotion?.originPage,
                    ),
                  ))
                    SizeChangedLayoutNotifier(
                      key: ValueKey(i),
                      child: SizedBox(
                        width: c.vertical ? null : widget.slideExtent?.call(i),
                        height: c.vertical ? widget.slideExtent?.call(i) : null,
                        child: slide(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  late bool wasDisabled;
  late int lastPage;
  late int visibleCount;
  void attach() {
    c.attach(
      scheduleSubscribers: (notify) {
        if (SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks) {
          WidgetsBinding.instance.addPostFrameCallback((_) => notify());
        } else {
          notify();
        }
      },
      readProgress: () {
        if (!track.hasClients || !track.position.hasContentDimensions) return 0;
        final position = track.position;
        return c
            .progressAt(
              position.pixels,
              position.viewportDimension,
              position.maxScrollExtent,
              origin: loopMotion?.originPage,
            )
            .value;
      },
      reducedMotion: MediaQuery.maybeOf(context)?.disableAnimations ?? false,
    );
    attached = true;
  }

  bool keyboardFocus = false;

  KeyEventResult recordKey(KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.tab ||
        (!keyboard.isControlPressed &&
            !keyboard.isMetaPressed &&
            !keyboard.isAltPressed &&
            key != LogicalKeyboardKey.shiftLeft &&
            key != LogicalKeyboardKey.shiftRight)) {
      keyboardFocus = true;
    }
    return KeyEventResult.ignored;
  }

  void recordPointer(PointerEvent event) {
    if (event is PointerDownEvent) keyboardFocus = false;
  }

  @override
  void initState() {
    super.initState();
    if (widget.disabled case final value?) c.setDisabled(value);
    wasDisabled = c.disabled;
    lastPage = c.page;
    visibleCount = c.visibleSlideCount;
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addEarlyKeyEventHandler(recordKey);
    GestureBinding.instance.pointerRouter.addGlobalRoute(recordPointer);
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
      resetMotion();
      if (widget.disabled case final value?) c.setDisabled(value);
      wasDisabled = c.disabled;
      final revision = pageRevision;
      lastPage = c.page;
      visibleCount = c.visibleSlideCount;
      c.addListener(update);
      attach();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && revision == pageRevision) position();
      });
    } else if (widget.disabled != old.disabled && widget.disabled != null) {
      c.setDisabled(widget.disabled!);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) keyboardFocus = false;
    c.pause(CarouselPause.hidden, state != AppLifecycleState.resumed);
  }

  ScrollController get track => c.variableSize ? scroll : pages;

  double targetOffset(ScrollPosition position) {
    final extent = position.viewportDimension;
    return (c.rotatesTrack
            ? extent * c.trackIndex(c.page)
            : c.offsetFor(extent))
        .clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  void position([double? restored]) {
    if (!mounted || !track.hasClients || !track.position.hasContentDimensions) {
      return;
    }
    final offset = restored ?? targetOffset(track.position);
    if ((offset - track.offset).abs() > .01) track.jumpTo(offset);
  }

  void positionLoop(CarouselLoopMotion loop, double at, double extent) {
    final before = loop.originPage;
    final physical = loop.toViewport(at, extent);
    if (before != loop.originPage) setState(() {});
    writingLoop = true;
    try {
      position(physical);
      if (track.position case final ScrollPositionWithSingleContext position) {
        position.goIdle();
      }
    } finally {
      writingLoop = false;
    }
  }

  Future<void> movePage(int revision) async {
    if (c.disabled ||
        !track.hasClients ||
        !track.position.hasContentDimensions) {
      return;
    }
    final extent = track.position.viewportDimension;
    final loop = loopMotion;
    final from = loop?.fromViewport(track.offset, extent) ?? track.offset;
    final to = loop?.targetOffset(extent) ?? targetOffset(track.position);
    cancelLoopFrame();
    if ((loop == null && (c.rotatesTrack || c.rotatesMeasuredTrack)) ||
        (from - to).abs() <= .5 ||
        (MediaQuery.maybeOf(context)?.disableAnimations ?? false)) {
      spring.stop();
      if (loop != null) {
        positionLoop(loop, to, extent);
        loopMotion = null;
      } else {
        position();
      }
    } else {
      final time =
          WidgetsBinding.instance.currentFrameTimeStamp.inMicroseconds / 1000;
      final motion = spring.move(from, to, time);
      if (loop != null) {
        void tick(Duration stamp) {
          loopFrame = null;
          if (!mounted ||
              revision != pageRevision ||
              !spring.moving ||
              !track.hasClients) {
            return;
          }
          final size = track.position.viewportDimension;
          if (size != extent) {
            movePage(revision);
            return;
          }
          final elapsed = stamp.inMicroseconds / 1000 - time;
          if (elapsed < motion.duration.inMilliseconds) {
            positionLoop(loop, motion.position(elapsed), size);
            loopFrame = WidgetsBinding.instance.scheduleFrameCallback(tick);
          } else {
            positionLoop(loop, to, size);
            loopMotion = null;
            spring.stop();
            c.onPageChangeComplete?.call(c.page);
          }
        }

        loopFrame = WidgetsBinding.instance.scheduleFrameCallback(tick);
        return;
      }
      await track.animateTo(
        to,
        duration: motion.duration,
        curve: _PageSpringCurve(motion),
      );
      if (!mounted || revision != pageRevision || !spring.moving) return;
      spring.stop();
      if (!track.hasClients ||
          (track.offset - targetOffset(track.position)).abs() >= 1) {
        return;
      }
    }
    c.onPageChangeComplete?.call(c.page);
  }

  void resetMotion() {
    touches.clear();
    inView = null;
    focusedSlide = null;
    pendingFocus = null;
    caughtSpring = draggedSpring = userDragged = false;
    cancelLoopFrame();
    loopMotion = null;
    spring.stop();
    pageRevision++;
  }

  void update() {
    if (!mounted) return;
    setState(() {});
    if (wasDisabled != c.disabled) {
      wasDisabled = c.disabled;
      resetMotion();
      lastPage = c.page;
      visibleCount = c.visibleSlideCount;
      final revision = pageRevision;
      if (!c.disabled) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && revision == pageRevision) position();
        });
      }
      return;
    }
    if (c.disabled) return;
    final changedPage = lastPage != c.page;
    final layoutChanged =
        visibleCount != c.visibleSlideCount ||
        loopMotion?.matchesLayout == false;
    final interrupted = layoutChanged && loopMotion != null;
    if (changedPage || layoutChanged) {
      pendingFocus = null;
      pageRevision++;
    }
    final revision = pageRevision;
    if (changedPage || layoutChanged) {
      if (layoutChanged) {
        cancelLoopFrame();
        loopMotion = null;
        spring.stop();
      } else if ((c.rotatesTrack || c.rotatesMeasuredTrack) &&
          !nativeSettlement) {
        (loopMotion ??= CarouselLoopMotion(c, lastPage)).follow(c.page);
      }
      visibleCount = c.visibleSlideCount;
      lastPage = c.page;
      if (!freeScroll) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && revision == pageRevision) {
            if (changedPage) {
              movePage(revision);
            } else {
              position();
              if (interrupted && c.pageCount > 0) {
                c.onPageChangeComplete?.call(c.page);
              }
            }
          }
        });
      }
    }
  }

  @override
  void dispose() {
    cancelLoopFrame();
    observation.dispose();
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance.removeEarlyKeyEventHandler(recordKey);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(recordPointer);
    c.removeListener(update);
    c.detach();
    viewportFocus.dispose();
    for (final node in slideFocus.values) {
      node.dispose();
    }
    for (final node in indicators.values) {
      node.dispose();
    }
    pages.dispose();
    scroll.dispose();
    super.dispose();
  }

  Widget button(String label, VoidCallback? action, {bool? selected}) =>
      SdkActionControl(
        button: true,
        activate: action,
        focusableWhenDisabled: true,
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

    slideKeys.removeWhere((key, _) => key >= c.slideCount);
    if (c.disabled) {
      return Column(
        children: [
          for (var i = 0; i < c.visibleSlideCount; i++)
            content(c.slideAtVisibleIndex(i)),
        ],
      );
    }
    queueVisibility();
    return Semantics(
      container: true,
      label: widget.label,
      child: MouseRegion(
        onEnter: (event) {
          if (event.kind == PointerDeviceKind.mouse) {
            c.pause(CarouselPause.hover, true);
          }
        },
        onExit: (event) {
          if (event.kind == PointerDeviceKind.mouse) {
            c.pause(CarouselPause.hover, false);
          }
        },
        child: Focus(
          canRequestFocus: false,
          onFocusChange: (focus) {
            if (focus && keyboardFocus) {
              c.setPlaying(false, reason: CarouselReason.focus);
            }
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.showPlay)
                button(
                  c.playing ? widget.stopLabel : widget.playLabel,
                  () => c.setPlaying(!c.playing),
                ),
              Focus(
                focusNode: viewportFocus,
                skipTraversal: false,
                onKeyEvent: viewportKey,
                child: NotificationListener<ScrollMetricsNotification>(
                  onNotification: (event) {
                    if (event.depth == 0) queueVisibility();
                    return false;
                  },
                  child: Listener(
                    behavior: HitTestBehavior.translucent,
                    onPointerDown: startTouch,
                    onPointerUp: endTouch,
                    onPointerCancel: endTouch,
                    child: SizedBox(
                      height: widget.height,
                      child: c.variableSize
                          ? measuredViewport()
                          : NotificationListener<ScrollNotification>(
                              onNotification: onScroll,
                              child: PageView.builder(
                                scrollBehavior: viewportBehavior,
                                controller: pages,
                                scrollDirection: c.vertical
                                    ? Axis.vertical
                                    : Axis.horizontal,
                                physics: c.drag
                                    ? null
                                    : const NeverScrollableScrollPhysics(),
                                itemCount: c.pageCount,
                                findChildIndexCallback: (key) =>
                                    key is ValueKey<int> &&
                                        key.value < c.pageCount
                                    ? c.trackIndex(
                                        key.value,
                                        origin: loopMotion?.originPage,
                                      )
                                    : null,
                                itemBuilder: (_, physical) {
                                  final p = c.logicalIndex(
                                    physical,
                                    origin: loopMotion?.originPage,
                                  );
                                  return Flex(
                                    key: ValueKey(p),
                                    direction: c.vertical
                                        ? Axis.vertical
                                        : Axis.horizontal,
                                    children: [
                                      for (final i in c.slidesOnPage(p))
                                        Expanded(child: slide(i)),
                                    ],
                                  );
                                },
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  button(
                    widget.previousLabel,
                    c.canPrevious ? () => c.step(-1) : null,
                  ),
                  button(widget.nextLabel, c.canNext ? () => c.step(1) : null),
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

/// Evaluate at traversal time so a slide can add or disable its own controls.
class _ViewportFocusNode extends FocusNode {
  _ViewportFocusNode(this.slides);
  final Map<int, FocusNode> slides;

  @override
  bool get skipTraversal =>
      super.skipTraversal ||
      slides.values.any(
        (slide) =>
            slide.parent != null && slide.traversalDescendants.isNotEmpty,
      );
}

class _PageSpringCurve extends Curve {
  const _PageSpringCurve(this.motion);
  final SpringMotion motion;
  @override
  double transformInternal(double t) => motion.progress(t);
}
