import 'dart:async';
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
  });
  final String id, label;
  final CanvasViewportController controller;
  final Component child;
  final String Function(double zoom)? zoomMessage;

  @override
  State<SdkCanvasViewport> createState() => _CanvasState();
}

class _CanvasState extends State<SdkCanvasViewport> {
  final surface = GlobalNodeKey<web.HTMLElement>();
  final world = GlobalNodeKey<web.HTMLElement>();
  final status = GlobalNodeKey<web.HTMLElement>();
  CanvasViewportController get c => component.controller;
  late CanvasViewportGesture gesture;
  void Function()? unbind;
  bool spaceHeld = false;
  web.HTMLElement? attached;
  Timer? clickTimeout;

  String get transform =>
      'translate(${c.view.x}px,${c.view.y}px) scale(${c.view.zoom})';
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
    if (e.defaultPrevented ||
        e.altKey ||
        e.ctrlKey ||
        e.metaKey ||
        takesKeys(e))
      return;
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
        at: (x: e.clientX.toDouble(), y: e.clientY.toDouble()),
        reason: ViewportReason.wheel,
      );
    } else {
      c.panBy(-e.deltaX * unit, -e.deltaY * unit, reason: ViewportReason.wheel);
    }
  }).toJS;

  CanvasPoint point(web.PointerEvent e) =>
      (x: e.clientX.toDouble(), y: e.clientY.toDouble());
  late final down = ((web.PointerEvent e) {
    final panAnywhere = e.button == 1 || (spaceHeld && e.button == 0);
    if (!panAnywhere && e.target != attached && e.target != world.currentNode)
      return;
    if (e.pointerType == 'mouse' && e.button != 0 && e.button != 1) return;
    if (panAnywhere) e.stopImmediatePropagation();
    e.preventDefault();
    try {
      attached!.setPointerCapture(e.pointerId);
    } catch (_) {
      // Synthetic pointer events have no capture target.
    }
    gesture.down(e.pointerId, point(e));
  }).toJS;

  late final swallow = ((web.Event e) {
    e.preventDefault();
    e.stopPropagation();
    clearClickGuard();
  }).toJS;
  late final nextPress = ((web.Event _) => clearClickGuard()).toJS;
  void clearClickGuard() {
    clickTimeout?.cancel();
    clickTimeout = null;
    web.document.removeEventListener('click', swallow, true.toJS);
    web.document.removeEventListener('auxclick', swallow, true.toJS);
    web.document.removeEventListener('pointerdown', nextPress, true.toJS);
  }

  void release(web.PointerEvent e) {
    final dragged = gesture.up(e.pointerId);
    markPanning();
    if (!dragged || e.type == 'pointercancel') return;
    clearClickGuard();
    web.document.addEventListener('click', swallow, true.toJS);
    web.document.addEventListener('auxclick', swallow, true.toJS);
    web.document.addEventListener('pointerdown', nextPress, true.toJS);
    clickTimeout = Timer(Duration.zero, clearClickGuard);
  }

  void bindController() {
    gesture = CanvasViewportGesture(c);
    unbind = c.bindSurface(bounds);
    c.addListener(paint);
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
    paint();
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
      clearClickGuard();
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
      'style': 'position:relative;overflow:hidden;touch-action:none',
    },
    events: {
      'keydown': (e) => keyDown(e as web.KeyboardEvent),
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
