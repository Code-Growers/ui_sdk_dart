// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'input_event.dart' show isKeyEvent;

import 'client_render.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'pointer_position.dart';
import 'drag_session.dart';

sealed class _ResizePart extends StatefulComponent {
  const _ResizePart({
    super.key,
    this.id,
    required this.label,
    required this.controller,
    required this.child,
    this.boxKey,
    this.handle,
  });
  final ResizeController controller;
  final String? id, boxKey;
  final String label;
  final ResizeHandle? handle;
  final Component child;
  @override
  State<_ResizePart> createState() => _ResizeState();
}

/// A box in a positioned container. Its child can include independently
/// labelled handles; dragging its body moves the box.
class SdkResizeBox extends _ResizePart {
  const SdkResizeBox({
    super.key,
    super.id,
    required super.label,
    required String boxKey,
    required super.controller,
    required super.child,
    this.resizeMessage,
  }) : super(boxKey: boxKey, handle: ResizeHandle.move);
  final String Function(ResizeDraft result)? resizeMessage;
}

class SdkResizeHandle extends _ResizePart {
  const SdkResizeHandle({
    super.key,
    super.id,
    required super.label,
    required String boxKey,
    required ResizeHandle handle,
    required super.controller,
    required super.child,
  }) : super(boxKey: boxKey, handle: handle);
}

/// Draws a draft from a press on the surface itself. Supply the viewport's
/// toCanvas method when its pan and zoom determine the box coordinates.
class SdkDrawSurface extends _ResizePart {
  const SdkDrawSurface({
    super.key,
    super.id,
    required super.label,
    required super.controller,
    required this.newKey,
    required super.child,
    this.toCanvas,
  });
  final String Function() newKey;
  final CanvasPoint Function(CanvasPoint screen)? toCanvas;
}

class _ResizeState extends State<_ResizePart> {
  final node = GlobalNodeKey<web.HTMLElement>(),
      status = GlobalNodeKey<web.HTMLElement>();
  late DomDragSession drag;
  ResizeController get c => component.controller;
  ResizeDraft? heard;
  void bind() {
    final owner = c;
    heard = c.lastResize;
    if (component is SdkResizeBox && rendersOnClient(context)) {
      c.addListener(paint);
    }
    drag = DomDragSession(
      move: (e) => owner.updateDrag(
        point(e),
        modifiers: DragModifiers(
          shift: e.shiftKey,
          control: e.ctrlKey,
          meta: e.metaKey,
          alt: e.altKey,
        ),
      ),
      end: (cancelled) => owner.endDrag(cancel: cancelled),
    );
  }

  CanvasPoint point(web.PointerEvent e) => (x: e.viewportX, y: e.viewportY);

  void paint() {
    final el = node.currentNode, w = component as SdkResizeBox;
    if (el == null) return;
    final key = w.boxKey!, shown = c.box(key);
    el.toggleAttribute('hidden', shown == null);
    if (shown != null) {
      el.style.left = '${shown.x}px';
      el.style.top = '${shown.y}px';
      el.style.width = '${shown.width}px';
      el.style.height = '${shown.height}px';
    }
    final draft = c.draft;
    if (draft != null && draft.key == key) {
      el.setAttribute('data-dragging', draft.handle.name);
      el.style.setProperty('--resize-x', '${draft.box.x}px');
      el.style.setProperty('--resize-y', '${draft.box.y}px');
      el.style.setProperty('--resize-width', '${draft.box.width}px');
      el.style.setProperty('--resize-height', '${draft.box.height}px');
    } else {
      el.removeAttribute('data-dragging');
      for (final side in ['x', 'y', 'width', 'height']) {
        el.style.removeProperty('--resize-$side');
      }
    }
    final result = c.lastResize;
    if (result != null && !identical(result, heard)) {
      heard = result;
      if (result.key == key) {
        status.currentNode?.textContent =
            w.resizeMessage?.call(result) ?? result.describe(w.label);
      }
    }
  }

  bool fromHandle(web.Event e) =>
      e.target != null &&
      (e.target as web.Element).closest('[data-resize-handle]') != null;
  void down(web.PointerEvent e) {
    final w = component;
    if (w is SdkDrawSurface) {
      final surface = node.currentNode;
      if (surface == null || e.target != surface) return;
      drag.start(e, () {
        final screen = point(e), rect = surface.getBoundingClientRect();
        final scale = c.scale?.call() ?? 1;
        if (scale <= 0 || !scale.isFinite) return false;
        final at =
            w.toCanvas?.call(screen) ??
            (
              x: (screen.x - rect.left) / scale,
              y: (screen.y - rect.top) / scale,
            );
        return c.beginDrawing(w.newKey(), at, screen);
      });
    } else if (w is SdkResizeHandle || !fromHandle(e)) {
      drag.start(e, () => c.beginDrag(w.boxKey!, w.handle!, point(e)));
    }
  }

  void keyDown(web.KeyboardEvent e) {
    if (!isKeyEvent(e)) return;
    final w = component;
    if (e.defaultPrevented ||
        w.handle == null ||
        w is SdkResizeBox && fromHandle(e)) {
      return;
    }
    if (c.handleKey(
      w.boxKey!,
      w.handle!,
      e.key,
      modifiers: DragModifiers(
        alt: e.altKey,
        meta: e.metaKey,
        control: e.ctrlKey,
        shift: e.shiftKey,
      ),
    )) {
      e.preventDefault();
      e.stopPropagation();
    }
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) bind();
  }

  @override
  void didUpdateComponent(_ResizePart old) {
    super.didUpdateComponent(old);
    if (kIsWeb &&
        (old.controller != c ||
            old.boxKey != component.boxKey ||
            old.handle != component.handle)) {
      old.controller.removeListener(paint);
      drag.dispose();
      bind();
    }
  }

  @override
  void dispose() {
    if (kIsWeb) {
      c.removeListener(paint);
      drag.dispose();
    }
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final w = component, key = w.boxKey;
    final shown = key == null ? null : c.box(key);
    final draft = c.draft;
    final style = switch (w) {
      SdkDrawSurface() => 'position:relative;',
      SdkResizeHandle() => 'cursor:${w.handle!.cursor};',
      SdkResizeBox() =>
        'position:absolute;cursor:move;'
            '${shown == null ? "" : "left:${shown.x}px;top:${shown.y}px;width:${shown.width}px;height:${shown.height}px;"}'
            '${draft != null && draft.key == key ? "--resize-x:${draft.box.x}px;--resize-y:${draft.box.y}px;--resize-width:${draft.box.width}px;--resize-height:${draft.box.height}px;" : ""}',
    };
    return div(
      key: node,
      id: w.id,
      attributes: {
        if (w is SdkResizeBox) 'data-resize-box': key!,
        if (w is SdkResizeBox && shown == null) 'hidden': '',
        if (w is SdkResizeBox && draft != null && draft.key == key)
          'data-dragging': draft.handle.name,
        if (w is SdkResizeHandle) 'data-resize-handle': w.handle!.name,
        if (w is SdkDrawSurface) 'data-draw-surface': '',
        'role': 'group',
        'aria-label': w.label,
        if (w.handle != null) 'tabindex': '0',
        'style': '${style}touch-action:none',
      },
      events: {
        'pointerdown': (e) => down(e as web.PointerEvent),
        if (w.handle != null)
          'keydown': (e) {
            if (isKeyEvent(e)) keyDown(e as web.KeyboardEvent);
          },
      },
      [
        w.child,
        if (w is SdkResizeBox)
          span(
            key: status,
            attributes: {
              'role': 'status',
              'aria-live': 'assertive',
              'style': 'position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%)',
            },
            [],
          ),
      ],
    );
  }
}
