import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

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
  web.MutationObserver? focusObserver;
  web.HTMLElement? focusableChild;
  static const focusables =
      'a[href],button,input:not([type=hidden]),select,textarea,iframe,summary,'
      '[contenteditable]:not([contenteditable=false]),[tabindex]';

  bool takesFocus(web.HTMLElement node, web.HTMLElement root) {
    final inert = node.closest('[inert]');
    return node.tabIndex >= 0 &&
        !node.matches(':disabled') &&
        (inert == root || !root.contains(inert));
  }

  web.HTMLElement? findFocusable(web.Element subtree, web.HTMLElement root) {
    if (subtree != root &&
        subtree.isA<web.HTMLElement>() &&
        subtree.matches(focusables) &&
        takesFocus(subtree as web.HTMLElement, root)) {
      return subtree;
    }
    final nodes = subtree.querySelectorAll(focusables);
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes.item(i);
      if (node != null &&
          node.isA<web.HTMLElement>() &&
          takesFocus(node as web.HTMLElement, root))
        return node;
    }
    return null;
  }

  void updateFocusable(web.HTMLElement? next) {
    final changed = (next == null) != (focusableChild == null);
    focusableChild = next;
    if (changed) setState(() {});
  }

  void watchFocus(web.HTMLElement root) {
    updateFocusable(findFocusable(root, root));
    focusObserver =
        web.MutationObserver(
          ((JSArray<web.MutationRecord> records) {
            if (!mounted) return;
            final child = focusableChild;
            if (child != null) {
              if (!root.contains(child) ||
                  !child.matches(focusables) ||
                  !takesFocus(child, root)) {
                updateFocusable(findFocusable(root, root));
              }
              return;
            }
            // Check just the new subtrees while streaming content into an empty log.
            for (final record in records.toDart) {
              if (record.type == 'attributes' &&
                  record.target != root &&
                  root.contains(record.target)) {
                final next = findFocusable(record.target as web.Element, root);
                if (next != null) {
                  updateFocusable(next);
                  return;
                }
              }
              for (var i = 0; i < record.addedNodes.length; i++) {
                final node = record.addedNodes.item(i);
                if (node == null ||
                    !node.isA<web.Element>() ||
                    !root.contains(node))
                  continue;
                final next = findFocusable(node as web.Element, root);
                if (next != null) {
                  updateFocusable(next);
                  return;
                }
              }
            }
          }).toJS,
        )..observe(
          root,
          web.MutationObserverInit(
            subtree: true,
            childList: true,
            attributes: true,
            attributeFilter: [
              'tabindex',
              'disabled',
              'href',
              'contenteditable',
              'inert',
              'type',
            ].map((attr) => attr.toJS).toList().toJS,
          ),
        );
  }

  bool get rtl => web.window.getComputedStyle(view!).direction == 'rtl';
  int? pointer;
  double origin = 0, start = 0;
  bool thumbDrag = false;
  Timer? repeat;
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
    focusObserver?.disconnect();
    observer = web.ResizeObserver(
      (() {
        if (mounted) measure();
      }).toJS,
    );
    final el = view;
    if (el != null) {
      if (component.viewportTabIndex == null) watchFocus(el);
      observer!.observe(el);
      if (el.firstElementChild case final child?) observer!.observe(child);
      measure();
    }
  }

  void update() => setState(() {});
  void attach() {
    c.addListener(update);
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
      old.controller.removeListener(update);
      old.controller.detach(move);
      attach();
    }
    if (kIsWeb) context.binding.addPostFrameCallback(observe);
  }

  @override
  void dispose() {
    repeat?.cancel();
    observer?.disconnect();
    focusObserver?.disconnect();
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
          ? e.clientY - r.top
          : rtl
          ? r.right - e.clientX
          : e.clientX - r.left;
    }

    void end(web.Event e) {
      if (pointer != (e as web.PointerEvent).pointerId) return;
      repeat?.cancel();
      pointer = null;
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
            '--scroll-area-thumb-${y ? 'height' : 'width'}:${t.size}px;--scroll-area-thumb-offset:${!y && kIsWeb && view != null && rtl ? -t.offset : t.offset}px;position:absolute;touch-action:none;user-select:none;${y ? 'top:0;bottom:${cut}px;inset-inline-end:0;width:${size}px' : 'bottom:0;inset-inline-start:0;inset-inline-end:${cut}px;height:${size}px'};${visible ? '' : 'opacity:0;pointer-events:none'}',
      },
      events: {
        'pointerdown': (event) {
          final e = event as web.PointerEvent;
          if (pointer != null || e.button != 0 || !m.overflows) return;
          pointer = e.pointerId;
          origin = at(e);
          start = m.before;
          thumbDrag =
              (e.target as web.Element).closest(
                '[data-slot="scroll-area-thumb"]',
              ) !=
              null;
          (e.currentTarget as web.Element).setPointerCapture(e.pointerId);
          e.preventDefault();
          c.drag(a);
          if (!thumbDrag) {
            if (e.shiftKey) {
              c.scrollTo(a, m.atPoint(origin, length));
              thumbDrag = true;
              start = m.atPoint(origin, length);
            } else {
              void page() {
                c.scrollTo(a, c.metrics(a).pageAt(origin, length));
              }

              page();
              repeat = Timer(const Duration(milliseconds: 400), () {
                page();
                repeat = Timer.periodic(
                  const Duration(milliseconds: 75),
                  (_) => page(),
                );
              });
            }
          }
        },
        'pointermove': (event) {
          final e = event as web.PointerEvent;
          if (pointer == e.pointerId && thumbDrag)
            c.scrollTo(a, c.metrics(a).dragged(start, at(e) - origin, length));
        },
        'pointerup': end,
        'pointercancel': end,
        'lostpointercapture': end,
        'wheel': (event) {
          final e = event as web.WheelEvent;
          if (e.ctrlKey) return;
          final delta = y ? e.deltaY : (e.deltaX != 0 ? e.deltaX : e.deltaY);
          final amount =
              delta *
              (e.deltaMode == 1
                  ? 16
                  : e.deltaMode == 2
                  ? m.viewport
                  : 1);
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
    final tabIndex =
        w.viewportTabIndex ??
        (!scrollable
            ? -1
            : focusableChild == null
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
              if ((c.mainAxis == ScrollAreaAxis.y ? e.deltaY : e.deltaX) < 0)
                c.releaseEnd();
            },
            'keydown': (event) {
              final e = event as web.KeyboardEvent;
              if ((e.target as web.Element).closest(
                        'input,textarea,[contenteditable="true"]',
                      ) ==
                      null &&
                  (['ArrowUp', 'PageUp', 'Home'].contains(e.key) ||
                      e.key == ' ' && e.shiftKey))
                c.releaseEnd();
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
