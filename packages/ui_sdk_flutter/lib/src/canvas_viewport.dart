import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A canvas surface that fills its constraints. The child supplies the world's
/// size and can extend beyond the surface in either direction.
class SdkCanvasViewport extends StatefulWidget {
  const SdkCanvasViewport({
    super.key,
    required this.label,
    required this.controller,
    required this.child,
    this.zoomMessage,
  });
  final String label;
  final CanvasViewportController controller;
  final Widget child;
  final String Function(double zoom)? zoomMessage;

  @override
  State<SdkCanvasViewport> createState() => _CanvasState();
}

class _CanvasState extends State<SdkCanvasViewport>
    with WidgetsBindingObserver {
  final surface = GlobalKey(), focus = FocusNode();
  late CanvasViewportGesture gesture;
  late void Function() unbind;
  CanvasViewportController get c => widget.controller;
  bool spaceHeld = false;
  String announcement = '';
  CanvasPoint? trackpadAnchor;
  double trackpadZoom = 1;

  CanvasPoint point(Offset p) => (x: p.dx, y: p.dy);
  CanvasRect screenRect(RenderBox box) {
    final a = box.localToGlobal(Offset.zero);
    final b = box.localToGlobal(box.size.bottomRight(Offset.zero));
    return (left: a.dx, top: a.dy, right: b.dx, bottom: b.dy);
  }

  CanvasRect bounds() {
    final box = surface.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      return (left: 0, top: 0, right: 0, bottom: 0);
    }
    return screenRect(box);
  }

  void bind() {
    gesture = CanvasViewportGesture(c);
    unbind = c.bindSurface(bounds);
    c.addListener(refresh);
  }

  void refresh() => setState(() {});
  void focusChanged() {
    if (!focus.hasPrimaryFocus && spaceHeld) setState(() => spaceHeld = false);
    if (!focus.hasFocus || focus.hasPrimaryFocus) return;
    final target = FocusManager.instance.primaryFocus?.context
        ?.findRenderObject();
    if (target is RenderBox && target.attached && target.hasSize) {
      c.reveal(c.rectOf(screenRect(target)));
    }
  }

  @override
  void initState() {
    super.initState();
    bind();
    FocusManager.instance.addListener(focusChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(SdkCanvasViewport old) {
    super.didUpdateWidget(old);
    if (old.controller == c) return;
    old.controller.removeListener(refresh);
    unbind();
    trackpadAnchor = null;
    spaceHeld = false;
    bind();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return;
    gesture.cancel();
    trackpadAnchor = null;
    setState(() => spaceHeld = false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance.removeListener(focusChanged);
    c.removeListener(refresh);
    unbind();
    focus.dispose();
    super.dispose();
  }

  KeyEventResult key(FocusNode _, KeyEvent e) {
    if (e.logicalKey == LogicalKeyboardKey.space &&
        e is KeyUpEvent &&
        spaceHeld) {
      setState(() => spaceHeld = false);
      return KeyEventResult.handled;
    }
    final kb = HardwareKeyboard.instance;
    if (!focus.hasPrimaryFocus ||
        kb.isAltPressed ||
        kb.isControlPressed ||
        kb.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    if (e.logicalKey == LogicalKeyboardKey.space && !kb.isShiftPressed) {
      final held = e is! KeyUpEvent;
      if (spaceHeld != held) setState(() => spaceHeld = held);
      return KeyEventResult.handled;
    }
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final zoom = switch (e.logicalKey) {
      LogicalKeyboardKey.equal ||
      LogicalKeyboardKey.add ||
      LogicalKeyboardKey.numpadAdd => c.view.zoom * 1.25,
      LogicalKeyboardKey.minus ||
      LogicalKeyboardKey.underscore ||
      LogicalKeyboardKey.numpadSubtract => c.view.zoom * .8,
      LogicalKeyboardKey.digit0 || LogicalKeyboardKey.numpad0 => 1.0,
      _ => null,
    };
    if (zoom == null) return KeyEventResult.ignored;
    if (c.zoomTo(zoom, reason: ViewportReason.zoomKey)) {
      setState(
        () => announcement =
            widget.zoomMessage?.call(c.view.zoom) ??
            'Zoom ${(c.view.zoom * 100).round()}%',
      );
    }
    return KeyEventResult.handled;
  }

  void wheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      final keys = HardwareKeyboard.instance, delta = event.scrollDelta;
      if (keys.isControlPressed || keys.isMetaPressed) {
        c.zoomBy(
          math.exp(-delta.dy.clamp(-50, 50) * .01),
          at: point(event.position),
          reason: ViewportReason.wheel,
        );
      } else {
        c.panBy(-delta.dx, -delta.dy, reason: ViewportReason.wheel);
      }
    });
  }

  void trackpad(PointerPanZoomUpdateEvent e) {
    final anchor = trackpadAnchor;
    if (anchor == null) return;
    final box = bounds();
    final zoom = (trackpadZoom * e.scale)
        .clamp(c.minZoom, c.maxZoom)
        .toDouble();
    final center = e.position + e.pan;
    c.setViewport((
      x: center.dx - box.left - anchor.x * zoom,
      y: center.dy - box.top - anchor.y * zoom,
      zoom: zoom,
    ), reason: e.scale == 1 ? ViewportReason.wheel : ViewportReason.pinch);
  }

  void start(PointerDownEvent e) {
    if (e.kind == PointerDeviceKind.mouse &&
        e.buttons != kPrimaryButton &&
        e.buttons != kMiddleMouseButton) {
      return;
    }
    focus.requestFocus();
    gesture.down(e.pointer, point(e.position));
  }

  @override
  Widget build(BuildContext context) {
    final view = c.view;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.label,
      child: Focus(
        focusNode: focus,
        onKeyEvent: key,
        child: MouseRegion(
          cursor: gesture.dragging
              ? SystemMouseCursors.grabbing
              : spaceHeld
              ? SystemMouseCursors.grab
              : MouseCursor.defer,
          child: Listener(
            onPointerDown: (e) {
              if (e.buttons == kMiddleMouseButton) start(e);
            },
            onPointerMove: (e) {
              final dragging = gesture.dragging;
              gesture.move(e.pointer, point(e.position));
              if (dragging != gesture.dragging) refresh();
            },
            onPointerUp: (e) {
              if (gesture.up(e.pointer)) refresh();
            },
            onPointerCancel: (e) {
              if (gesture.up(e.pointer)) refresh();
            },
            onPointerSignal: wheel,
            onPointerPanZoomStart: (e) {
              trackpadAnchor = c.toCanvas(point(e.position));
              trackpadZoom = c.view.zoom;
            },
            onPointerPanZoomUpdate: trackpad,
            onPointerPanZoomEnd: (_) => trackpadAnchor = null,
            child: ClipRect(
              key: surface,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) {
                      if (e.buttons != kMiddleMouseButton) start(e);
                    },
                  ),
                  IgnorePointer(
                    ignoring: spaceHeld,
                    child: OverflowBox(
                      alignment: Alignment.topLeft,
                      minWidth: 0,
                      minHeight: 0,
                      maxWidth: double.infinity,
                      maxHeight: double.infinity,
                      child: Transform(
                        alignment: Alignment.topLeft,
                        transform: Matrix4.identity()
                          ..translateByDouble(view.x, view.y, 0, 1)
                          ..scaleByDouble(view.zoom, view.zoom, 1, 1),
                        child: widget.child,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Semantics(
                      liveRegion: true,
                      label: announcement,
                      child: const SizedBox.shrink(),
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
}
