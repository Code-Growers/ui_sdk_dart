import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'pointer_position.dart';
import 'drag_session.dart';

/// Reveals actions behind a row. A controller shared by several rows keeps
/// only one tray open. The widths of the rendered actions determine its travel.
class SdkSwipeRow<K extends Object> extends StatefulComponent {
  const SdkSwipeRow({
    super.key,
    required this.controller,
    required this.rowKey,
    required this.child,
    this.startActions,
    this.endActions,
    this.disabled = false,
    this.label,
    this.tabIndex = 0,
  });
  final SwipeActionsController<K> controller;
  final K rowKey;
  final Component child;
  final Component? startActions, endActions;
  final bool disabled;
  final String? label;
  final int tabIndex;
  @override
  State<SdkSwipeRow<K>> createState() => _SwipeRowState<K>();
}

class _SwipeRowState<K extends Object> extends State<SdkSwipeRow<K>> {
  final root = GlobalNodeKey<web.HTMLElement>(),
      content = GlobalNodeKey<web.HTMLElement>();
  final trays = {
    for (final side in SwipeSide.values) side: GlobalNodeKey<web.HTMLElement>(),
  };
  SwipeActionsController<K> get c => component.controller;
  K get row => component.rowKey;
  SwipeDrag<K>? active;
  void Function()? unbind;
  web.Document? listening;
  web.ResizeObserver? resize;

  SwipeRowGeometry measure() => (
    width: root.currentNode?.getBoundingClientRect().width.toDouble() ?? 0,
    start:
        trays[SwipeSide.start]!.currentNode
            ?.getBoundingClientRect()
            .width
            .toDouble() ??
        0,
    end:
        trays[SwipeSide.end]!.currentNode
            ?.getBoundingClientRect()
            .width
            .toDouble() ??
        0,
    rtl:
        root.currentNode != null &&
        web.window.getComputedStyle(root.currentNode!).direction == 'rtl',
  );
  SwipeSide? get shown => c.open?.key == row ? c.open!.side : null;
  List<web.HTMLElement> actions(SwipeSide side) {
    final nodes = trays[side]!.currentNode?.querySelectorAll(
      'button, [href], [tabindex]',
    );
    return [
      if (nodes != null)
        for (var i = 0; i < nodes.length; i++) nodes.item(i) as web.HTMLElement,
    ];
  }

  void bind() {
    if (rendersOnClient(context)) c.addListener(sync);
    unbind = c.bindRow(
      row,
      measure: measure,
      disabled: () => component.disabled,
      focusRow: () => root.currentNode?.focus(),
      focusAction: (side, index) {
        final tray = trays[side]!.currentNode;
        if (tray == null) return;
        tray.inert = false;
        actions(side).elementAtOrNull(index)?.focus();
      },
    );
  }

  late final drag = DomDragSession(
    thresholded: true,
    move: (e) =>
        active?.move(e.viewportX, e.viewportY, e.timeStamp.toDouble()) ?? false,
    end: end,
  );
  void end(bool cancelled) {
    final pending = active, event = drag.endEvent;
    active = null;
    pending?.end(
      event?.timeStamp.toDouble() ?? web.window.performance.now().toDouble(),
      cancelled: cancelled,
      event: event,
    );
  }

  late final outside = ((web.PointerEvent e) {
    if (e.isPrimary && !e.composedPath().toDart.contains(root.currentNode)) {
      c.close();
    }
  }).toJS;

  void sync() {
    final el = root.currentNode, face = content.currentNode;
    if (el == null || face == null) return;
    final side = shown,
        draft = c.draft?.key == row ? c.draft : null,
        x = c.offset(row);
    final exposed = draft?.side ?? side;
    if (side == null) {
      el.removeAttribute('data-open');
    } else {
      el.setAttribute('data-open', side.name);
    }
    face.style.setProperty('--swipe-x', '${x}px');
    face.toggleAttribute('data-swiping', draft != null);
    face.toggleAttribute('data-full', draft?.full == true);
    if (exposed == null || x == 0) {
      face.removeAttribute('data-swipe');
    } else {
      face.setAttribute('data-swipe', exposed.name);
    }
    for (final entry in trays.entries) {
      final tray = entry.value.currentNode;
      if (tray != null) tray.inert = side != entry.key;
    }
    if (side != null && listening == null) {
      listening = el.ownerDocument;
      listening?.addEventListener('pointerdown', outside, true.toJS);
    } else if (side == null) {
      stopOutside();
    }
  }

  void stopOutside() {
    listening?.removeEventListener('pointerdown', outside, true.toJS);
    listening = null;
  }

  void observe() {
    if (!mounted) return;
    resize?.disconnect();
    resize ??= web.ResizeObserver(
      (() {
        sync();
      }).toJS,
    );
    for (final key in trays.values) {
      if (key.currentNode case final tray?) resize!.observe(tray);
    }
    sync();
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      bind();
      context.binding.addPostFrameCallback(observe);
    }
  }

  @override
  void didUpdateComponent(SdkSwipeRow<K> old) {
    super.didUpdateComponent(old);
    if (!kIsWeb) return;
    if (old.controller != c || old.rowKey != row) {
      old.controller.removeListener(sync);
      drag.cancel();
      unbind?.call();
      stopOutside();
      bind();
    }
    context.binding.addPostFrameCallback(observe);
  }

  @override
  void dispose() {
    if (kIsWeb) {
      c.removeListener(sync);
      drag.dispose();
      unbind?.call();
      stopOutside();
      resize?.disconnect();
    }
    super.dispose();
  }

  Component tray(SwipeSide side, Component actions) => div(
    key: trays[side],
    attributes: {
      'data-slot': 'swipe-actions',
      'data-side': side.name,
      'inert': '',
      'style':
          'position:absolute;top:0;bottom:0;inset-inline-${side.name}:0;display:flex',
    },
    [actions],
  );

  @override
  Component build(BuildContext context) => div(
    key: root,
    attributes: {
      'role': 'listitem',
      'tabindex': '${component.tabIndex}',
      'data-slot': 'swipe-row',
      if (component.label != null) 'aria-label': component.label!,
      if (component.disabled) 'aria-disabled': 'true',
      'style': 'position:relative;overflow:hidden;touch-action:pan-y',
    },
    events: {
      'pointerdown': (event) {
        final e = event as web.PointerEvent, side = shown;
        if (side != null &&
            e.composedPath().toDart.contains(trays[side]!.currentNode)) {
          return;
        }
        drag.start(e, () {
          active = c.begin(
            row,
            x: e.viewportX,
            y: e.viewportY,
            time: e.timeStamp.toDouble(),
          );
          return active != null;
        });
      },
      'keydown': (event) {
        // A keydown with no key, like the one autofill sends, isn't a key.
        if (!isKeyEvent(event)) return;
        final e = event as web.KeyboardEvent;
        if (e.defaultPrevented ||
            e.ctrlKey ||
            e.metaKey ||
            e.altKey ||
            e.shiftKey) {
          return;
        }
        final side = shown,
            items = side == null ? <web.HTMLElement>[] : actions(side);
        if (c.keydown(
          row,
          e.key,
          actionIndex: items.indexWhere((el) => el == e.target),
          actionCount: items.length,
        )) {
          e.preventDefault();
        }
      },
    },
    [
      if (component.startActions case final start?)
        tray(SwipeSide.start, start),
      if (component.endActions case final end?) tray(SwipeSide.end, end),
      div(
        key: content,
        attributes: {
          'data-slot': 'swipe-content',
          'style': 'position:relative;z-index:1;transform:translateX(var(--swipe-x,0px))',
        },
        [component.child],
      ),
    ],
  );
}
