// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'input_event.dart' show isKeyEvent, wheelOnAxis;
import 'client_render.dart';
import 'pointer_position.dart';
import 'drag_session.dart';
import 'sheet_scroll_areas.dart';
import 'sheet_body_drag.dart';
import 'dom_tree.dart' show hasDomProperty;
import 'viewport.dart' show PopupKeyboardViewport;

import 'dart:async';
import 'dart:math' as math;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dialog.dart';
import 'popup_focus_target.dart';

class SdkDrawer<P, R> extends StatefulComponent {
  const SdkDrawer({
    super.key,
    required this.id,
    this.container,
    required this.title,
    this.trigger,
    required this.controller,
    required this.content,
    this.payload,
    this.maxExtent,
    this.driver = DrawerDriver.auto,
    this.description,
    this.triggerShortcut,
    this.pendingAnnouncement = 'Loading',
    this.closeAction,
    this.closeValue,
    this.persistentElements = const [],
    this.resolvePersistentElements,
    this.initialFocusSelector,
    this.finalFocusSelector,
    this.initialFocusTarget,
    this.focusPanelOnOpen = false,
    this.returnFocus = true,
    this.finalFocusTarget,
    this.keepMounted = false,
    this.themeColor = false,
    this.preventEdgeSwipe = false,

    this.onOpenChangeComplete,
    this.handleLabel = 'Resize drawer',
    this.closeLabel = 'Close',
    this.defaultParts = true,
    this.handle = true,
    this.observe = true,
    this.describedBy,
    this.attributes = const {},
  });

  /// Renders the title, description and close button. Typed hosts author them.
  final bool defaultParts;

  /// Renders the draggable resize handle.
  final bool handle;

  /// Registers with the observation scope. Typed hosts register themselves.
  final bool observe;

  /// Overrides the ids that describe the panel.
  final String? describedBy;

  /// Extra attributes for the panel.
  final Map<String, String> attributes;
  final String? container;
  final String id, title, handleLabel, closeLabel;

  /// The label of a built-in trigger. Without it, triggers are authored.
  final String? trigger;
  final P? payload;
  final String? description, triggerShortcut;
  final String pendingAnnouncement;
  final FutureOr<void> Function()? closeAction;
  final R? closeValue;
  final List<String> persistentElements;
  final Iterable<web.Element> Function()? resolvePersistentElements;
  final String? initialFocusSelector, finalFocusSelector;
  final PopupFocusTarget? initialFocusTarget, finalFocusTarget;
  final bool focusPanelOnOpen;

  /// Whether the SDK restores focus after dismissal or removal.
  final bool returnFocus;
  final bool keepMounted, themeColor, preventEdgeSwipe;
  final DrawerDriver driver;
  final double? maxExtent;
  final void Function(bool)? onOpenChangeComplete;
  final DrawerController<P, R> controller;
  final Component Function(P?) content;
  @override
  State<SdkDrawer<P, R>> createState() => _Drawer<P, R>();
}

class _Drawer<P, R> extends State<SdkDrawer<P, R>> {
  DrawerController<P, R> get c => component.controller;
  final tint = _ThemeColor();
  late final keyboard = PopupKeyboardViewport(
    measure,
    sheet: () => c.isOpen
        ? web.document.getElementById(
            scrollSnap ? '${component.id}-surface' : component.id,
          )
        : null,
    moving: () => c.dragging,
    animationHost: () => web.document.getElementById(component.id),
  );
  late final edgeTouch = ((web.TouchEvent e) {
    if (!c.isOpen || !component.preventEdgeSwipe || !e.cancelable) return;
    final touch = e.touches.item(0);
    if (touch == null ||
        (touch.clientX > 24 && touch.clientX < web.window.innerWidth - 24)) {
      return;
    }
    final host = web.document.getElementById(component.id);
    if (host?.contains(e.target as web.Node?) == true) e.preventDefault();
  }).toJS;
  DrawerHandleDrag? handleDrag;
  web.HTMLElement? captured;
  int? capturedPointer;
  late final DomDragSession handleSession = DomDragSession(
    thresholded: true,
    move: (event) {
      final handle = handleDrag;
      if (handle == null) return false;
      for (final sample in event.coalescedSamples) {
        handle.addVelocitySample(
          sample.viewportX,
          sample.viewportY,
          sample.timeStamp,
        );
      }
      return handle.move(event.viewportX, event.viewportY, event.timeStamp);
    },
    end: (cancelled) {
      final source = handleSession.endEvent;
      final target = captured, id = capturedPointer;
      captured = null;
      capturedPointer = null;
      if (target != null && id != null && target.hasPointerCapture(id)) {
        target.releasePointerCapture(id);
      }
      final handle = handleDrag;
      handleDrag = null;
      handle?.finish(time: source?.timeStamp ?? 0, cancelled: cancelled);
    },
  );

  SheetBodyDrag? bodyDrag;
  void syncBodyDrag() {
    if (!mounted) return;
    final sheet = c.isOpen && !scrollSnap
        ? web.document.getElementById(component.id) as web.HTMLElement?
        : null;
    if (bodyDrag?.sheet == sheet &&
        (sheet == null || bodyDrag?.controller == c)) {
      return;
    }
    final previous = bodyDrag;
    bodyDrag = null;
    previous?.dispose();
    if (sheet != null) bodyDrag = SheetBodyDrag(sheet, c);
  }

  web.ResizeObserver? observer;
  final observed = <web.Element>{};
  bool get scrollSnap =>
      c.side == DrawerSide.bottom &&
      (component.driver == DrawerDriver.scrollSnap ||
          component.driver == DrawerDriver.auto &&
              c.modalAbove == null &&
              c.expandOnScroll &&
              kIsWeb &&
              web.window
                  .matchMedia('(hover: none) and (pointer: coarse)')
                  .matches);
  void measureBody() {
    if (!mounted ||
        !kIsWeb ||
        !c.isOpen ||
        !c.points.any((p) => p.unit == DrawerSnapUnit.content)) {
      return;
    }
    final frame = web.document.getElementById(
      scrollSnap ? '${component.id}-surface' : component.id,
    ) as web.HTMLElement?;
    if (frame == null || frame.offsetWidth == 0) return;
    final children = frame.children,
        parts = <web.HTMLElement>{
          for (var i = 0; i < children.length; i++)
            children.item(i) as web.HTMLElement,
        };
    double px(String value) => double.tryParse(value.replaceAll('px', '')) ?? 0;
    final style = web.window.getComputedStyle(frame);
    final height =
        parts.fold(0.0, (sum, el) {
          final css = web.window.getComputedStyle(el);
          return sum +
              el.offsetHeight +
              px(css.marginTop) +
              px(css.marginBottom);
        }) +
        px(style.paddingTop) +
        px(style.paddingBottom) +
        px(style.borderTopWidth) +
        px(style.borderBottomWidth);
    // Content that transitions its own size already animates the change, and
    // a slide toward each frame's size would trail it.
    final size = c.vertical
        ? RegExp('height|block-size')
        : RegExp('width|inline-size');
    final follow = frame
        .getAnimations(web.GetAnimationsOptions(subtree: true))
        .toDart
        .any(
          (a) =>
              a.isA<web.CSSTransition>() &&
              (a.effect as web.KeyframeEffect?)?.target != frame &&
              size.hasMatch((a as web.CSSTransition).transitionProperty),
        );
    if (c.vertical) {
      c.measureContent(height, follow: follow);
    } else {
      // Stretched block children inherit the current snap's width. Measure the
      // intrinsic border box and restore the active snap before the next paint.
      final width = frame.style.width;
      try {
        frame.style.width = 'max-content';
        c.measureContent(frame.getBoundingClientRect().width, follow: follow);
      } finally {
        frame.style.width = width;
      }
    }
    observer ??= web.ResizeObserver((() => measureBody()).toJS);
    for (final old in observed.difference(parts)) {
      observer!.unobserve(old);
    }
    for (final part in parts.difference(
      observed.whereType<web.HTMLElement>().toSet(),
    )) {
      observer!.observe(part);
    }
    observed
      ..clear()
      ..addAll(parts);
  }

  late final resize = ((web.Event _) => measure()).toJS;
  void measure() {
    if (!mounted) return;
    final screen =
        (c.vertical
                ? web.window.innerHeight - keyboard.inset
                : web.window.innerWidth)
            .toDouble();
    final font = web.window
        .getComputedStyle(web.document.documentElement!)
        .fontSize;
    c.measure(
      screen,
      math.min(screen, component.maxExtent ?? screen),
      rootFont: double.tryParse(font.replaceAll('px', '')) ?? 16,
    );
  }

  bool get rtl =>
      web.window
          .getComputedStyle(web.document.getElementById(component.id)!)
          .direction ==
      'rtl';
  void update() {
    if (kIsWeb) syncTint();
    setState(() {});
  }

  bool guardingEdges = false;
  void syncTint() {
    if (!mounted || !kIsWeb) return;
    final guard = component.preventEdgeSwipe && c.isOpen;
    if (guard != guardingEdges) {
      guardingEdges = guard;
      if (guard) {
        web.document.addEventListener(
          'touchstart',
          edgeTouch,
          web.AddEventListenerOptions(passive: false),
        );
      } else {
        web.document.removeEventListener('touchstart', edgeTouch);
      }
    }
    if (!component.themeColor || !c.isOpen) {
      tint.release();
    } else if (!c.dragging) {
      tint.write(c.outlet.dim * c.physics.dim);
    }
  }

  void Function()? stopStack;
  // A drawer opened inside this one moves this one's --drawer-stack.
  void listenStack() {
    stopStack?.call();
    stopStack = rendersOnClient(context)
        ? c.listenStack(() {
            if (mounted) setState(() {});
          })
        : null;
  }

  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) c.addListener(update);
    listenStack();
    if (kIsWeb) {
      syncTint();
      web.window.addEventListener('resize', resize);
      context.binding.addPostFrameCallback(measure);
    }
  }

  @override
  void didUpdateComponent(SdkDrawer<P, R> old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      handleSession.cancel();
      if (rendersOnClient(context)) c.addListener(update);
      listenStack();
    }
    if (kIsWeb) {
      syncTint();
      context.binding.addPostFrameCallback(measure);
    }
  }

  @override
  void dispose() {
    c.removeListener(update);
    stopStack?.call();
    if (kIsWeb) handleSession.dispose();
    bodyDrag?.dispose();
    keyboard.dispose();
    tint.release();
    if (kIsWeb) web.document.removeEventListener('touchstart', edgeTouch);
    observer?.disconnect();
    if (kIsWeb) web.window.removeEventListener('resize', resize);
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    if (kIsWeb) {
      keyboard.update(c.isOpen || component.keepMounted);
      context.binding.addPostFrameCallback(() {
        measure();
        measureBody();
        syncBodyDrag();
      });
    }
    final edge = switch (c.side) {
      DrawerSide.start || DrawerSide.inlineStart => 'inset-inline-start',
      DrawerSide.end || DrawerSide.inlineEnd => 'inset-inline-end',
      _ => c.side.name,
    };
    final dimension = c.vertical ? 'height' : 'width',
        cross = c.vertical ? 'width' : 'height';
    final edgeInset = c.side == DrawerSide.bottom
        ? 'var(--keyboard-inset,0px)'
        : '0';
    final motion = c.motion;
    final transition =
        motion != null &&
            motion.to == c.extent &&
            !c.dragging &&
            kIsWeb &&
            !web.window.matchMedia('(prefers-reduced-motion: reduce)').matches
        ? 'transition:$dimension ${motion.duration.inMilliseconds}ms ${motion.cssEasing};'
        : '';
    return SdkDialog<P, R>(
      id: component.id,
      container: component.container,
      title: component.title,
      description: component.description,
      triggerShortcut: component.triggerShortcut,
      pendingAnnouncement: component.pendingAnnouncement,
      closeAction: component.closeAction,
      closeValue: component.closeValue,
      persistentElements: component.persistentElements,
      resolvePersistentElements: component.resolvePersistentElements,
      initialFocusSelector: component.initialFocusSelector,
      finalFocusSelector: component.finalFocusSelector,
      initialFocusTarget: component.initialFocusTarget,
      focusPanelOnOpen: component.focusPanelOnOpen,
      returnFocus: component.returnFocus,
      finalFocusTarget: component.finalFocusTarget,
      keepMounted: component.keepMounted,

      trigger: component.trigger,
      defaultParts: component.defaultParts,
      observe: component.observe,
      describedBy: component.describedBy,
      controller: c,
      modal: c.isModal,
      payload: component.payload,
      closeLabel: component.closeLabel,
      onOpenChangeComplete: component.onOpenChangeComplete,
      panelBuilder: scrollSnap
          ? (children) => [
              _ScrollSheet(id: component.id, controller: c, children: children),
            ]
          : null,
      dialogAttributes: {
        ...component.attributes,
        'data-driver': scrollSnap ? 'scroll-snap' : 'pointer',
        'data-slot': 'drawer-content',
        'data-side': c.side.attribute,
        if (c.dragging) 'data-dragging': '',
        if (bodyDrag?.selectionLocked == true) 'data-sheet-pointer-drag': '',
        // Upstream's sheet variables: this drawer's own progress, dim and
        // expansion, and how far drawers opened inside it cover it.
        'style':
            '${scrollSnap ? 'position:fixed;inset:0 0 var(--keyboard-inset,0px);width:100%;height:auto;max-width:none;max-height:none;overflow:hidden;background:transparent;margin:0;padding:0;border:0;pointer-events:none' : '${transition}position:fixed;margin:0;inset:auto;$edge:$edgeInset;${c.vertical ? 'inset-inline-start' : 'top'}:0;box-sizing:border-box;$dimension:${c.extent}px;$cross:100%;max-width:100%;max-height:calc(100% - var(--keyboard-inset,0px));overflow:auto'};'
            '--drawer-progress:${c.outlet.progress};--drawer-dim:${c.outlet.dim};--drawer-expand:${c.outlet.expand};--drawer-stack:${c.stackProgress}',
      },
      content: (p) => div(
        events: {
          'wheel': (event) {
            final e = event as web.WheelEvent;
            if (!scrollSnap &&
                !e.ctrlKey &&
                c.expandFromScroll(c.vertical ? e.deltaY : e.deltaX)) {
              e.preventDefault();
            }
          },
        },
        [
          if (component.handle)
            button(
              type: ButtonType.button,
              attributes: {
                'data-slot': 'drawer-handle',
                'aria-controls': component.id,
                'style': scrollSnap
                    ? 'touch-action:pan-y'
                    : 'touch-action:none',
              },
              events: {
                'keydown': (event) {
                  // A keydown with no key, like the one autofill sends, isn't a key.
                  if (!isKeyEvent(event)) return;
                  final e = event as web.KeyboardEvent;
                  if (c.key(e.key, rtl: rtl)) e.preventDefault();
                },
                'pointerdown': (event) {
                  if (scrollSnap) return;
                  final e = event as web.PointerEvent;
                  handleSession.start(e, () {
                    final bounds = c.motion == null
                        ? null
                        : (e.currentTarget as web.Element)
                              .closest('[data-slot="drawer-content"]')
                              ?.getBoundingClientRect();
                    handleDrag = c.beginHandleDrag(
                      e.viewportX,
                      e.viewportY,
                      e.timeStamp,
                      visibleExtent: c.vertical
                          ? bounds?.height
                          : bounds?.width,
                      mouse: e.pointerType == 'mouse',
                      rtl: rtl,
                    );
                    if (handleDrag == null) return false;
                    final element = e.currentTarget as web.HTMLElement;
                    if (e.isTrusted) {
                      try {
                        capturePointer(element, e.pointerId);
                        captured = element;
                        capturedPointer = e.pointerId;
                      } catch (_) {
                        // The document continues to follow an uncaptured pointer.
                      }
                    }
                    return true;
                  });
                },
              },
              onClick: () =>
                  c.step(1, cycle: true, reason: DrawerSnapReason.handle),
              [.text(component.handleLabel)],
            ),
          component.content(p),
        ],
      ),
    );
  }
}

/// Styles the application shell or another element alongside a drawer.
class SdkDrawerOutlet extends StatefulComponent {
  const SdkDrawerOutlet({
    super.key,
    required this.controller,
    required this.child,
    this.keyframes = const {},
  });
  final DrawerController controller;
  final Component child;
  final Map<String, List<Object>> keyframes;
  @override
  State<SdkDrawerOutlet> createState() => _DrawerOutlet();
}

class _DrawerOutlet extends State<SdkDrawerOutlet> {
  final node = GlobalNodeKey<web.HTMLElement>();
  web.Animation? animation;
  int? frame;
  SpringMotion? motion;
  void seek(double extent) {
    final el = node.currentNode;
    if (el == null) return;
    final state = component.controller.outletAt(extent);
    el.style.setProperty('--drawer-progress', '${state.progress}');
    el.style.setProperty('--drawer-dim', '${state.dim}');
    el.style.setProperty('--drawer-expand', '${state.expand}');
    if (!state.open) {
      animation?.cancel();
      animation = null;
      return;
    }
    if (component.keyframes.isEmpty) return;
    animation ??= el.animate(
      component.keyframes.jsify() as JSObject,
      {'duration': 1000, 'fill': 'both'}.jsify()!,
    )..pause();
    animation!.currentTime = (1000 * state.expand).toJS;
  }

  void changed() {
    setState(() {});
    if (!kIsWeb) return;
    final c = component.controller, next = candidateMotion;
    if (next != null && next == motion) {
      if (frame == null) seek(c.extent);
      return;
    }
    stopFrame();
    motion = next;
    if (next == null ||
        web.window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      seek(c.extent);
      return;
    }
    double? start;
    void tick(double timestamp) {
      if (!mounted || motion != next) return;
      final elapsed = timestamp - (start ??= timestamp);
      if (elapsed >= next.duration.inMilliseconds) {
        frame = null;
        seek(c.extent);
        return;
      }
      seek(next.position(elapsed));
      frame = web.window.requestAnimationFrame(tick.toJS);
    }

    frame = web.window.requestAnimationFrame(tick.toJS);
  }

  SpringMotion? get candidateMotion =>
      component.controller.isOpen && !component.controller.dragging
      ? component.controller.motion
      : null;
  void stopFrame() {
    if (frame case final id?) web.window.cancelAnimationFrame(id);
    frame = null;
  }

  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) component.controller.addListener(changed);
    if (kIsWeb) {
      context.binding.addPostFrameCallback(() {
        if (mounted) seek(component.controller.extent);
      });
    }
  }

  @override
  void didUpdateComponent(SdkDrawerOutlet old) {
    super.didUpdateComponent(old);
    if (old.controller != component.controller) {
      old.controller.removeListener(changed);
      if (rendersOnClient(context)) component.controller.addListener(changed);
    }
    if (old.controller != component.controller ||
        old.keyframes != component.keyframes) {
      stopFrame();
      animation?.cancel();
      animation = null;
      if (kIsWeb) {
        context.binding.addPostFrameCallback(() {
          if (mounted) seek(component.controller.extent);
        });
      }
    }
  }

  @override
  void dispose() {
    component.controller.removeListener(changed);
    stopFrame();
    animation?.cancel();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final state = component.controller.outlet;
    return div(
      key: node,
      attributes: {
        'data-slot': 'drawer-outlet',
        if (state.open) 'data-open': '' else 'data-closed': '',
        'style':
            '--drawer-progress:${state.progress};--drawer-dim:${state.dim};--drawer-expand:${state.expand}',
      },
      [component.child],
    );
  }
}

/// Compose the shades of nested drawers from the page's original colors.
class _ThemeColor {
  static final _shades = <_ThemeColor, double>{};
  static final _originals = <web.HTMLMetaElement, (String, List<double?>)>{};
  void write(double shade) {
    shade = (shade * 100).round() / 100;
    if (_shades[this] == shade) return;
    if (_shades.isEmpty) {
      final metas = web.document.querySelectorAll('meta[name="theme-color"]');
      for (var i = 0; i < metas.length; i++) {
        final meta = metas.item(i)! as web.HTMLMetaElement;
        final color = SdkColor.parse(meta.content);
        if (color != null) {
          _originals[meta] = (
            meta.content,
            color.toGamut().convert(SdkColorSpace.srgb).coords,
          );
        }
      }
    }
    _shades[this] = shade;
    _apply();
  }

  void release() {
    if (_shades.remove(this) == null) return;
    _apply();
    if (_shades.isEmpty) _originals.clear();
  }

  static void _apply() {
    final light = _shades.values.fold(1.0, (a, b) => a * (1 - b));
    for (final item in _originals.entries) {
      final (original, channels) = item.value;
      item.key.content = light == 1
          ? original
          : 'rgb(${channels.map((c) => ((c ?? 0) * light * 255).round()).join(" ")})';
    }
  }
}

class _ScrollSheet extends StatefulComponent {
  const _ScrollSheet({
    required this.id,
    required this.controller,
    required this.children,
  });
  final String id;
  final DrawerController controller;
  final List<Component> children;
  @override
  State<_ScrollSheet> createState() => _ScrollSheetState();
}

class _ScrollSheetState extends State<_ScrollSheet> {
  final key = GlobalNodeKey<web.HTMLElement>();
  final surface = GlobalNodeKey<web.HTMLElement>();
  final scrollAreas = SheetScrollAreas();
  Timer? idle, gestureIdle;
  bool gesture = false, scrolledByGesture = false;
  DrawerController get c => component.controller;

  // Room past the largest snap point, and below the smallest of a sheet that
  // can't be dismissed, so browsers without a native bounce still give.
  static const overscrollRoom = 24.0;

  /// The extent shown where the scroll starts.
  double get extentAtTop =>
      c.dismissible ? 0 : c.resolve(c.ordered.first) - overscrollRoom;
  bool moving = false, touching = false, restMissed = false;
  bool supportsScrollEnd = false;
  int? settleFrame;
  double? alignedSnap;

  void touchStart() {
    stopAlignment();
    touching = true;
    restMissed = false;
    idle?.cancel();
    gestureIdle?.cancel();
  }

  void markGesture() {
    stopAlignment();
    gesture = true;
    gestureIdle?.cancel();
    if (!touching) {
      gestureIdle = Timer(const Duration(milliseconds: 120), () {
        gesture = false;
      });
    }
  }

  void touchEnd(web.TouchEvent event) {
    if (!touching || event.touches.length != 0) return;
    touching = false;
    if (gesture) markGesture();
    final host = key.currentNode;
    // A finger that pulled the sheet below its smallest snap point asked to
    // dismiss it.
    if (!c.dismissible &&
        host != null &&
        extentAtTop + host.scrollTop < c.resolve(c.ordered.first) - 2) {
      c.close(reason: PopupReason.swipe);
    }
    if (moving && (restMissed || !supportsScrollEnd)) waitForRest();
    restMissed = false;
  }

  void waitForRest() {
    idle?.cancel();
    idle = Timer(const Duration(milliseconds: 120), settle);
  }

  // Browsers round some scroll positions to device pixels.
  bool near(double a, double b) => (a - b).abs() < 1;
  void stopAlignment() {
    if (settleFrame case final frame?) {
      web.window.cancelAnimationFrame(frame);
      settleFrame = null;
      key.currentNode?.style.removeProperty('scroll-snap-type');
    }
  }

  void align({bool animate = true}) {
    if (!mounted || !c.isOpen || moving) return;
    final host = key.currentNode;
    if (host == null) return;
    final desired = c.resolve(c.snap) - extentAtTop;
    final previous = alignedSnap;
    if (settleFrame != null && previous == desired) return;
    alignedSnap = desired;
    stopAlignment();
    final from = host.scrollTop;
    if (near(from, desired)) return;
    final reduced = web.window.matchMedia('(prefers-reduced-motion: reduce)');
    if (!animate ||
        previous == null ||
        previous == desired ||
        !reduced.matches) {
      host.scrollTop = desired;
      return;
    }
    // Keep snap enabled for native gestures. Temporarily suspend it while
    // following the short reduced-motion settle between two open stops.
    host.style.setProperty('scroll-snap-type', 'none');
    double? start;
    void tick(double timestamp) {
      if (!mounted || !c.isOpen || key.currentNode != host) {
        stopAlignment();
        return;
      }
      final elapsed = timestamp - (start ??= timestamp);
      final t = (elapsed / 200).clamp(0, 1);
      final inverse = 1 - t;
      host.scrollTop =
          from + (desired - from) * (1 - inverse * inverse * inverse);
      if (t == 1) {
        stopAlignment();
      } else {
        settleFrame = web.window.requestAnimationFrame(tick.toJS);
      }
    }

    settleFrame = web.window.requestAnimationFrame(tick.toJS);
  }

  void scroll() {
    final host = key.currentNode;
    if (!c.isOpen || host == null || settleFrame != null) return;
    final extent = extentAtTop + host.scrollTop;
    if (!moving) {
      if (near(c.extent, extent)) return;
      moving = true;
    }
    scrolledByGesture |= touching || gesture;
    c.trackScrollExtent(extent);
    idle?.cancel();
    if (!supportsScrollEnd && !touching) waitForRest();
  }

  void settle() {
    if (!moving) return;
    if (touching) {
      restMissed = true;
      return;
    }
    idle?.cancel();
    moving = false;
    final extent = extentAtTop + (key.currentNode?.scrollTop ?? 0);
    final first = c.resolve(c.ordered.first);
    final rejected = !scrolledByGesture && extent < first - 1;
    if (rejected) {
      c.cancelScrollTracking();
    } else {
      c.settleScrollExtent(extent);
    }
    scrolledByGesture = false;
    gesture = false;
    gestureIdle?.cancel();
    align(animate: !rejected);
  }

  @override
  void didUpdateComponent(_ScrollSheet old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      stopAlignment();
      alignedSnap = null;
      idle?.cancel();
      touching = moving = restMissed = false;
      gestureIdle?.cancel();
      gesture = scrolledByGesture = false;
      old.controller.cancelScrollTracking();
    }
  }

  @override
  void dispose() {
    stopAlignment();
    idle?.cancel();
    gestureIdle?.cancel();
    c.cancelScrollTracking();
    scrollAreas.dispose();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final largest = c.resolve(c.ordered.last);
    if (kIsWeb) {
      context.binding.addPostFrameCallback(() {
        if (!mounted) return;
        final host = key.currentNode;
        if (host != null) {
          supportsScrollEnd = hasDomProperty(host, 'onscrollend');
        }
        if (!c.isOpen) {
          stopAlignment();
          alignedSnap = null;
          idle?.cancel();
          gestureIdle?.cancel();
          gesture = scrolledByGesture = false;
          touching = moving = restMissed = false;
          c.cancelScrollTracking();
        }
        scrollAreas.bind(
          c.isOpen ? surface.currentNode : null,
          expanded: near(c.extent, largest),
        );
        align();
      });
    }
    final max = largest - extentAtTop + overscrollRoom;
    return div(
      key: key,
      attributes: {
        'data-slot': 'drawer-viewport',
        'style':
            'position:absolute;inset:0;overflow-y:scroll;overflow-x:hidden;scroll-snap-type:y mandatory;overscroll-behavior:contain;scrollbar-width:none;pointer-events:${c.isModal ? "auto" : "none"}',
      },
      events: {
        'touchstart': (_) => touchStart(),
        'touchmove': (_) => markGesture(),
        'wheel': (event) {
          if (wheelOnAxis(event as web.WheelEvent, vertical: true)) {
            markGesture();
          }
        },
        'touchend': (e) => touchEnd(e as web.TouchEvent),
        'touchcancel': (e) => touchEnd(e as web.TouchEvent),
        'scroll': (_) => scroll(),
        'scrollend': (_) => settle(),
        'click': (e) {
          if (e.target == e.currentTarget && c.isModal) {
            c.close(reason: PopupReason.outsidePress);
          }
        },
      },
      [
        div(
          attributes: {
            'aria-hidden': 'true',
            'style': 'height:calc(100% + ${max}px);pointer-events:none',
          },
          [],
        ),
        for (final stop in {
          if (c.dismissible) 0.0,
          ...c.ordered.map(c.resolve),
        })
          div(
            attributes: {
              'aria-hidden': 'true',
              'style':
                  'position:absolute;top:${stop - extentAtTop}px;height:1px;width:1px;scroll-snap-align:start;pointer-events:none',
            },
            [],
          ),
        div(
          key: surface,
          id: '${component.id}-surface',
          attributes: {
            'data-slot': 'drawer-surface',
            'style':
                'position:absolute;top:calc(100% - ${extentAtTop}px);width:100%;height:${largest}px;box-sizing:border-box;pointer-events:auto;background:Canvas;color:CanvasText;overscroll-behavior:auto;overflow-y:${near(c.extent, largest) ? "auto" : "hidden"}',
          },
          component.children,
        ),
      ],
    );
  }
}
