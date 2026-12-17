// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'input_event.dart' show isKeyEvent, wheelOnAxis;
import 'client_render.dart';
import 'pointer_position.dart';
import 'part_styles.dart';
import 'primitive.dart';
import 'focusable_descendants.dart';
import 'input_source.dart';
import 'drag_session.dart';
import 'dom_tree.dart' show hasDomProperty;

import 'dart:async';
import 'dart:math' as math;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

part 'carousel_drag.dart';

class SdkCarousel extends StatefulComponent {
  const SdkCarousel({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    required this.slideBuilder,
    this.height,
    this.slideExtent,
    this.disabled,
    this.showPlay = true,
    this.previousLabel = 'Previous',
    this.nextLabel = 'Next',
    this.playLabel = 'Play',
    this.stopLabel = 'Stop',
  });
  final String id, label, previousLabel, nextLabel, playLabel, stopLabel;
  final CarouselController controller;
  final Component Function(int index) slideBuilder;
  final double? height;
  final double Function(int index)? slideExtent;
  final bool showPlay;

  /// When supplied, updates the controller as the parent changes layout.
  final bool? disabled;
  @override
  State<SdkCarousel> createState() => _Carousel();
}

class _Carousel extends State<SdkCarousel> {
  final observation = ValueObservationBinding<int>();

  CarouselController get c => component.controller;
  web.HTMLElement? get viewport =>
      web.document.getElementById('${component.id}-viewport')
          as web.HTMLElement?;
  bool get rtl => web.window.getComputedStyle(viewport!).direction == 'rtl';
  double get extent =>
      (c.vertical ? viewport?.clientHeight : viewport?.clientWidth)
          ?.toDouble() ??
      0;
  final input = InputSource();
  late final focusables = FocusableDescendants(() => setState(() {}));
  web.ResizeObserver? resize;
  web.IntersectionObserver? intersection;
  late final hidden = ((web.Event _) => c.pause(
    CarouselPause.hidden,
    web.document.hidden,
  )).toJS;
  static const restTimeout = Duration(milliseconds: 120);
  Timer? settled;
  double? wheelAt;
  bool wheelCaughtSpring = false;

  bool get wheelTurning {
    final at = wheelAt;
    return at != null &&
        web.window.performance.now() - at < restTimeout.inMilliseconds;
  }

  void wheel(web.WheelEvent event) {
    if (c.disabled || !c.drag || !wheelOnAxis(event, vertical: c.vertical)) {
      return;
    }
    if (!touching) touched = false;
    wheelAt = web.window.performance.now();
    if (spring.moving) {
      wheelCaughtSpring = caughtSpring = true;
      stopSpring();
      scrolled = true;
    }
    settled?.cancel();
    settled = Timer(restTimeout, onRest);
  }

  bool supportsScrollEnd = false,
      touching = false,
      touched = false,
      caughtSpring = false,
      scrolled = false,
      restMissed = false;
  void cancelSettlement() {
    settled?.cancel();
    touched = scrolled = restMissed = false;
    wheelAt = null;
    wheelCaughtSpring = false;
  }

  int pageRevision = 0;
  bool freeScroll = false;
  final observed = <web.HTMLElement>{};
  final slideNodes = <int, web.HTMLElement>{};
  Set<int>? inView;
  int? focusedSlide;

  ({double value, List<double> pages}) scrollProgress(web.HTMLElement v) =>
      c.progressAt(
        c.vertical ? v.scrollTop : v.scrollLeft.abs(),
        extent,
        (c.vertical ? v.scrollHeight : v.scrollWidth) - extent,
        origin: loopMotion?.originPage,
      );

  int writtenHeight = -1;

  void writePageHeight() {
    final root = web.document.getElementById(component.id) as web.HTMLElement?;
    if (root == null) return;
    if (c.disabled) {
      if (writtenHeight != -1) {
        root.style.removeProperty('--carousel-page-height');
        writtenHeight = -1;
      }
      return;
    }
    var height = 0;
    for (final i in c.slidesOnPage(c.page)) {
      final h = slideNodes[i]?.offsetHeight ?? 0;
      if (h > height) height = h;
    }
    if (height == 0 || height == writtenHeight) return;
    writtenHeight = height;
    root.style.setProperty('--carousel-page-height', '${height}px');
  }

  void writeProgress(web.HTMLElement v) {
    final progress = scrollProgress(v);
    void write(web.HTMLElement? el, String name, double value) {
      final formatted = ((value * 10000).round() / 10000).toStringAsFixed(4);
      if (el != null && el.style.getPropertyValue(name) != formatted) {
        el.style.setProperty(name, formatted);
      }
    }

    write(
      web.document.getElementById(component.id) as web.HTMLElement?,
      '--carousel-progress',
      progress.value,
    );
    for (final (page, distance) in progress.pages.indexed) {
      for (final i in c.slidesOnPage(page)) {
        write(slideNodes[i], '--carousel-item-progress', distance);
      }
    }
  }

  void syncVisibility({bool measure = true, web.Element? focus}) {
    final v = viewport;
    if (v == null || slideNodes.isEmpty) return;
    if (measure) {
      final size = extent;
      if (size <= 0) return;
      final bounds = v.getBoundingClientRect();
      final start = c.vertical
          ? bounds.top + v.clientTop
          : bounds.left + v.clientLeft;
      final shown = <int>{};
      for (final entry in slideNodes.entries) {
        if (c.visibleIndexOf(entry.key) < 0) continue;
        final r = entry.value.getBoundingClientRect();
        final length = c.vertical ? r.height : r.width;
        final edge = c.vertical ? r.top : r.left;
        if (carouselSlideInView(edge - start, length, size)) {
          shown.add(entry.key);
        }
      }
      inView = shown;
      focus = web.document.activeElement;
    }
    final shown = inView;
    if (shown == null) return;
    focusedSlide = null;
    for (final entry in slideNodes.entries) {
      final el = entry.value, visible = shown.contains(entry.key);
      final holdsFocus = focus != null && el.contains(focus);
      if (holdsFocus) focusedSlide = entry.key;
      final hidden = !visible && !holdsFocus;
      if (visible != el.hasAttribute('data-in-view')) {
        el.toggleAttribute('data-in-view', visible);
      }
      if (hidden != el.hasAttribute('inert')) {
        el.toggleAttribute('inert', hidden);
      }
      if (hidden && el.getAttribute('aria-hidden') != 'true') {
        el.setAttribute('aria-hidden', 'true');
      } else if (!hidden && el.hasAttribute('aria-hidden')) {
        el.removeAttribute('aria-hidden');
      }
    }
  }

  void measure() {
    final v = viewport;
    if (!mounted || v == null || c.disabled || resize == null) return;
    final elements = v.querySelectorAll(
      ':scope > div > [data-slot=carousel-item],'
      ':scope > div > [data-slot=carousel-page] > [data-slot=carousel-item]',
    );
    final current = {
      for (var i = 0; i < elements.length; i++)
        elements.item(i) as web.HTMLElement,
    };
    for (final el in observed.difference(current)) {
      resize?.unobserve(el);
    }
    for (final el in current.difference(observed)) {
      resize?.observe(el);
    }
    observed
      ..clear()
      ..addAll(current);
    if (v.getClientRects().length == 0) {
      // A hidden viewport has no new evidence about individual slides.
      return;
    }
    if (current.length != c.slideCount) return;
    slideNodes.clear();
    final omitted = <int>{};
    final shown = <web.HTMLElement>[];
    for (final (i, el) in current.indexed) {
      slideNodes[i] = el;
      if (!c.includesSlide(i)) continue;
      if (el.getClientRects().length == 0) {
        omitted.add(i);
      } else {
        shown.add(el);
      }
    }
    c.setSlidesWithoutLayout(omitted);
    syncVisibility();
    if (!c.variableSize || extent <= 0) {
      writeProgress(v);
      return;
    }
    final origin = v.getBoundingClientRect();
    final scroll = c.vertical ? v.scrollTop : v.scrollLeft.abs();
    double px(String value) =>
        double.tryParse(value.replaceFirst('px', '')) ?? 0;
    final margins = <CarouselScrollMargin>[];
    final measured = <CarouselSlideBox>[
      for (final el in shown)
        (() {
          final r = el.getBoundingClientRect();
          final style = web.window.getComputedStyle(el);
          margins.add((
            start: px(
              c.vertical
                  ? style.scrollMarginTop
                  : rtl
                  ? style.scrollMarginRight
                  : style.scrollMarginLeft,
            ),
            end: px(
              c.vertical
                  ? style.scrollMarginBottom
                  : rtl
                  ? style.scrollMarginLeft
                  : style.scrollMarginRight,
            ),
          ));
          return (
            start:
                scroll +
                (c.vertical
                    ? r.top - origin.top
                    : rtl
                    ? origin.right - r.right
                    : r.left - origin.left),
            size: c.vertical ? r.height : r.width,
          );
        })(),
    ];
    final sorted = measured.toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    final gap = sorted.length < 2
        ? 0.0
        : sorted[1].start - sorted[0].start - sorted[0].size;
    var at = sorted.firstOrNull?.start ?? 0.0;
    final natural = <CarouselSlideBox>[];
    for (final slide in measured) {
      natural.add((start: at, size: slide.size));
      at += slide.size + gap;
    }
    c.measure(
      c.loop ? natural : measured,
      margins: margins,
      viewport: extent,
      maxScroll: (c.vertical ? v.scrollHeight : v.scrollWidth) - extent,
    );
    writeProgress(v);
    writePageHeight();
  }

  late int page;
  late int visibleCount;
  double? positionedExtent;
  void position([double? restored]) {
    final v = viewport;
    final size = extent;
    if (v == null || size == 0 || c.disabled) return;
    positionedExtent = size;
    final offset = restored ?? (c.rotatesTrack ? size : c.offsetFor(size));
    v.scrollTo(
      web.ScrollToOptions(
        left: c.vertical ? v.scrollLeft : (rtl ? -offset : offset),
        top: c.vertical ? offset : v.scrollTop,
        behavior: 'instant',
      ),
    );
  }

  final spring = CarouselPageSpring();
  late final pointerDrag = _CarouselDrag(this);
  CarouselLoopMotion? loopMotion;
  bool nativeSettlement = false;

  void positionMotion(double at) {
    final loop = loopMotion;
    if (loop == null) {
      pointerDrag.stretch(at);
      position(at);
      return;
    }
    final before = loop.originPage;
    final offset = loop.toViewport(at, extent);
    final origin = loop.originPage;
    if (origin != before) {
      if (!c.variableSize && c.visibleSlideCount == c.slideCount) {
        final pages = viewport!.firstElementChild!.children;
        for (var i = 0; i < pages.length; i++) {
          (pages.item(i) as web.HTMLElement).style.order =
              '${c.trackIndex(i, origin: origin)}';
        }
      } else {
        for (final entry in slideNodes.entries) {
          final ordinal = c.visibleIndexOf(entry.key);
          if (ordinal < 0) continue;
          final order = c.variableSize
              ? c.slideTrackIndex(entry.key, origin: origin)
              : c.trackIndex(ordinal ~/ c.perPage, origin: origin) * c.perPage +
                    ordinal % c.perPage;
          entry.value.style.order = '$order';
        }
      }
    }
    pointerDrag.stretch(offset);
    position(offset);
  }

  int? animationFrame;
  String get snapType =>
      c.dragFree || spring.moving || caughtSpring || pointerDrag.dragging
      ? 'none'
      : c.vertical
      ? 'y mandatory'
      : 'x mandatory';

  void stopSpring() {
    if (animationFrame case final frame?) {
      web.window.cancelAnimationFrame(frame);
    }
    animationFrame = null;
    if (!spring.moving) return;
    spring.stop();
    viewport?.style.scrollSnapType = snapType;
  }

  void movePage(int revision, {double? freeOffset, double? releaseVelocity}) {
    final v = viewport, size = extent;
    if (v == null ||
        size <= 0 ||
        c.disabled ||
        touching ||
        pointerDrag.dragging) {
      return;
    }
    final physical =
        (c.vertical ? v.scrollTop : v.scrollLeft.abs()) + pointerDrag.overshoot;
    final loop = loopMotion;
    final from = loop?.fromViewport(physical, size) ?? physical;
    final to = freeOffset != null
        ? loop?.fromViewport(freeOffset, size) ?? freeOffset
        : loop?.targetOffset(size) ??
              (c.rotatesTrack ? size : c.offsetFor(size));
    if ((releaseVelocity == null &&
            loop == null &&
            (c.rotatesTrack || c.rotatesMeasuredTrack)) ||
        (from - to).abs() <= .5 ||
        web.window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      v.style.scrollSnapType = 'none';
      positionMotion(to);
      loopMotion = null;
      stopSpring();
      v.style.scrollSnapType = snapType;
      writeProgress(v);
      c.onPageChangeComplete?.call(page);
      return;
    }
    if (animationFrame case final frame?) {
      web.window.cancelAnimationFrame(frame);
    }
    final start = web.window.performance.now();
    final motion = spring.move(
      from,
      to,
      start,
      releaseVelocity: releaseVelocity,
    );
    v.style.scrollSnapType = 'none';
    late final JSFunction tick;
    tick = ((double now) {
      if (!mounted || pageRevision != revision || !spring.moving) return;
      final elapsed = math.max(0.0, now - start);
      if (elapsed < motion.duration.inMilliseconds) {
        positionMotion(motion.position(elapsed));
        animationFrame = web.window.requestAnimationFrame(tick);
      } else {
        positionMotion(to);
        loopMotion = null;
        stopSpring();
        writeProgress(v);
        c.onPageChangeComplete?.call(page);
      }
    }).toJS;
    animationFrame = web.window.requestAnimationFrame(tick);
  }

  late bool wasDisabled;
  void update() {
    if (!mounted) return;
    setState(() {});
    if (wasDisabled != c.disabled) {
      wasDisabled = c.disabled;
      page = c.page;
      visibleCount = c.visibleSlideCount;
      cleanup(keepSlides: true);
      if (!c.disabled && kIsWeb) context.binding.addPostFrameCallback(setup);
      return;
    }
    if (c.disabled) return;
    final changedPage = page != c.page;
    final layoutChanged =
        visibleCount != c.visibleSlideCount ||
        loopMotion?.matchesLayout == false;
    final interrupted = layoutChanged && loopMotion != null;
    if (changedPage || layoutChanged) pageRevision++;
    final revision = pageRevision;
    if (changedPage || layoutChanged) {
      if (layoutChanged) {
        loopMotion = null;
        stopSpring();
      } else if (kIsWeb &&
          (c.rotatesTrack || c.rotatesMeasuredTrack) &&
          !nativeSettlement) {
        (loopMotion ??= CarouselLoopMotion(c, page)).follow(c.page);
      }
      visibleCount = c.visibleSlideCount;
      page = c.page;
      if (kIsWeb && changedPage) writePageHeight();
      cancelSettlement();
      if (kIsWeb && !freeScroll) {
        context.binding.addPostFrameCallback(() {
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

  void setup() {
    if (!mounted || !kIsWeb || resize != null) return;
    c.attach(
      // A subscriber may rebuild a parent while Jaspr is replacing the carousel.
      scheduleSubscribers: scheduleMicrotask,
      readProgress: () =>
          viewport == null ? 0 : scrollProgress(viewport!).value,
      reducedMotion: web.window
          .matchMedia('(prefers-reduced-motion: reduce)')
          .matches,
    );
    final v = viewport;
    ensureHiddenPartsStyle(v);
    if (c.disabled || v == null) return;
    input.attach();
    focusables.watch(v);
    supportsScrollEnd = hasDomProperty(v, 'onscrollend');
    resize = web.ResizeObserver(
      (() {
        if (mounted && !c.disabled) {
          final oldSize = positionedExtent, oldLayout = c.layout;
          measure();
          if (touching ||
              pointerDrag.dragging ||
              caughtSpring ||
              loopMotion != null && !spring.moving) {
            return;
          }
          if (!spring.moving) {
            position();
          } else if (oldSize != extent || oldLayout != c.layout) {
            movePage(pageRevision);
          }
        }
      }).toJS,
    )..observe(v);
    intersection = web.IntersectionObserver(
      ((JSArray<web.IntersectionObserverEntry> entries) {
        if (mounted && !c.disabled && entries.toDart.isNotEmpty) {
          c.pause(CarouselPause.offscreen, !entries.toDart.last.isIntersecting);
        }
      }).toJS,
    )..observe(v);
    web.document.addEventListener('visibilitychange', hidden);
    c.pause(CarouselPause.hidden, web.document.hidden);
    position();
    update();
  }

  void cleanup({bool keepSlides = false}) {
    if (kIsWeb) pointerDrag.dispose();
    stopSpring();
    loopMotion = null;
    pageRevision++;
    cancelSettlement();
    touching = caughtSpring = false;
    if (kIsWeb) input.dispose();
    focusables.stop();
    resize?.disconnect();
    resize = null;
    positionedExtent = null;
    observed.clear();
    if (!keepSlides) slideNodes.clear();
    inView = null;
    focusedSlide = null;
    intersection?.disconnect();
    if (kIsWeb) {
      web.document.removeEventListener('visibilitychange', hidden);
      if (writtenHeight != -1) {
        (web.document.getElementById(component.id) as web.HTMLElement?)?.style
            .removeProperty('--carousel-page-height');
        writtenHeight = -1;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    if (component.disabled case final value?) c.setDisabled(value);
    wasDisabled = c.disabled;
    page = c.page;
    visibleCount = c.visibleSlideCount;
    if (rendersOnClient(context)) c.addListener(update);
    if (kIsWeb) context.binding.addPostFrameCallback(setup);
  }

  @override
  void didUpdateComponent(SdkCarousel old) {
    super.didUpdateComponent(old);
    // Reordering same-size children does not trigger ResizeObserver.
    if (kIsWeb && old.controller == c) {
      context.binding.addPostFrameCallback(() {
        if (!mounted || c.disabled || resize == null) return;
        final before = c.layout;
        measure();
        if (before != c.layout &&
            !touching &&
            !pointerDrag.dragging &&
            !spring.moving) {
          position();
        }
      });
    }
    if (old.controller != c) {
      cleanup();
      old.controller.removeListener(update);
      old.controller.detach();
      old.controller.setSlidesWithoutLayout({});
      if (component.disabled case final value?) c.setDisabled(value);
      wasDisabled = c.disabled;
      page = c.page;
      visibleCount = c.visibleSlideCount;
      if (rendersOnClient(context)) c.addListener(update);
      if (kIsWeb) context.binding.addPostFrameCallback(setup);
    } else if (component.disabled != old.disabled &&
        component.disabled != null) {
      c.setDisabled(component.disabled!);
    }
  }

  @override
  void dispose() {
    observation.dispose();
    cleanup();
    c.removeListener(update);
    c.detach();
    c.setSlidesWithoutLayout({});
    super.dispose();
  }

  void pressEdgeSlide(web.MouseEvent event) {
    final target = event.target as web.Element;
    if (event.defaultPrevented ||
        target.closest('[data-slot=carousel-viewport]') != viewport ||
        !target.matches(
          '[data-slot=carousel-viewport], [data-slot=carousel-content], [data-slot=carousel-page]',
        )) {
      return;
    }
    // The browser retargets a click on an inert slide to its nearest live ancestor.
    for (final entry in slideNodes.entries) {
      if (!entry.value.hasAttribute('inert')) continue;
      final r = entry.value.getBoundingClientRect();
      if (event.viewportX >= r.left &&
          event.viewportX < r.right &&
          event.viewportY >= r.top &&
          event.viewportY < r.bottom) {
        final page = c.pageOfSlide(entry.key);
        if (page != null) c.go(page, reason: CarouselReason.itemPress);
        return;
      }
    }
  }

  void viewportKey(web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    if (event.defaultPrevented ||
        event.altKey ||
        event.ctrlKey ||
        event.metaKey ||
        event.shiftKey) {
      return;
    }
    final target = event.target as web.Element;
    if (target.closest('[data-slot=carousel-viewport]') != viewport ||
        target.closest(
              'input, textarea, select, [contenteditable]:not([contenteditable="false"]), '
              '[role=slider], [role=spinbutton], [role=listbox], [role=grid], [role=tablist], '
              '[role=menu], [role=menubar], [role=radiogroup], [role=tree], [role=toolbar]',
            ) !=
            null) {
      return;
    }
    final next = c.viewportKeyTarget(event.key, rtl: rtl);
    if (next == null) return;
    event.preventDefault();
    final before = c.page, slide = target.closest('[data-slot=carousel-item]');
    if (!c.go(next, reason: CarouselReason.keyboard) ||
        c.page == before ||
        slide == null) {
      return;
    }
    final first = c.slidesOnPage(c.page).first;
    final item = web.document.getElementById(
      '${component.id}-slide-$first',
    ) as web.HTMLElement?;
    if (item == null || item == slide) return;
    // The old render still marks this page inert until the next build.
    item.removeAttribute('inert');
    item.removeAttribute('aria-hidden');
    if (!item.hasAttribute('tabindex')) item.tabIndex = -1;
    item.focus(web.FocusOptions(preventScroll: true));
  }

  void scroll() {
    if (c.disabled) return;
    syncVisibility();
    if (viewport case final v?) writeProgress(v);
    if (!c.drag || c.disabled || spring.moving || pointerDrag.dragging) return;
    scrolled = true;
    settled?.cancel();
    if (!supportsScrollEnd || wheelAt != null) {
      settled = Timer(restTimeout, onRest);
    }
  }

  void touchStart() {
    if (c.disabled || touching) return;
    touched = touching = true;
    if (spring.moving) {
      caughtSpring = true;
      stopSpring();
      scrolled = restMissed = true;
    } else {
      restMissed = false;
    }
    c.pause(CarouselPause.touch, true);
  }

  void touchEnd(web.TouchEvent event) {
    if (!touching || event.touches.length != 0) return;
    touching = false;
    c.pause(CarouselPause.touch, false);
    if (restMissed) {
      // The browser may start a fling on lift after sending scrollend.
      settled?.cancel();
      settled = Timer(restTimeout, onRest);
    }
  }

  void onRest() {
    if (!scrolled) return;
    if (touching) {
      restMissed = true;
      return;
    }
    if (wheelTurning) {
      settled?.cancel();
      settled = Timer(restTimeout, onRest);
      return;
    }
    final reason = touched || caughtSpring && !wheelCaughtSpring
        ? CarouselReason.swipe
        : CarouselReason.scroll;
    cancelSettlement();
    if (!mounted || extent == 0 || viewport == null) return;
    // A resize can scroll the track before its observer has positioned the
    // current page at the new size. That scroll is not a drag to a new page.
    if (extent != positionedExtent) {
      measure();
      position();
      return;
    }
    final offset = c.vertical
        ? viewport!.scrollTop
        : viewport!.scrollLeft.abs();
    final target =
        loopMotion?.catchAt(offset, extent) ??
        c.pageAfterScroll(
          offset,
          extent,
          interrupted: caughtSpring,
          reason: reason,
        );
    if (caughtSpring) {
      caughtSpring = false;
      if (target != c.page) {
        freeScroll = true;
        try {
          c.go(target, reason: reason);
        } finally {
          freeScroll = false;
        }
      }
      loopMotion?.follow(c.page);
      if (!c.dragFree || c.page != target) {
        movePage(pageRevision);
      } else {
        if (loopMotion case final loop?) {
          positionMotion(loop.fromViewport(offset, extent));
          loopMotion = null;
        }
        c.onPageChangeComplete?.call(c.page);
      }
      return;
    }
    if (target != c.page) {
      final rotated = c.offsetAfterRotation(target, offset);
      freeScroll = c.dragFree;
      nativeSettlement = true;
      try {
        c.go(target, reason: reason);
      } finally {
        nativeSettlement = freeScroll = false;
      }
      if (!c.dragFree || target != c.page) {
        position();
      } else if (c.rotatesMeasuredTrack) {
        final revision = pageRevision;
        context.binding.addPostFrameCallback(() {
          if (!mounted || pageRevision != revision || c.page != target) return;
          position(rotated);
          c.onPageChangeComplete?.call(target);
        });
      } else {
        c.onPageChangeComplete?.call(target);
      }
    }
  }

  @override
  Component build(BuildContext context) {
    final m = component.controller;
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
      label: component.label,
    );

    final w = component;
    final orientation = c.vertical ? 'vertical' : 'horizontal';
    final contentId = '${w.id}-content';
    final enabled = !c.disabled;
    if (enabled && kIsWeb) context.binding.addPostFrameCallback(measure);
    final filtered = c.visibleSlideCount != c.slideCount;
    final activeSlides = c.pageCount == 0
        ? <int>{}
        : c.slidesOnPage(c.page).toSet();
    final snapStarts = c.layout?.map((p) => p.slides.first).toSet();
    Component slide(int i) {
      final ordinal = c.visibleIndexOf(i);
      final visible = ordinal >= 0;
      final active = visible && activeSlides.contains(i);
      final shown = inView?.contains(i);
      final inaccessible =
          (shown == null ? !c.variableSize && !active : !shown) &&
          focusedSlide != i;
      final el =
          slideNodes[i] ??
          (kIsWeb
              ? web.document.getElementById('${w.id}-slide-$i')
                    as web.HTMLElement?
              : null);
      final css = el?.style;
      // Jaspr reconciles the complete style and attribute lists on each build.
      // Keep author visibility rules while updating the SDK's layout properties.
      const layoutProperties = {
        'flex',
        'flex-grow',
        'flex-shrink',
        'flex-basis',
        'order',
        'min-width',
        'min-height',
        'scroll-snap-align',
        'scroll-snap-stop',
      };
      final style = <String, String>{};
      if (css != null) {
        for (var n = 0; n < css.length; n++) {
          final name = css.item(n);
          if (!layoutProperties.contains(name) &&
              (enabled || name != '--carousel-item-progress')) {
            final priority = css.getPropertyPriority(name);
            style[name] =
                '${css.getPropertyValue(name)}${priority.isEmpty ? "" : " !$priority"}';
          }
        }
      }
      if (!enabled) {
        return div(
          id: '${w.id}-slide-$i',
          classes: el?.className,
          styles: style.isEmpty ? null : Styles(raw: style),
          attributes: {
            'data-slot': 'carousel-item',
            if (!c.includesSlide(i)) 'data-carousel-excluded': '',
            if (el?.getAttribute('hidden') case final value?) 'hidden': value,
          },
          [w.slideBuilder(i)],
        );
      }
      if (c.variableSize) {
        final size = w.slideExtent == null ? 'auto' : '${w.slideExtent!(i)}px';
        style['flex'] = '0 0 $size';
        style['scroll-snap-align'] =
            visible && (snapStarts?.contains(i) ?? true)
            ? c.align.name
            : 'none';
        if (!c.skipSnaps && style['scroll-snap-align'] != 'none') {
          style['scroll-snap-stop'] = 'always';
        }
        if (visible) {
          style['order'] =
              '${c.slideTrackIndex(i, origin: loopMotion?.originPage)}';
        }
      } else {
        style['min-width'] = '0';
        if (filtered && visible) {
          final page = ordinal ~/ c.perPage, inPage = ordinal % c.perPage;
          final count = math.min(
            c.perPage,
            c.visibleSlideCount - page * c.perPage,
          );
          style['min-height'] = '0';
          style['flex'] = '0 0 ${100 / count}%';
          style['scroll-snap-align'] = inPage == 0 ? 'start' : 'none';
          if (!c.skipSnaps && inPage == 0) style['scroll-snap-stop'] = 'always';
          style['order'] =
              '${c.trackIndex(page, origin: loopMotion?.originPage) * c.perPage + inPage}';
        } else {
          style['flex'] = '1';
        }
      }
      return div(
        classes: el?.getAttribute('class'),
        styles: Styles(raw: style),
        attributes: {
          'role': 'group',
          'aria-roledescription': 'slide',
          'id': '${w.id}-slide-$i',
          'data-slot': 'carousel-item',
          'data-orientation': orientation,
          if (!c.includesSlide(i)) 'data-carousel-excluded': '',
          if (el?.getAttribute('hidden') case final value?) 'hidden': value,
          if (el?.getAttribute('tabindex') case final value?) 'tabindex': value,
          if (visible) 'aria-label': '${ordinal + 1} of ${c.visibleSlideCount}',
          if (active) 'data-active': '',
          if (shown == true) 'data-in-view': '',
          if (inaccessible) ...{'inert': '', 'aria-hidden': 'true'},
        },
        [w.slideBuilder(i)],
      );
    }

    return div(
      id: w.id,
      attributes: {
        if (enabled) ...{
          'role': 'region',
          'aria-roledescription': 'carousel',
          'aria-label': w.label,
          'style': '--carousel-interval:${c.interval.inMilliseconds}ms',
          'data-orientation': orientation,
          if (c.playing) 'data-playing': '',
          if (c.paused) 'data-paused': '',
        },
        'data-slot': 'carousel-root',
      },
      events: !enabled
          ? {}
          : {
              'pointerenter': (e) {
                if ((e as web.PointerEvent).pointerType == 'mouse') {
                  c.pause(CarouselPause.hover, true);
                }
              },
              'pointerleave': (e) {
                if ((e as web.PointerEvent).pointerType == 'mouse') {
                  c.pause(CarouselPause.hover, false);
                }
              },
              'focusin': (e) {
                final from = (e as web.FocusEvent).relatedTarget;
                final root = e.currentTarget as web.Element;
                if (input.focusFromKeyboard &&
                    !(from != null &&
                        from.isA<web.Node>() &&
                        root.contains(from as web.Node))) {
                  c.setPlaying(false, reason: CarouselReason.focus);
                }
              },
            },
      [
        if (w.showPlay)
          button(
            type: ButtonType.button,
            attributes: {
              'data-slot': 'carousel-play-toggle',
              if (!enabled) 'hidden': '',
              'aria-controls': contentId,
              if (c.playing) 'data-playing': '',
              if (c.paused) 'data-paused': '',
            },
            onClick: () => c.setPlaying(!c.playing),
            [.text(c.playing ? w.stopLabel : w.playLabel)],
          ),
        div(
          id: '${w.id}-viewport',
          attributes: {
            'data-slot': 'carousel-viewport',
            if (enabled) ...{
              'tabindex': focusables.hasTabStop ? '-1' : '0',
              if (pointerDrag.dragging) 'data-dragging': '',
              'data-orientation': orientation,
              'style':
                  'overflow:${c.drag ? 'auto' : 'hidden'};scroll-snap-type:$snapType;scrollbar-width:none;${pointerDrag.pressed ? 'user-select:none;' : ''}${c.vertical ? 'height:${w.height ?? 200}px;' : ''}',
            },
          },
          events: !enabled
              ? {}
              : {
                  'focusin': (e) => syncVisibility(
                    measure: false,
                    focus: e.target as web.Element,
                  ),
                  'focusout': (e) {
                    final next = (e as web.FocusEvent).relatedTarget;
                    syncVisibility(
                      measure: false,
                      focus: next != null && next.isA<web.Element>()
                          ? next as web.Element
                          : null,
                    );
                  },
                  'pointerdown': (event) =>
                      pointerDrag.down(event as web.PointerEvent),
                  'click': (event) => pressEdgeSlide(event as web.MouseEvent),
                  'dragstart': (event) {
                    if (pointerDrag.pressed) event.preventDefault();
                  },
                  'wheel': (event) => wheel(event as web.WheelEvent),
                  'scroll': (_) => scroll(),
                  'scrollend': (_) {
                    if (supportsScrollEnd) onRest();
                  },
                  'touchstart': (_) => touchStart(),
                  'touchend': (e) => touchEnd(e as web.TouchEvent),
                  'touchcancel': (e) => touchEnd(e as web.TouchEvent),
                  'keydown': (event) {
                    if (isKeyEvent(event)) {
                      viewportKey(event as web.KeyboardEvent);
                    }
                  },
                },
          [
            div(
              attributes: {
                'id': contentId,
                'data-slot': 'carousel-content',
                if (enabled) ...{
                  'data-orientation': orientation,
                  'aria-atomic': 'false',
                  'aria-live': c.playing ? 'off' : 'polite',
                  'style':
                      'display:var(--carousel-display,flex);flex-direction:${c.vertical ? 'column' : 'row'};height:100%',
                },
              },
              [
                if (c.variableSize)
                  for (var i = 0; i < c.slideCount; i++) slide(i)
                else
                  for (var p = 0; p < (c.slideCount / c.perPage).ceil(); p++)
                    div(
                      attributes: {
                        'data-slot': 'carousel-page',
                        'style': filtered || !enabled
                            ? 'display:contents'
                            : 'order:${kIsWeb ? c.trackIndex(p, origin: loopMotion?.originPage) : p};scroll-snap-align:start;${c.skipSnaps ? '' : 'scroll-snap-stop:always;'}flex:0 0 100%;min-width:0;display:flex;flex-direction:${c.vertical ? 'column' : 'row'}',
                      },
                      [
                        for (
                          var i = p * c.perPage;
                          i < math.min((p + 1) * c.perPage, c.slideCount);
                          i++
                        )
                          slide(i),
                      ],
                    ),
              ],
            ),
          ],
        ),
        button(
          type: ButtonType.button,
          attributes: {
            'data-slot': 'carousel-previous',
            if (!enabled) 'hidden': '',
            'aria-controls': contentId,
            if (!c.canPrevious) ...{
              'aria-disabled': 'true',
              'data-disabled': '',
            },
          },
          onClick: c.canPrevious ? () => c.step(-1) : null,
          [.text(w.previousLabel)],
        ),
        button(
          type: ButtonType.button,
          attributes: {
            'data-slot': 'carousel-next',
            if (!enabled) 'hidden': '',
            'aria-controls': contentId,
            if (!c.canNext) ...{'aria-disabled': 'true', 'data-disabled': ''},
          },
          onClick: c.canNext ? () => c.step(1) : null,
          [.text(w.nextLabel)],
        ),
        div(
          attributes: {
            'role': 'tablist',
            'aria-label': w.label,
            'data-slot': 'carousel-indicator-group',
            if (!enabled) 'hidden': '',
          },
          [
            for (var i = 0; i < c.pageCount; i++)
              button(
                type: ButtonType.button,
                attributes: {
                  'aria-label': 'Page ${i + 1}',
                  'role': 'tab',
                  'data-slot': 'carousel-indicator',
                  if (i == c.page) 'data-selected': '',
                  'id': '${w.id}-indicator-$i',
                  'tabindex': i == c.page ? '0' : '-1',
                  'aria-selected': '${i == c.page}',
                  'aria-controls': c
                      .slidesOnPage(i)
                      .map((slide) => '${w.id}-slide-$slide')
                      .join(' '),
                },
                events: {
                  'keydown': (event) {
                    // A keydown with no key, like the one autofill sends, isn't a key.
                    if (!isKeyEvent(event)) return;
                    final e = event as web.KeyboardEvent,
                        to = c.indicatorTarget(i, e.key, rtl: rtl);
                    if (to == null) return;
                    e.preventDefault();
                    c.go(to, reason: CarouselReason.keyboard);
                    (web.document.getElementById(
                      '${w.id}-indicator-${c.page}',
                    ) as web.HTMLElement?)?.focus();
                  },
                },
                onClick: () => c.go(i, reason: CarouselReason.indicator),
                [.text('${i + 1}')],
              ),
          ],
        ),
        if (c.hasExcludedSlides)
          Component.element(
            tag: 'style',
            children: [
              Component.text(
                '[data-slot="carousel-item"][data-carousel-excluded]{display:none!important}',
              ),
            ],
          ),
      ],
    );
  }
}
