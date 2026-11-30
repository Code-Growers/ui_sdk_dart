import 'primitive.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

class SdkCarousel extends StatefulComponent {
  const SdkCarousel({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    required this.slideBuilder,
    this.height,
    this.slideExtent,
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
  web.ResizeObserver? resize;
  web.IntersectionObserver? intersection;
  late final hidden = ((web.Event _) => c.pause(
    CarouselPause.hidden,
    web.document.hidden,
  )).toJS;
  Timer? settled;
  bool freeScroll = false;
  final observed = <web.HTMLElement>{};
  void measure() {
    final v = viewport;
    if (!mounted || !c.variableSize || v == null || extent <= 0) return;
    final elements = v.querySelectorAll('[data-slot=carousel-item]');
    final current = {
      for (var i = 0; i < elements.length; i++)
        elements.item(i) as web.HTMLElement,
    };
    for (final el in observed.difference(current)) resize?.unobserve(el);
    for (final el in current.difference(observed)) resize?.observe(el);
    observed
      ..clear()
      ..addAll(current);
    final origin = v.getBoundingClientRect();
    final scroll = c.vertical ? v.scrollTop : v.scrollLeft.abs();
    final measured = <CarouselSlideBox>[
      for (final el in current)
        (() {
          final r = el.getBoundingClientRect();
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
      viewport: extent,
      maxScroll: (c.vertical ? v.scrollHeight : v.scrollWidth) - extent,
    );
  }

  late int page;
  void position([double? restored]) {
    final v = viewport;
    if (v == null || extent == 0 || c.disabled) return;
    final offset = restored ?? (c.rotatesTrack ? extent : c.offsetFor(extent));
    if (c.vertical) {
      v.scrollTop = offset;
    } else {
      v.scrollLeft = rtl ? -offset : offset;
    }
  }

  void update() {
    if (!mounted) return;
    setState(() {});
    if (page != c.page) {
      page = c.page;
      settled?.cancel();
      if (kIsWeb && !freeScroll)
        context.binding.addPostFrameCallback(() {
          if (mounted) {
            position();
            c.onPageChangeComplete?.call(page);
          }
        });
    }
  }

  void setup() {
    if (!mounted || !kIsWeb) return;
    c.attach(
      reducedMotion: web.window
          .matchMedia('(prefers-reduced-motion: reduce)')
          .matches,
    );
    final v = viewport;
    if (v == null) return;
    resize = web.ResizeObserver(
      (() {
        if (mounted) {
          measure();
          position();
        }
      }).toJS,
    )..observe(v);
    intersection = web.IntersectionObserver(
      ((JSArray<web.IntersectionObserverEntry> entries) {
        if (mounted && entries.toDart.isNotEmpty)
          c.pause(CarouselPause.offscreen, !entries.toDart.last.isIntersecting);
      }).toJS,
    )..observe(v);
    web.document.addEventListener('visibilitychange', hidden);
    c.pause(CarouselPause.hidden, web.document.hidden);
    position();
    update();
  }

  void cleanup() {
    settled?.cancel();
    resize?.disconnect();
    observed.clear();
    intersection?.disconnect();
    if (kIsWeb) web.document.removeEventListener('visibilitychange', hidden);
  }

  @override
  void initState() {
    super.initState();
    page = c.page;
    c.addListener(update);
    if (kIsWeb) context.binding.addPostFrameCallback(setup);
  }

  @override
  void didUpdateComponent(SdkCarousel old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      cleanup();
      old.controller.removeListener(update);
      old.controller.detach();
      page = c.page;
      c.addListener(update);
      if (kIsWeb) context.binding.addPostFrameCallback(setup);
    }
  }

  @override
  void dispose() {
    observation.dispose();
    cleanup();
    c.removeListener(update);
    c.detach();
    super.dispose();
  }

  void scroll() {
    if (!c.drag || c.disabled) return;
    settled?.cancel();
    settled = Timer(const Duration(milliseconds: 100), () {
      if (!mounted || extent == 0 || viewport == null) return;
      final offset = c.vertical
          ? viewport!.scrollTop
          : viewport!.scrollLeft.abs();
      final target = c.pageAfterScroll(offset, extent);
      if (target != c.page) {
        final rotated = c.offsetAfterRotation(target, offset);
        freeScroll = c.dragFree;
        try {
          c.go(target, reason: CarouselReason.drag);
        } finally {
          freeScroll = false;
        }
        if (!c.dragFree || target != c.page) {
          position();
        } else if (c.rotatesMeasuredTrack) {
          context.binding.addPostFrameCallback(() {
            if (!mounted || c.page != target) return;
            position(rotated);
            c.onPageChangeComplete?.call(target);
          });
        } else {
          c.onPageChangeComplete?.call(target);
        }
      }
    });
  }

  @override
  Component build(BuildContext context) {
    final m = component.controller;
    observation.bind(
      SdkObservationScope.of(context),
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
    if (kIsWeb && c.variableSize) context.binding.addPostFrameCallback(measure);
    if (c.disabled)
      return div([for (var i = 0; i < c.slideCount; i++) w.slideBuilder(i)]);
    return div(
      id: w.id,
      attributes: {
        'role': 'region',
        'aria-roledescription': 'carousel',
        'aria-label': w.label,
        'data-slot': 'carousel-root',
        if (c.playing) 'data-playing': '',
        if (c.paused) 'data-paused': '',
      },
      events: {
        'pointerenter': (e) {
          if ((e as web.PointerEvent).pointerType == 'mouse')
            c.pause(CarouselPause.hover, true);
        },
        'pointerleave': (_) => c.pause(CarouselPause.hover, false),
        'focusin': (e) {
          if ((e.target as web.Element).matches(':focus-visible'))
            c.setPlaying(false, reason: CarouselReason.focus);
        },
      },
      [
        if (w.showPlay)
          button(
            type: ButtonType.button,
            onClick: () => c.setPlaying(!c.playing),
            [.text(c.playing ? w.stopLabel : w.playLabel)],
          ),
        div(
          id: '${w.id}-viewport',
          attributes: {
            'tabindex': '0',
            'data-slot': 'carousel-viewport',
            'style':
                'overflow:${c.drag ? 'auto' : 'hidden'};scroll-snap-type:${c.dragFree
                    ? 'none'
                    : c.vertical
                    ? 'y mandatory'
                    : 'x mandatory'};scrollbar-width:none;${c.vertical ? 'height:${w.height ?? 200}px;' : ''}',
          },
          events: {
            'scroll': (_) => scroll(),
            'keydown': (event) {
              final e = event as web.KeyboardEvent;
              if (e.target == e.currentTarget && c.key(e.key, rtl: rtl))
                e.preventDefault();
            },
          },
          [
            div(
              attributes: {
                'aria-live': c.playing ? 'off' : 'polite',
                'style':
                    'display:flex;flex-direction:${c.vertical ? 'column' : 'row'};height:100%',
              },
              [
                if (c.variableSize)
                  for (var i = 0; i < c.slideCount; i++)
                    div(
                      attributes: {
                        'role': 'group',
                        'aria-roledescription': 'slide',
                        'id': '${w.id}-slide-$i',
                        'aria-label': '${i + 1} / ${c.slideCount}',
                        'data-slot': 'carousel-item',
                        'style':
                            'order:${c.slideTrackIndex(i)};flex:0 0 ${w.slideExtent == null ? "auto" : "${w.slideExtent!(i)}px"};scroll-snap-align:${(c.layout?.any((p) => p.slides.first == i) ?? true) ? c.align.name : "none"}',
                      },
                      [w.slideBuilder(i)],
                    )
                else
                  for (var p = 0; p < c.pageCount; p++)
                    div(
                      attributes: {
                        'data-slot': 'carousel-page',
                        'style':
                            'order:${kIsWeb ? c.trackIndex(p) : p};scroll-snap-align:start;flex:0 0 100%;min-width:0;display:flex;flex-direction:${c.vertical ? 'column' : 'row'}',
                      },
                      [
                        for (
                          var i = p * c.perPage;
                          i < math.min((p + 1) * c.perPage, c.slideCount);
                          i++
                        )
                          div(
                            attributes: {
                              'role': 'group',
                              'aria-roledescription': 'slide',
                              'id': '${w.id}-slide-$i',
                              'aria-label': '${i + 1} / ${c.slideCount}',
                              'data-slot': 'carousel-item',
                              if (p != c.page) 'inert': '',
                              'style': 'flex:1;min-width:0',
                            },
                            [w.slideBuilder(i)],
                          ),
                      ],
                    ),
              ],
            ),
          ],
        ),
        button(
          type: ButtonType.button,
          disabled: !c.canStep(-1),
          onClick: () => c.step(-1),
          [.text(w.previousLabel)],
        ),
        button(
          type: ButtonType.button,
          disabled: !c.canStep(1),
          onClick: () => c.step(1),
          [.text(w.nextLabel)],
        ),
        div(
          attributes: {
            'role': 'tablist',
            'aria-label': w.label,
            'data-slot': 'carousel-indicator-group',
          },
          [
            for (var i = 0; i < c.pageCount; i++)
              button(
                type: ButtonType.button,
                attributes: {
                  'aria-label': 'Page ${i + 1}',
                  'role': 'tab',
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
                    final e = event as web.KeyboardEvent,
                        to = c.indicatorTarget(i, e.key, rtl: rtl);
                    if (to == null) return;
                    e.preventDefault();
                    c.go(to, reason: CarouselReason.keyboard);
                    (web.document.getElementById('${w.id}-indicator-${c.page}')
                            as web.HTMLElement?)
                        ?.focus();
                  },
                },
                onClick: () => c.go(i, reason: CarouselReason.indicator),
                [.text('${i + 1}')],
              ),
          ],
        ),
      ],
    );
  }
}
