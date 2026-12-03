import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'announce.dart';
import 'auto_scroll.dart';
import 'dom_tree.dart' show typeaheadLabel;
import 'drag_preview.dart';
import 'drag_session.dart';
import 'focusable_descendants.dart';
import 'input_source.dart';

/// Render a sortable list or wrapping grid. Space or Enter picks up and drops
/// a row. Arrow keys move the held block, and Escape puts it back.
class SdkReorderList extends StatefulComponent {
  const SdkReorderList({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    required this.itemBuilder,
    this.layoutBuilder,
    this.itemLabel,
    this.message,
    this.handleSelector,
    this.preview = false,
    this.autoScroll = true,
    this.scrollInset,
  });
  final String id, label;
  final ReorderController controller;
  final Component Function(String key) itemBuilder;
  final Component Function(List<Component> rows)? layoutBuilder;
  final String Function(String key)? itemLabel;
  final String Function(ReorderMessage message, String label)? message;

  /// Restricts drag initiation to descendants matching this CSS selector.
  final String? handleSelector;
  final bool preview, autoScroll;
  final ViewportPadding? Function(web.Element scroller)? scrollInset;
  @override
  State<SdkReorderList> createState() => _ReorderState();
}

class _ReorderState extends State<SdkReorderList> {
  ReorderController get c => component.controller;
  final rows = <String, GlobalNodeKey<web.HTMLElement>>{};
  web.HTMLElement? row(String key) => rows[key]?.currentNode;
  static const focusables = FocusableDescendants.focusables;
  String? focused, pressed;
  ReorderController? dragOwner;
  late CanvasPoint origin, pointer, offset;
  web.PointerEvent? lastMove;
  DragPreview? preview;
  SdkDragAutoScroller? scroll;
  int? frame;
  bool started = false, tabbing = false;
  ReorderMessage? heard;
  late final drag = DomDragSession(move: move, end: end, thresholded: true);

  Iterable<CanvasRect> boxes({bool stationary = false}) sync* {
    final moving = stationary ? c.draft?.keys.toSet() : null;
    for (final key in c.order) {
      final el = row(key);
      if (el == null || moving?.contains(key) == true) continue;
      final r = el.getBoundingClientRect();
      yield (left: r.left, top: r.top, right: r.right, bottom: r.bottom);
    }
  }

  @override
  void initState() {
    super.initState();
    heard = c.message;
    c.addListener(changed);
  }

  void changed() {
    if (!mounted) return;
    if (kIsWeb) {
      final event = c.message;
      if (event != null && !identical(event, heard)) {
        heard = event;
        final el = row(event.key);
        final label =
            component.itemLabel?.call(event.key) ??
            typeaheadLabel(el, event.key);
        announce(
          component.message?.call(event, label) ?? event.describe(label),
          priority: AnnouncePriority.assertive,
          document: el?.ownerDocument,
        );
        if (!tabbing && !started && el != null) retainFocus(event.key, el);
      }
      if (started && c.draft?.key != pressed) drag.cancel();
    }
    setState(() {});
  }

  void retainFocus(String key, web.HTMLElement el) {
    final active = el.ownerDocument?.activeElement;
    if (active == null || !el.contains(active)) return;
    final children = el.querySelectorAll(focusables);
    var index = -1;
    for (var i = 0; i < children.length; i++) {
      if (children.item(i) == active) {
        index = i;
        break;
      }
    }
    context.binding.addPostFrameCallback(() {
      if (!mounted) return;
      final node = row(key);
      if (node == null) return;
      final doc = node.ownerDocument!, now = doc.activeElement;
      if (now == active ||
          now != null && now != doc.body && now != doc.documentElement)
        return;
      final child = index < 0
          ? null
          : node.querySelectorAll(focusables).item(index) as web.HTMLElement?;
      (child != null && !child.matches(':disabled') ? child : node).focus(
        web.FocusOptions(preventScroll: true),
      );
    });
  }

  void keyDown(String key, web.KeyboardEvent event) {
    if (event.defaultPrevented) return;
    final el = row(key)!;
    final target = event.target as web.Element?;
    if (target != el &&
        c.draft == null &&
        (component.handleSelector == null ||
            target?.closest(component.handleSelector!) == null))
      return;
    final rtl = web.window.getComputedStyle(el).direction == 'rtl';
    final columns = c.orientation == ReorderOrientation.grid
        ? reorderGridColumns(boxes())
        : 1;
    tabbing = event.key == 'Tab';
    try {
      final handled = InputSource.run(
        event,
        () => c.handleKey(
          key,
          event.key,
          rtl: rtl,
          columns: columns,
          input: InputSource.actionInput(event),
        ),
      );
      if (!handled) {
        if (event.altKey || event.ctrlKey || event.metaKey) return;
        final next = c.focusTarget(key, event.key, rtl: rtl, columns: columns);
        if (next == null) return;
        row(next)?.focus();
      }
      event.preventDefault();
      event.stopPropagation();
    } finally {
      tabbing = false;
    }
  }

  void press(String key, web.PointerEvent e) {
    final target = e.target as web.Element?;
    final node = row(key);
    if (node == null || target?.closest('[data-reorder-item]') != node) return;
    final selector = component.handleSelector;
    if (selector != null && !node.contains(target?.closest(selector))) return;
    drag.start(e, () {
      if (c.draft != null || c.disabled?.call(key) == true) return false;
      pressed = key;
      dragOwner = c;
      origin = pointer = (x: e.clientX.toDouble(), y: e.clientY.toDouble());
      offset = (x: node.offsetLeft.toDouble(), y: node.offsetTop.toDouble());
      return true;
    });
  }

  bool move(web.PointerEvent e) {
    final key = pressed;
    if (key == null) return false;
    pointer = (x: e.clientX.toDouble(), y: e.clientY.toDouble());
    if (!started) {
      if ((pointer.x - origin.x).abs() < 3 && (pointer.y - origin.y).abs() < 3)
        return false;
      final node = row(key);
      if (node == null || !c.grab(key, pointer: true)) return false;
      started = true;
      try {
        node.setPointerCapture(e.pointerId);
      } catch (_) {
        /* Synthetic pointer. */
      }
      if (component.preview) {
        preview = bindDragPreview(node, origin);
        final copy = preview!.element;
        copy.removeAttribute('data-moving');
        copy.removeAttribute('data-dragging');
        if (c.draft!.keys.length > 1)
          copy.setAttribute('data-drag-count', '${c.draft!.keys.length}');
        if (component.autoScroll)
          scroll = SdkDragAutoScroller(
            ignore: () => row(key),
            inset: component.scrollInset,
            onScroll: (_) => place(),
          );
      }
    }
    e.preventDefault();
    lastMove = e;
    frame ??= web.window.requestAnimationFrame(
      ((num _) {
        frame = null;
        track();
      }).toJS,
    );
    return true;
  }

  void place() {
    final node = pressed == null ? null : row(pressed!);
    if (node == null || !started || c.draft?.key != pressed) return;
    final rtl = web.window.getComputedStyle(node).direction == 'rtl';
    c.moveTo(
      reorderDropIndex(
        boxes(stationary: true),
        pointer,
        c.orientation,
        rtl: rtl,
      ),
    );
    if (preview == null) {
      void translate() {
        final el = row(pressed ?? '');
        if (!started || el == null) return;
        el.style.setProperty(
          '--drag-x',
          '${pointer.x - origin.x - (el.offsetLeft - offset.x)}px',
        );
        el.style.setProperty(
          '--drag-y',
          '${pointer.y - origin.y - (el.offsetTop - offset.y)}px',
        );
      }

      translate();
      context.binding.addPostFrameCallback(() {
        if (mounted) translate();
      });
    }
  }

  void track() {
    if (!started) return;
    preview?.move(pointer.x, pointer.y);
    scroll?.update(pointer.x, pointer.y);
    place();
  }

  void end(bool cancelled) {
    final key = pressed, event = lastMove, owner = dragOwner;
    if (frame case final id?) {
      web.window.cancelAnimationFrame(id);
      frame = null;
      if (!cancelled) track();
    }
    final wasStarted = started;
    started = false;
    pressed = null;
    dragOwner = null;
    lastMove = null;
    scroll?.stop();
    scroll = null;
    preview?.remove();
    preview = null;
    final el = key == null ? null : row(key);
    el?.style.removeProperty('--drag-x');
    el?.style.removeProperty('--drag-y');
    if (event != null && el?.hasPointerCapture(event.pointerId) == true)
      el!.releasePointerCapture(event.pointerId);
    if (!wasStarted || owner == null || owner.draft?.key != key) return;
    if (cancelled || event == null) {
      owner.cancel();
    } else {
      InputSource.run(
        event,
        () => owner.drop(input: InputSource.actionInput(event)),
      );
    }
  }

  @override
  void didUpdateComponent(SdkReorderList old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(changed);
      if (kIsWeb) drag.cancel();
      old.controller.cancel();
      heard = c.message;
      c.addListener(changed);
    }
  }

  @override
  void dispose() {
    c.removeListener(changed);
    if (kIsWeb) drag.dispose();
    c.cancel();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final order = c.order;
    final present = order.toSet();
    rows.removeWhere((key, _) => !present.contains(key));
    if (!present.contains(focused) || c.disabled?.call(focused!) == true) {
      focused = order.where((key) => c.disabled?.call(key) != true).firstOrNull;
    }
    final items = [
      for (final key in order)
        div(
          key: rows.putIfAbsent(key, GlobalNodeKey.new),
          attributes: {
            'role': 'listitem',
            'data-reorder-item': key,
            'tabindex': focused == key ? '0' : '-1',
            if (c.disabled?.call(key) == true) 'aria-disabled': 'true',
            if (c.draft?.keys.contains(key) == true) 'data-moving': '',
            if (c.draft?.pointer == true && c.draft!.keys.contains(key))
              'data-dragging': '',
            if (component.itemLabel != null)
              'aria-label': component.itemLabel!(key),
            'style':
                '${component.handleSelector == null ? 'touch-action:none;' : ''}translate:var(--drag-x,0px) var(--drag-y,0px)',
          },
          events: {
            'focusin': (_) {
              if (focused != key) setState(() => focused = key);
            },
            'keydown': (e) => keyDown(key, e as web.KeyboardEvent),
            'pointerdown': (e) => press(key, e as web.PointerEvent),
          },
          [component.itemBuilder(key)],
        ),
    ];
    return div(
      id: component.id,
      attributes: {
        'role': 'list',
        'aria-label': component.label,
        if (component.layoutBuilder == null &&
            c.orientation != ReorderOrientation.vertical)
          'style': c.orientation == ReorderOrientation.horizontal
              ? 'display:flex'
              : 'display:flex;flex-wrap:wrap',
      },
      component.layoutBuilder == null
          ? items
          : [component.layoutBuilder!(items)],
    );
  }
}
