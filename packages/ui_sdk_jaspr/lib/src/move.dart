import 'input_event.dart' show isKeyEvent;

import 'client_render.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'pointer_position.dart';
import 'drag_session.dart';

/// Place inside a positioned container. Items sharing a controller preview
/// their group's drag together, with positions in the container's coordinates.
class SdkMoveItem extends StatefulComponent {
  const SdkMoveItem({
    super.key,
    this.id,
    this.moveMessage,
    required this.itemKey,
    required this.label,
    required this.controller,
    required this.child,
  });
  final String? id;
  final String itemKey, label;
  final MoveController controller;
  final Component child;
  final String Function(MoveResult move)? moveMessage;
  @override
  State<SdkMoveItem> createState() => _MoveItemState();
}

class _MoveItemState extends State<SdkMoveItem> {
  final node = GlobalNodeKey<web.HTMLElement>();
  final status = GlobalNodeKey<web.HTMLElement>();
  MoveResult? heard;
  MoveController get c => component.controller;
  String get item => component.itemKey;
  CanvasPoint get position => c.positions[item] ?? (x: 0, y: 0);
  MoveDraft? get draft => c.draftFor(item);
  late DomDragSession drag;
  void bind() {
    final owner = c;
    heard = c.lastMove;
    drag = DomDragSession(
      move: (e) => owner.updateDrag(
        (x: e.viewportX, y: e.viewportY),
        modifiers: DragModifiers(
          alt: e.altKey,
          control: e.ctrlKey,
          meta: e.metaKey,
          shift: e.shiftKey,
        ),
      ),
      end: (cancelled) => owner.endDrag(cancel: cancelled),
    );
    if (rendersOnClient(context)) owner.addListener(paint);
  }

  void paint() {
    final el = node.currentNode;
    if (el == null) return;
    final move = c.lastMove;
    if (move != null && !identical(move, heard)) {
      heard = move;
      if (move.keys.first == item) {
        status.currentNode?.textContent =
            component.moveMessage?.call(move) ?? move.describe(component.label);
      }
    }
    final at = position, preview = draft;
    el.style.left = '${at.x}px';
    el.style.top = '${at.y}px';
    el.toggleAttribute('data-dragging', preview != null);
    if (preview == null) {
      el.style.removeProperty('translate');
      el.style.removeProperty('--move-x');
      el.style.removeProperty('--move-y');
    } else {
      el.style.setProperty('translate', '${preview.dx}px ${preview.dy}px');
      el.style.setProperty('--move-x', '${preview.dx}px');
      el.style.setProperty('--move-y', '${preview.dy}px');
    }
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) bind();
  }

  @override
  void didUpdateComponent(SdkMoveItem old) {
    super.didUpdateComponent(old);
    if (kIsWeb && (old.controller != c || old.itemKey != item)) {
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
    final at = position, preview = draft;
    return div(
      key: node,
      id: component.id,
      attributes: {
        'role': 'group',
        'aria-label': component.label,
        'tabindex': '0',
        'data-move-item': item,
        if (preview != null) 'data-dragging': '',
        'style':
            'position:absolute;touch-action:none;left:${at.x}px;top:${at.y}px;'
            '${preview == null ? "" : "translate:${preview.dx}px ${preview.dy}px;--move-x:${preview.dx}px;--move-y:${preview.dy}px"}',
      },
      events: {
        'pointerdown': (event) {
          final e = event as web.PointerEvent;
          drag.start(
            e,
            () => c.beginDrag(item, (x: e.viewportX, y: e.viewportY)),
          );
        },
        'keydown': (event) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(event)) return;
          final e = event as web.KeyboardEvent;
          if (!e.defaultPrevented &&
              c.handleKey(item, e.key, alt: e.altKey, shift: e.shiftKey)) {
            e.preventDefault();
            e.stopPropagation();
          }
        },
      },
      [
        component.child,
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
