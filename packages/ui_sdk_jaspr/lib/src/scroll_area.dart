import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'pointer_position.dart';
import 'focusable_descendants.dart';

class SdkScrollArea extends StatefulComponent {
  const SdkScrollArea({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    required this.content,
    this.height,
    this.horizontal = false,
    this.vertical = true,
    this.thickness = 10,
    this.endLabel,
    this.viewportTabIndex,
  });
  final String id, label;
  final double? height;
  final double thickness;
  final bool horizontal, vertical;
  final ScrollAreaController controller;
  final Component content;
  final String? endLabel;
  final int? viewportTabIndex;
  @override
  State<SdkScrollArea> createState() => _Area();
}

class _Area extends State<SdkScrollArea> {
  ScrollAreaController get c => component.controller;
  final viewport = GlobalNodeKey<web.HTMLElement>();
  web.HTMLElement? get view => viewport.currentNode;
  web.ResizeObserver? observer;
  late final focusables = FocusableDescendants(() => setState(() {}));

  bool get rtl => web.window.getComputedStyle(view!).direction == 'rtl';
  int? pointer;
  String? pointerKind;
  double origin = 0, start = 0;
  bool thumbDrag = false;
  void Function()? stopRepeat, stopEscape;
  void stopPress() {
    stopRepeat?.call();
    stopRepeat = null;
    stopEscape?.call();
    stopEscape = null;
    pointer = null;
  }

  // Escape mid thumb drag puts the content back where the drag began.
  void cancelOnEscape(ScrollAreaAxis axis, double from) {
    stopEscape?.call();
    final listener = ((web.KeyboardEvent k) {
      if (!isKeyEvent(k)) return;
      if (k.key != 'Escape' || pointer == null) return;
      k.preventDefault();
      k.stopPropagation();
      stopPress();
      c.drag(null);
      c.scrollTo(axis, from);
    }).toJS;
    web.document.addEventListener('keydown', listener, true.toJS);
    stopEscape = () =>
        web.document.removeEventListener('keydown', listener, true.toJS);
  }

  void move(ScrollAreaAxis axis, double offset) {
    final el = view;
    if (el == null) return;
    if (axis == ScrollAreaAxis.x) {
      el.scrollLeft = offset * (rtl ? -1 : 1);
    } else {
      el.scrollTop = offset;
    }
  }

  void animate(ScrollAreaAxis axis, double offset) {
    final el = view;
    if (el == null) return;
    if (web.window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      move(axis, offset);
      return;
    }
    el.scrollTo(
      web.ScrollToOptions(
        left: axis == ScrollAreaAxis.x
            ? offset * (rtl ? -1 : 1)
            : el.scrollLeft,
        top: axis == ScrollAreaAxis.y ? offset : el.scrollTop,
        behavior: 'smooth',
      ),
    );
  }

  void measure({bool scrolled = false}) {
    final el = view;
    if (el == null) return;
    c.measure(
      ScrollAreaMetrics(
        offset: el.scrollLeft * (rtl ? -1 : 1),
        viewport: el.clientWidth.toDouble(),
        content: el.scrollWidth.toDouble(),
      ),
      ScrollAreaMetrics(
        offset: el.scrollTop,
        viewport: el.clientHeight.toDouble(),
        content: el.scrollHeight.toDouble(),
      ),
      scrolled: scrolled,
    );
  }

  void observe() {
    if (!mounted || !kIsWeb) return;
    observer?.disconnect();
    observer = web.ResizeObserver(
      (() {
        if (mounted) measure();
      }).toJS,
    );
    final el = view;
    if (el != null) {
      if (component.viewportTabIndex == null) {
        focusables.watch(el);
      } else {
        focusables.stop();
      }
      observer!.observe(el);
      if (el.firstElementChild case final child?) observer!.observe(child);
      measure();
    }
  }

  void update() => setState(() {});
  void attach() {
    if (rendersOnClient(context)) c.addListener(update);
    if (kIsWeb) c.attach(move, animate: animate);
  }

  @override
  void initState() {
    super.initState();
    attach();
    if (kIsWeb) context.binding.addPostFrameCallback(observe);
  }

  @override
  void didUpdateComponent(SdkScrollArea old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      stopPress();
      old.controller.removeListener(update);
      old.controller.detach(move);
      attach();
    }
    if (kIsWeb) context.binding.addPostFrameCallback(observe);
  }

  @override
  void dispose() {
    stopPress();
    observer?.disconnect();
    focusables.stop();
    c.removeListener(update);
    c.detach(move);
    super.dispose();
  }

  bool corner() =>
      component.horizontal &&
      component.vertical &&
      c.metrics(ScrollAreaAxis.x).overflows &&
      c.metrics(ScrollAreaAxis.y).overflows;
  Map<String, String> get overflow => {
    for (final a in ScrollAreaAxis.values)
      if (c.metrics(a).overflows) 'data-overflow-${a.name}': '',
  };
  Map<String, String> get state => {
    ...overflow,
    for (final a in ScrollAreaAxis.values) ...{
      if (c.metrics(a).before < 1) 'data-at-${a.name}-start': '',
      if (c.metrics(a).after < 1) 'data-at-${a.name}-end': '',
    },
    if (c.atStart) 'data-at-start': '',
    if (c.atEnd) 'data-at-end': '',
    if (c.hovering) 'data-hovering': '',
    if (c.sticking) 'data-sticking': '',
    if (ScrollAreaAxis.values.any(c.scrolling)) 'data-scrolling': '',
  };
  String vars({bool shield = false}) {
    final css = StringBuffer();
    for (final a in ScrollAreaAxis.values) {
      final m = c.metrics(a), axis = a.name;
      css.write(
        '--scroll-area-overflow-$axis-start:${shield ? 'initial' : '${m.before}px'};'
        '--scroll-area-overflow-$axis-end:${shield ? 'initial' : '${m.after}px'};'
        '--scroll-area-progress-$axis:${shield ? 'initial' : m.progress};',
      );
    }
    return css.toString();
  }

  Component bar(ScrollAreaAxis a) {
    final y = a == ScrollAreaAxis.y,
        m = c.metrics(a),
        w = component,
        visible = c.visible(a),
        size = w.thickness,
        cut = corner() ? size : 0.0;
    final length = (m.viewport - cut).clamp(0.0, double.maxFinite),
        t = m.thumb(length);
    double at(web.PointerEvent e) {
      final r = (e.currentTarget as web.Element).getBoundingClientRect();
      return y
          ? e.viewportY - r.top
          : rtl
          ? r.right - e.viewportX
          : e.viewportX - r.left;
    }

    void end(web.Event e) {
      if (pointer != (e as web.PointerEvent).pointerId) return;
      stopPress();
      c.drag(null);
    }

    return div(
      attributes: {
        'aria-hidden': 'true',
        'data-slot': 'scroll-area-scrollbar',
        ...overflow,
        if (c.scrolling(a)) 'data-scrolling': '',
        if (c.hovering) 'data-hovering': '',
        'data-orientation': y ? 'vertical' : 'horizontal',
        if (visible) 'data-visible': '',
        if (c.dragging == a) 'data-dragging': '',
        'style':
            '--scroll-area-thumb-${y ? 'height' : 'width'}:${t.size}px;--scroll-area-thumb-offset:${!y && kIsWeb && view != null && rtl ? -t.offset : t.offset}px;position:absolute;touch-action:none;user-select:none;${y ? 'top:0;bottom:var(--scroll-area-corner-height,0px);inset-inline-end:0;width:${size}px' : 'bottom:0;inset-inline-start:0;inset-inline-end:var(--scroll-area-corner-width,0px);height:${size}px'};${!m.overflows && c.type != ScrollAreaType.always
                ? 'display:none'
                : visible
                ? ''
                : 'opacity:0;pointer-events:none'}',
      },
      events: {
        'pointerdown': (event) {
          final e = event as web.PointerEvent;
          if (e.button != 0 || !m.overflows) return;
          if (pointer != null) {
            // A new press of the same kind ends a drag that missed its
            // release, leaving the content where it went. Another kind, or a
            // second finger, leaves the drag alone.
            if (e.pointerType != pointerKind || !e.isPrimary) return;
            stopPress();
            c.drag(null);
          }
          pointer = e.pointerId;
          pointerKind = e.pointerType;
          origin = at(e);
          start = m.before;
          thumbDrag =
              (e.target as web.Element).closest(
                '[data-slot="scroll-area-thumb"]',
              ) !=
              null;
          try {
            capturePointer((e.currentTarget as web.Element), e.pointerId);
          } catch (_) {
            // Synthetic events do not have a native pointer to capture.
          }
          e.preventDefault();
          c.drag(a);
          if (thumbDrag) cancelOnEscape(a, start);
          if (!thumbDrag) {
            if (e.shiftKey) {
              final before = m.before;
              c.scrollTo(a, m.atPoint(origin, length));
              thumbDrag = true;
              start = m.atPoint(origin, length);
              cancelOnEscape(a, before);
            } else {
              final direction = m.pageDirection(origin, length);
              if (y && direction < 0) c.releaseEnd();
              var target = m.before;
              stopRepeat = repeatWhileHeld(() {
                if (pointer != e.pointerId ||
                    direction == 0 ||
                    m.pageDirection(origin, length, atOffset: target) !=
                        direction) {
                  return false;
                }
                target = (target + direction * m.page).clamp(0, m.maxOffset);
                c.scrollTo(a, target);
                return target > 0 && target < m.maxOffset;
              });
            }
          }
        },
        'pointermove': (event) {
          final e = event as web.PointerEvent;
          if (pointer == e.pointerId && thumbDrag) {
            c.scrollTo(a, c.metrics(a).dragged(start, at(e) - origin, length));
          }
        },
        'pointerup': end,
        'pointercancel': end,
        'lostpointercapture': end,
        'wheel': (event) {
          final e = event as web.WheelEvent;
          if (e.ctrlKey) return;
          final delta = y ? e.deltaY : (e.deltaX != 0 ? e.deltaX : e.deltaY);
          final amount = wheelPixels(delta, e.deltaMode, 16, m.viewport);
          if (amount != 0 &&
              ((amount < 0 && m.before > 0) || (amount > 0 && m.after > 0))) {
            e.preventDefault();
            c.scrollBy(a, amount);
          }
        },
      },
      [
        if (m.overflows)
          div(
            attributes: {
              'data-slot': 'scroll-area-thumb',
              'data-orientation': y ? 'vertical' : 'horizontal',
              if (c.dragging == a) 'data-dragging': '',
              'style':
                  'position:absolute;${y ? 'width:100%;height:${t.size}px;top:${t.offset}px' : 'height:100%;width:${t.size}px;inset-inline-start:${t.offset}px'}',
            },
            [],
          ),
      ],
    );
  }

  @override
  Component build(BuildContext context) {
    final w = component;
    final scrollable = ScrollAreaAxis.values.any(
      (axis) => c.metrics(axis).overflows,
    );
    final tabIndex = focusables.blockedByModal
        ? -1
        : w.viewportTabIndex ??
              (!scrollable
                  ? -1
                  : !focusables.hasTabStop
                  ? 0
                  : null);
    return div(
      id: w.id,
      attributes: {
        'data-slot': 'scroll-area-root',
        ...state,
        'style':
            'position:relative;${vars()}--scroll-area-corner-width:${corner() ? w.thickness : 0}px;--scroll-area-corner-height:${corner() ? w.thickness : 0}px',
      },
      events: {
        'pointerenter': (_) => c.hover(true),
        'pointerleave': (_) => c.hover(false),
      },
      [
        div(
          key: viewport,
          id: '${w.id}-viewport',
          attributes: {
            'data-slot': 'scroll-area-viewport',
            ...state,
            'role': 'region',
            'aria-label': w.label,
            if (tabIndex != null) 'tabindex': tabIndex.toString(),
            'style':
                '${vars()}overflow:auto;${w.vertical || w.horizontal ? 'scrollbar-width:none;' : ''}height:${w.height == null ? '100%' : '${w.height}px'}',
          },
          events: {
            'scroll': (_) => measure(scrolled: true),
            'wheel': (event) {
              final e = event as web.WheelEvent;
              if ((c.mainAxis == ScrollAreaAxis.y ? e.deltaY : e.deltaX) < 0) {
                c.releaseEnd();
              }
            },
            'keydown': (event) {
              // A keydown with no key, like the one autofill sends, isn't a key.
              if (!isKeyEvent(event)) return;
              final e = event as web.KeyboardEvent;
              final editing =
                  (e.target as web.Element).closest(
                    'input,textarea,[contenteditable="true"]',
                  ) !=
                  null;
              if (scrollsTowardStart(e.key, e.shiftKey, editing)) {
                c.releaseEnd();
              }
            },
          },
          [
            div(
              attributes: {
                'data-slot': 'scroll-area-content',
                ...overflow,
                'style':
                    '${vars(shield: true)}${w.horizontal ? 'min-width:fit-content;' : ''}',
              },
              [w.content],
            ),
          ],
        ),
        if (w.vertical) bar(ScrollAreaAxis.y),
        if (w.horizontal) bar(ScrollAreaAxis.x),
        if (corner())
          div(
            attributes: {
              'aria-hidden': 'true',
              'data-slot': 'scroll-area-corner',
              'style':
                  'position:absolute;bottom:0;inset-inline-end:0;width:${w.thickness}px;height:${w.thickness}px',
            },
            [],
          ),
        if (w.endLabel != null && !c.atEnd)
          button(
            type: ButtonType.button,
            attributes: {
              'data-slot': 'scroll-area-scroll-to-end',
              'style': 'position:absolute;bottom:.5rem;inset-inline-end:1rem',
            },
            onClick: () {
              view?.focus();
              c.scrollToEnd();
            },
            [.text(w.endLabel!)],
          ),
      ],
    );
  }
}
