import 'input_event.dart' show isKeyEvent;

import 'client_render.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'pointer_position.dart';
import 'announce.dart';
import 'auto_scroll.dart';
import 'dom_tree.dart' show typeaheadLabel;
import 'drag_focus.dart';
import 'drag_preview.dart';
import 'drag_session.dart';
import 'input_source.dart';

/// A board whose items can move within or between lists using pointer or keyboard.
class SdkTransferBoard extends StatefulComponent {
  const SdkTransferBoard({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    required this.itemBuilder,
    this.listBuilder,
    this.boardBuilder,
    this.itemLabel,
    this.listLabel,
    this.message,
    this.handleSelector,
    this.autoScroll = true,
    this.scrollInset,
  });
  final String id, label;
  final TransferController controller;
  final Component Function(String key) itemBuilder;
  final Component Function(String list, List<Component> rows)? listBuilder;
  final Component Function(List<Component> lists)? boardBuilder;
  final String Function(String key)? itemLabel, listLabel;
  final String Function(TransferMessage event, String item, String list)?
  message;
  final String? handleSelector;
  final bool autoScroll;
  final ViewportPadding? Function(web.Element scroller)? scrollInset;

  @override
  State<SdkTransferBoard> createState() => _TransferState();
}

class _TransferState extends State<SdkTransferBoard> {
  TransferController get c => component.controller;
  final rows = <String, GlobalNodeKey<web.HTMLElement>>{};
  final columns = <String, GlobalNodeKey<web.HTMLElement>>{};
  web.HTMLElement? row(String key) => rows[key]?.currentNode;
  String? pressed;
  TransferController? owner;
  late CanvasPoint origin, pointer;
  web.PointerEvent? lastMove;
  DragPreview? preview;
  SdkDragAutoScroller? scroll;
  void Function()? grabbedFocus;
  bool tabbing = false;
  TransferMessage? heard;
  String? watching;
  void Function()? unwatchFocus;
  late final drag = DomDragSession(move: move, end: end, thresholded: true);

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
      if (event != null && event != heard) {
        heard = event;
        final el = row(event.key);
        final item =
            component.itemLabel?.call(event.key) ??
            typeaheadLabel(el, event.key);
        final list = component.listLabel?.call(event.list) ?? event.list;
        announce(
          component.message?.call(event, item, list) ??
              event.describe(item, list),
          priority: AnnouncePriority.assertive,
          document: el?.ownerDocument,
        );
        final focus = keepDragFocus(el, () => row(event.key));
        if (event.type == ReorderEvent.grab) grabbedFocus = focus;
        if (!tabbing &&
            (preview == null ||
                event.type == ReorderEvent.drop ||
                event.type == ReorderEvent.cancel)) {
          final restore = focus ?? grabbedFocus;
          if (restore != null) {
            context.binding.addPostFrameCallback(() {
              if (mounted) restore();
            });
          }
        }
        if (event.type == ReorderEvent.drop ||
            event.type == ReorderEvent.cancel) {
          grabbedFocus = null;
        }
      }
      if (preview != null && c.draft?.key != pressed) drag.cancel();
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
      if (draft?.key != key || draft!.pointer) return;
      // Focus stays where it went.
      grabbedFocus = null;
      c.cancel();
    });
  }

  void stopWatchingFocus() {
    unwatchFocus?.call();
    unwatchFocus = watching = null;
  }

  bool isHandle(String key, web.Element? target) {
    final node = row(key);
    if (node == null || target?.closest('[data-transfer-item]') != node) {
      return false;
    }
    final selector = component.handleSelector;
    return selector == null || node.contains(target?.closest(selector));
  }

  void keyDown(String key, web.KeyboardEvent e) {
    if (e.defaultPrevented) return;
    final el = row(key)!;
    final target = e.target as web.Element?;
    if (c.draft == null &&
        target != el &&
        (component.handleSelector == null || !isHandle(key, target))) {
      return;
    }
    tabbing = e.key == 'Tab';
    final held = c.draft != null;
    try {
      final handled = InputSource.run(
        e,
        () => c.handleKey(
          key,
          e.key,
          rtl: web.window.getComputedStyle(el).direction == 'rtl',
          input: InputSource.actionInput(e),
        ),
      );
      if (handled) {
        if (c.draft case final draft? when !held && !draft.pointer) {
          watchFocus(draft.key);
        }
        if (!keepsBrowserDefault(e, held: held)) e.preventDefault();
        e.stopPropagation();
      }
    } finally {
      tabbing = false;
    }
  }

  void press(String key, web.PointerEvent e) {
    if (!isHandle(key, e.target as web.Element?)) return;
    drag.start(e, () {
      if (c.draft != null || c.disabled?.call(key) == true) return false;
      pressed = key;
      owner = c;
      origin = (x: e.viewportX, y: e.viewportY);
      return true;
    });
  }

  bool move(web.PointerEvent e) {
    final key = pressed;
    if (key == null) return false;
    pointer = (x: e.viewportX, y: e.viewportY);
    if (preview == null) {
      if (!isDrag(pointer.x - origin.x, pointer.y - origin.y)) return false;
      final el = row(key);
      if (el == null) return false;
      final before = el.getBoundingClientRect();
      if (!c.grab(key, pointer: true)) return false;
      // A gathered group can move the item before the copy is taken, so the
      // copy starts from where the item is now and stays under the pointer.
      final now = row(key) ?? el, after = now.getBoundingClientRect();
      preview = bindDragPreview(now, (
        x: origin.x + after.left - before.left,
        y: origin.y + after.top - before.top,
      ));
      final copy = preview!.element
        ..removeAttribute('data-moving')
        ..removeAttribute('data-dragging');
      final count = c.draft?.keys.length ?? 1;
      if (count > 1) {
        copy.setAttribute('data-drag-count', '$count');
        copy.style.setProperty('--drag-count', '$count');
      }
      if (component.autoScroll) {
        scroll = SdkDragAutoScroller(
          ignore: () => row(key),
          inset: component.scrollInset,
          onScroll: (_) => place(),
        );
      }
    }
    e.preventDefault();
    lastMove = e;
    preview!.move(pointer.x, pointer.y);
    scroll?.update(pointer.x, pointer.y);
    place();
    return true;
  }

  CanvasRect bounds(web.Element el) {
    final r = el.getBoundingClientRect();
    return (left: r.left, top: r.top, right: r.right, bottom: r.bottom);
  }

  void place() {
    final key = pressed;
    if (preview == null || key == null || c.draft?.key != key) return;
    final to = transferListAt({
      for (final entry in columns.entries)
        if (entry.value.currentNode case final el? when el.isConnected)
          entry.key: bounds(el),
    }, pointer);
    if (to == null || !c.lists.containsKey(to)) return;
    final moving = c.draft!.keys.toSet();
    final others = [
      for (final other in c.lists[to]!)
        if (!moving.contains(other)) other,
    ];
    // A list may render only the items in view, so the place among those maps
    // back to the whole list.
    final shown = [
      for (final (i, other) in others.indexed)
        if (row(other) case final el? when el.isConnected) (i, bounds(el)),
    ];
    final at = reorderDropIndex(
      [for (final (_, box) in shown) box],
      pointer,
      ReorderOrientation.vertical,
    );
    c.moveTo(to, at > 0 ? shown[at - 1].$1 + 1 : shown.firstOrNull?.$1 ?? 0);
  }

  void end(bool cancelled) {
    final held = owner, key = pressed, event = lastMove;
    preview?.remove();
    preview = null;
    scroll?.stop();
    scroll = null;
    pressed = null;
    owner = null;
    lastMove = null;
    if (event == null || held == null || held.draft?.key != key) return;
    if (cancelled) {
      held.cancel();
    } else {
      InputSource.run(
        event,
        () => held.drop(input: InputSource.actionInput(event)),
      );
    }
  }

  @override
  void didUpdateComponent(SdkTransferBoard old) {
    super.didUpdateComponent(old);
    if (old.controller == c) return;
    old.controller.removeListener(changed);
    stopWatchingFocus();
    if (kIsWeb) drag.cancel();
    old.controller.cancel();
    grabbedFocus = null;
    heard = c.message;
    if (rendersOnClient(context)) c.addListener(changed);
  }

  @override
  void dispose() {
    c.removeListener(changed);
    stopWatchingFocus();
    if (kIsWeb) drag.dispose();
    c.cancel();
    super.dispose();
  }

  Component item(String key) => div(
    key: rows.putIfAbsent(key, GlobalNodeKey.new),
    attributes: {
      'role': 'listitem',
      'data-transfer-item': key,
      'tabindex': c.disabled?.call(key) == true ? '-1' : '0',
      if (c.disabled?.call(key) == true) 'aria-disabled': 'true',
      if (component.itemLabel != null) 'aria-label': component.itemLabel!(key),
      if (c.moving(key)) 'data-moving': '',
      if (c.dragging(key)) 'data-dragging': '',
      if (component.handleSelector == null) 'style': 'touch-action:none',
    },
    events: {
      'keydown': (e) {
        if (isKeyEvent(e)) keyDown(key, e as web.KeyboardEvent);
      },
      'pointerdown': (e) => press(key, e as web.PointerEvent),
    },
    [component.itemBuilder(key)],
  );

  @override
  Component build(BuildContext context) {
    final lists = c.lists;
    columns.removeWhere((k, _) => !lists.containsKey(k));
    final keys = lists.values.expand((items) => items).toSet();
    rows.removeWhere((k, _) => !keys.contains(k));
    final children = <Component>[];
    for (final entry in lists.entries) {
      final list = entry.key, items = entry.value.map(item).toList();
      children.add(
        div(
          key: columns.putIfAbsent(list, GlobalNodeKey.new),
          attributes: {
            'role': 'list',
            'data-transfer-list': list,
            if (component.listBuilder == null)
              'style': 'min-inline-size:48px;min-block-size:48px',
            'aria-label': component.listLabel?.call(list) ?? list,
          },
          component.listBuilder == null
              ? items
              : [component.listBuilder!(list, items)],
        ),
      );
    }
    return div(
      id: component.id,
      attributes: {
        'role': 'group',
        'aria-label': component.label,
        if (component.boardBuilder == null) 'style': 'display:flex',
      },
      component.boardBuilder == null
          ? children
          : [component.boardBuilder!(children)],
    );
  }
}
