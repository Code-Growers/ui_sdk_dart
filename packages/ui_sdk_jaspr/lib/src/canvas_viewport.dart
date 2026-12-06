import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';
import 'pointer_position.dart';
import 'drag_session.dart';

import 'dart:math' as math;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// A clipped surface with one transformed world. Size the surface with CSS
/// and position children in canvas units.
class SdkCanvasViewport extends StatefulComponent {
  const SdkCanvasViewport({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    required this.child,
    this.zoomMessage,
    this.findable = false,
  });
  final String id, label;
  final CanvasViewportController controller;
  final Component child;

  /// Converts native focus, fragment and find-in-page scrolls into canvas pans.
  final bool findable;
  final String Function(double zoom)? zoomMessage;

  @override
  State<SdkCanvasViewport> createState() => _CanvasState();
}

class _CanvasState extends State<SdkCanvasViewport> {
  final surface = GlobalNodeKey<web.HTMLElement>();
  final world = GlobalNodeKey<web.HTMLElement>();
  final status = GlobalNodeKey<web.HTMLElement>();
  final spacer = GlobalNodeKey<web.HTMLElement>();
  CanvasViewportController get c => component.controller;
  late CanvasViewportGesture gesture;
  void Function()? unbind;
  bool spaceHeld = false;
  web.HTMLElement? attached;
  final clickGuard = DragClickGuard();

  static const _rest = 100000.0;
  double restX = 0, restY = 0;
  bool focusing = false;
  int? focusFrame, settleFrame;
  web.ResizeObserver? resize;

  void settle() {
    final el = attached;
    if (el == null || !mounted || !component.findable) return;
    // Put back a spacer something else took out, like a script replacing the
    // surface's children, so there's room to rest in again.
    if (spacer.currentNode case final gap? when !gap.isConnected) {
      final before = status.currentNode;
      el.insertBefore(
        gap,
        before != null && before.parentNode == el ? before : null,
      );
    }
    el.scrollLeft = el.matches(':dir(rtl)') ? -_rest : _rest;
    el.scrollTop = _rest;
    restX = el.scrollLeft;
    restY = el.scrollTop;
    paint();
  }

  void syncFindable() {
    final el = attached;
    if (!mounted || el == null) return;
    resize?.disconnect();
    if (component.findable) {
      settle();
      (resize ??= web.ResizeObserver((() => settle()).toJS)).observe(el);
    } else {
      el.scrollLeft = restX = 0;
      el.scrollTop = restY = 0;
      paint();
    }
  }

  void nativeFocus() {
    focusing = true;
    if (focusFrame case final id?) web.window.cancelAnimationFrame(id);
    focusFrame = web.window.requestAnimationFrame(
      ((num _) {
        focusing = false;
        focusFrame = null;
      }).toJS,
    );
  }

  void nativeScroll() {
    final el = attached;
    if (el == null || !component.findable) return;
    // Without the spacer, or back at the origin, like after the pane was
    // hidden, the rest was lost: no pan, only a rest again.
    if (spacer.currentNode?.isConnected == false ||
        el.scrollLeft == 0 && el.scrollTop == 0) {
      settle();
      return;
    }
    final dx = el.scrollLeft - restX, dy = el.scrollTop - restY;
    if (dx == 0 && dy == 0) return;
    settle();
    c.panBy(
      -dx,
      -dy,
      reason: focusing ? ViewportReason.focusIn : ViewportReason.findInPage,
    );
    if (settleFrame case final id?) web.window.cancelAnimationFrame(id);
    settleFrame = web.window.requestAnimationFrame(
      ((num _) {
        settleFrame = null;
        settle();
      }).toJS,
    );
  }

  String get transform =>
      'translate(${c.view.x + restX}px,${c.view.y + restY}px) scale(${c.view.zoom})';
  void paint() {
    final style = world.currentNode?.style;
    style?.transform = transform;
    style?.setProperty('--canvas-zoom', '${c.view.zoom}');
  }

  CanvasRect bounds() {
    final rect = surface.currentNode?.getBoundingClientRect();
    return (
      left: rect?.left ?? 0,
      top: rect?.top ?? 0,
      right: rect?.right ?? 0,
      bottom: rect?.bottom ?? 0,
    );
  }

  void markPanning() {
    attached?.toggleAttribute('data-panning', spaceHeld || gesture.dragging);
  }

  bool takesKeys(web.Event event) {
    final origin = event.composedPath().toDart.firstOrNull;
    if (origin == null || !origin.isA<web.Element>()) return false;
    final el = origin as web.Element;
    return (el.isA<web.HTMLElement>() &&
            (el as web.HTMLElement).isContentEditable) ||
        el.closest(
              'button,input,select,textarea,summary,a[href],'
              '[role="button"],[role="checkbox"],[role="switch"],[role="radio"],'
              '[role="option"],[role="menuitem"],[role="menuitemcheckbox"],[role="menuitemradio"],'
              '[role="tab"],[role="treeitem"],[role="textbox"],[role="searchbox"],[role="combobox"]',
            ) !=
            null;
  }

  void keyDown(web.KeyboardEvent e) {
    if (!isKeyEvent(e)) return;
    if (e.defaultPrevented ||
        e.altKey ||
        e.ctrlKey ||
        e.metaKey ||
        takesKeys(e)) {
      return;
    }
    if (e.key == ' ' && !e.shiftKey) {
      e.preventDefault();
      spaceHeld = true;
      markPanning();
      return;
    }
    final zoom = switch (e.key) {
      '+' || '=' => c.view.zoom * 1.25,
      '-' || '_' => c.view.zoom * 0.8,
      '0' => 1.0,
      _ => null,
    };
    if (zoom == null) return;
    e.preventDefault();
    if (c.zoomTo(zoom, reason: ViewportReason.zoomKey)) {
      status.currentNode?.textContent =
          component.zoomMessage?.call(c.view.zoom) ??
          'Zoom ${(c.view.zoom * 100).round()}%';
    }
  }

  late final keyUp = ((web.KeyboardEvent e) {
    if (!isKeyEvent(e)) return;
    if (e.key == ' ') releaseSpace();
  }).toJS;
  void releaseSpace() {
    spaceHeld = false;
    markPanning();
  }

  late final blur = ((web.Event _) {
    gesture.cancel();
    releaseSpace();
  }).toJS;

  late final wheel = ((web.WheelEvent e) {
    e.preventDefault();
    final unit = switch (e.deltaMode) {
      1 => 16,
      2 => attached!.clientHeight,
      _ => 1,
    };
    if (e.ctrlKey || e.metaKey) {
      c.zoomBy(
        math.exp(-(e.deltaY * unit).clamp(-50, 50) * 0.01),
        at: (x: e.viewportX, y: e.viewportY),
        reason: ViewportReason.wheel,
      );
    } else {
      c.panBy(-e.deltaX * unit, -e.deltaY * unit, reason: ViewportReason.wheel);
    }
  }).toJS;

  CanvasPoint point(web.PointerEvent e) => (x: e.viewportX, y: e.viewportY);
  late final down = ((web.PointerEvent e) {
    final panAnywhere = e.button == 1 || (spaceHeld && e.button == 0);
    if (!panAnywhere && e.target != attached && e.target != world.currentNode) {
      return;
    }
    if (e.pointerType == 'mouse' && e.button != 0 && e.button != 1) return;
    if (panAnywhere) e.stopImmediatePropagation();
    e.preventDefault();
    try {
      capturePointer(attached!, e.pointerId);
    } catch (_) {
      // Synthetic pointer events have no capture target.
    }
    gesture.down(e.pointerId, point(e));
  }).toJS;

  void release(web.PointerEvent e) {
    final dragged = gesture.up(e.pointerId);
    markPanning();
    if (!dragged || e.type == 'pointercancel') return;
    clickGuard.arm();
  }

  void bindController() {
    gesture = CanvasViewportGesture(c);
    unbind = c.bindSurface(bounds);
    if (rendersOnClient(context)) c.addListener(paint);
  }

  void attach() {
    if (!mounted || attached != null) return;
    attached = surface.currentNode;
    attached?.addEventListener(
      'wheel',
      wheel,
      web.AddEventListenerOptions(passive: false),
    );
    attached?.addEventListener('pointerdown', down, true.toJS);
    web.document.addEventListener('keyup', keyUp);
    web.window.addEventListener('blur', blur);
    syncFindable();
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      bindController();
      context.binding.addPostFrameCallback(attach);
    }
  }

  @override
  void didUpdateComponent(SdkCanvasViewport old) {
    super.didUpdateComponent(old);
    if (kIsWeb && old.findable != component.findable) {
      context.binding.addPostFrameCallback(syncFindable);
    }
    if (kIsWeb && old.controller != c) {
      old.controller.removeListener(paint);
      unbind?.call();
      bindController();
      releaseSpace();
    }
  }

  @override
  void dispose() {
    if (kIsWeb) {
      c.removeListener(paint);
      unbind?.call();
      attached?.removeEventListener('wheel', wheel);
      attached?.removeEventListener('pointerdown', down, true.toJS);
      web.document.removeEventListener('keyup', keyUp);
      web.window.removeEventListener('blur', blur);
      clickGuard.clear();
      resize?.disconnect();
      if (focusFrame case final id?) web.window.cancelAnimationFrame(id);
      if (settleFrame case final id?) web.window.cancelAnimationFrame(id);
    }
    super.dispose();
  }

  @override
  Component build(BuildContext context) => div(
    key: surface,
    id: component.id,
    attributes: {
      'data-slot': 'canvas-surface',
      'tabindex': '0',
      'role': 'region',
      'aria-label': component.label,
      'style':
          'position:relative;touch-action:none;'
          '${component.findable ? "overflow:scroll;scrollbar-width:none;overflow-anchor:none" : "overflow:hidden"}',
    },
    events: {
      if (component.findable) 'focusin': (_) => nativeFocus(),
      if (component.findable) 'scroll': (_) => nativeScroll(),
      'keydown': (e) {
        if (isKeyEvent(e)) keyDown(e as web.KeyboardEvent);
      },
      'pointermove': (event) {
        final e = event as web.PointerEvent;
        gesture.move(e.pointerId, point(e));
        markPanning();
      },
      'pointerup': (e) => release(e as web.PointerEvent),
      'pointercancel': (e) => release(e as web.PointerEvent),
    },
    [
      div(
        key: world,
        attributes: {
          'data-slot': 'canvas-world',
          'style':
              'transform:$transform;transform-origin:0 0;--canvas-zoom:${c.view.zoom}',
        },
        [component.child],
      ),
      if (component.findable)
        div(
          key: spacer,
          attributes: {
            'aria-hidden': 'true',
            'style':
                'position:absolute;inset-inline-start:${2 * _rest}px;inset-block-start:${2 * _rest}px;'
                'width:1px;height:1px;visibility:hidden;pointer-events:none',
          },
          [],
        ),
      span(
        key: status,
        attributes: {
          'role': 'status',
          'style': 'position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%)',
        },
        [],
      ),
    ],
  );
}
