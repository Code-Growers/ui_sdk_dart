// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'pointer_position.dart';
import 'announce.dart';
import 'auto_scroll.dart';
import 'dom_tree.dart' show typeaheadLabel;
import 'drag_preview.dart';
import 'drag_session.dart';
import 'drag_focus.dart';
import 'input_source.dart';

/// Render a sortable list or wrapping grid. Space or Enter picks up and drops
/// a row. Arrow keys move the held block, and Escape puts it back.
class SdkReorderList extends _SortableList<ReorderMessage, ReorderController> {
  const SdkReorderList({
    super.key,
    required super.id,
    required super.label,
    required super.controller,
    required super.itemBuilder,
    super.handleSelector,
    super.layoutBuilder,
    super.itemLabel,
    super.message,
    super.preview,
    super.autoScroll,
    super.scrollInset,
  });
}

/// A sortable outline with a drag handle or whole-row pickup. Moving a row
/// carries its descendants and sideways dragging changes its nesting level.
class SdkReorderTree
    extends _SortableList<TreeReorderMessage, TreeReorderController> {
  const SdkReorderTree({
    super.key,
    required super.id,
    required super.label,
    required super.controller,
    required super.itemBuilder,
    super.handleSelector,
    super.layoutBuilder,
    super.itemLabel,
    super.message,
    super.preview,
    super.autoScroll,
    super.scrollInset,
  });
}

abstract class _SortableList<
  M extends SortableMessage,
  C extends SortableController<M>
>
    extends StatefulComponent {
  const _SortableList({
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
  final C controller;
  final Component Function(String key) itemBuilder;
  final Component Function(List<Component> rows)? layoutBuilder;
  final String Function(String key)? itemLabel;
  final String Function(M message, String label)? message;

  /// Restricts drag initiation to descendants matching this CSS selector.
  ///
  /// Screen readers don't always send keys to a handle: NVDA's browse mode
  /// and VoiceOver's VO+Space turn Space into a click. Pair a handle with
  /// Move up and Move down buttons that call the controller's `move`.
  final String? handleSelector;
  final bool preview, autoScroll;
  final ViewportPadding? Function(web.Element scroller)? scrollInset;
  @override
  State<_SortableList<M, C>> createState() => _ReorderState<M, C>();
}

class _ReorderState<M extends SortableMessage, C extends SortableController<M>>
    extends State<_SortableList<M, C>> {
  C get c => component.controller;
  final rows = <String, GlobalNodeKey<web.HTMLElement>>{};
  web.HTMLElement? row(String key) => rows[key]?.currentNode;
  String? focused, pressed;
  C? dragOwner;
  late CanvasPoint origin, pointer, offset;
  late ReorderDragPosition position;
  CanvasPoint scrolled = (x: 0, y: 0);
  web.PointerEvent? lastMove;
  DragPreview? preview;
  SdkDragAutoScroller? scroll;
  int? frame;
  bool started = false, tabbing = false;
  M? heard;
  String? watching;
  void Function()? unwatchFocus;
  late final drag = DomDragSession(move: move, end: end, thresholded: true);

  CanvasRect boxOf(web.Element el) {
    final r = el.getBoundingClientRect();
    return (left: r.left, top: r.top, right: r.right, bottom: r.bottom);
  }

  Iterable<CanvasRect> boxes({bool stationary = false}) sync* {
    final moving = stationary ? c.draft?.keys.toSet() : null;
    for (final key in c.order) {
      final el = row(key);
      if (el == null || moving?.contains(key) == true) continue;
      yield boxOf(el);
    }
  }

  @override
  void initState() {
    super.initState();
    heard = c.message;
    if (rendersOnClient(context)) c.addListener(changed);
  }

  void changed() {
    if (!mounted) return;
    if (watching != null && c.draft?.key != watching) stopWatchingFocus();
    if (kIsWeb) {
      final event = c.message;
      if (event != null && !identical(event, heard)) {
        heard = event;
        final el = row(event.key);
        String name(String key) =>
            component.itemLabel?.call(key) ?? typeaheadLabel(row(key), key);
        final label = name(event.key);
        final parent = event is TreeReorderMessage ? event.parent : null;
        final description = event is TreeReorderMessage && parent != null
            ? event.describe(label, name(parent))
            : event.describe(label);
        announce(
          component.message?.call(event, label) ?? description,
          priority: AnnouncePriority.assertive,
          document: el?.ownerDocument,
        );
        if (!tabbing && !started && el != null) retainFocus(event.key, el);
      }
      if (started && c.draft?.key != pressed) drag.cancel();
    }
    setState(() {});
  }

  /// A keyboard move goes back when focus lands outside its item, as Tab does.
  void watchFocus(String key) {
    unwatchFocus?.call();
    final el = row(key);
    if (el == null) return;
    watching = key;
    unwatchFocus = watchDragFocus(el, () => row(key), () {
      unwatchFocus = watching = null;
      final draft = c.draft;
      if (draft?.key == key && !draft!.pointer) c.cancel();
    });
  }

  void stopWatchingFocus() {
    unwatchFocus?.call();
    unwatchFocus = watching = null;
  }

  void retainFocus(String key, web.HTMLElement el) {
    final restore = keepDragFocus(el, () => row(key));
    if (restore != null) {
      context.binding.addPostFrameCallback(() {
        if (mounted) restore();
      });
    }
  }

  void keyDown(String key, web.KeyboardEvent event) {
    if (event.defaultPrevented) return;
    final el = row(key)!;
    final target = event.target as web.Element?;
    if (target != el &&
        c.draft == null &&
        (component.handleSelector == null ||
            target?.closest(component.handleSelector!) == null)) {
      return;
    }
    final rtl = web.window.getComputedStyle(el).direction == 'rtl';
    final columns = c.orientation == ReorderOrientation.grid
        ? reorderGridColumns(boxes())
        : 1;
    tabbing = event.key == 'Tab';
    final held = c.draft != null;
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
      if (c.draft case final draft? when !held && !draft.pointer) {
        watchFocus(draft.key);
      }
      if (!keepsBrowserDefault(event, held: held)) event.preventDefault();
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
      origin = pointer = (x: e.viewportX, y: e.viewportY);
      offset = (x: node.offsetLeft.toDouble(), y: node.offsetTop.toDouble());
      position = ReorderDragPosition(box: boxOf(node), origin: origin);
      scrolled = (x: 0, y: 0);
      return true;
    });
  }

  bool move(web.PointerEvent e) {
    final key = pressed;
    if (key == null) return false;
    pointer = (x: e.viewportX, y: e.viewportY);
    if (!started) {
      if (!isDrag(pointer.x - origin.x, pointer.y - origin.y)) return false;
      final node = row(key);
      if (node == null || !c.grab(key, pointer: true)) return false;
      started = true;
      try {
        capturePointer(node, e.pointerId);
      } catch (_) {
        /* Synthetic pointer. */
      }
      if (component.preview) {
        preview = bindDragPreview(node, origin);
        final copy = preview!.element;
        copy.removeAttribute('data-moving');
        copy.removeAttribute('data-dragging');
        if (c.draft!.keys.length > 1) {
          copy.setAttribute('data-drag-count', '${c.draft!.keys.length}');
        }
        if (component.autoScroll) {
          scroll = SdkDragAutoScroller(
            ignore: () => row(key),
            inset: component.scrollInset,
            onScroll: (distances) {
              scrolled = distances.fold((
                x: 0,
                y: 0,
              ), (sum, each) => (x: sum.x + each.x, y: sum.y + each.y));
              place();
            },
          );
        }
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
    final others = boxes(stationary: true);
    c.placePointer(
      // A tree row goes by the pointer, which also picks its level.
      switch (c) {
        final ReorderController list => position.indexAt(
          others,
          pointer,
          list.orientation,
          index: list.order.indexOf(list.draft!.keys.first),
          rtl: rtl,
          scrolled: scrolled,
        ),
        _ => reorderDropIndex(others, pointer, c.orientation, rtl: rtl),
      },
      pointer.x - origin.x,
      rtl: rtl,
    );
    if (preview == null && c is! TreeReorderController) {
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
    if (event != null && el?.hasPointerCapture(event.pointerId) == true) {
      el!.releasePointerCapture(event.pointerId);
    }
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
  void didUpdateComponent(_SortableList<M, C> old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(changed);
      stopWatchingFocus();
      if (kIsWeb) drag.cancel();
      old.controller.cancel();
      heard = c.message;
      if (rendersOnClient(context)) c.addListener(changed);
    }
  }

  @override
  void dispose() {
    c.removeListener(changed);
    stopWatchingFocus();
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
    final tree = c is TreeReorderController ? c as TreeReorderController : null;
    final positions = tree?.positions;
    final items = [
      for (final key in order)
        div(
          key: rows.putIfAbsent(key, GlobalNodeKey.new),
          attributes: {
            'role': tree == null ? 'listitem' : 'treeitem',
            if (positions?[key] case final position?) ...{
              'aria-level': '${position.depth + 1}',
              'aria-posinset': '${position.position}',
              'aria-setsize': '${position.total}',
              if (position.expanded != null)
                'aria-expanded': '${position.expanded}',
            },
            'data-reorder-item': key,
            'tabindex': focused == key ? '0' : '-1',
            if (c.disabled?.call(key) == true) 'aria-disabled': 'true',
            if (c.draft?.keys.contains(key) == true) 'data-moving': '',
            if (c.draft?.pointer == true && c.draft!.keys.contains(key))
              'data-dragging': '',
            if (component.itemLabel != null)
              'aria-label': component.itemLabel!(key),
            'style':
                '${component.handleSelector == null ? 'touch-action:none;' : ''}${tree == null ? '' : 'padding-inline-start:${positions![key]!.depth * tree.indent}px;'}translate:var(--drag-x,0px) var(--drag-y,0px)',
          },
          events: {
            'focusin': (_) {
              if (focused != key) setState(() => focused = key);
            },
            'keydown': (e) {
              if (isKeyEvent(e)) keyDown(key, e as web.KeyboardEvent);
            },
            'pointerdown': (e) => press(key, e as web.PointerEvent),
          },
          [component.itemBuilder(key)],
        ),
    ];
    return div(
      id: component.id,
      attributes: {
        'role': tree == null ? 'list' : 'tree',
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
