import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'auto_scroll.dart';
import 'control.dart' show activationInput, activationSource;
import 'sortable_item.dart';
import 'drag_preview.dart';
import 'observation_choices.dart';

/// A board with keyboard and pointer transfers between lists. The board and
/// each list accept custom layout builders, including scrollable containers.
class SdkTransferBoard extends StatefulWidget {
  const SdkTransferBoard({
    super.key,
    required this.label,
    required this.controller,
    this.itemBuilder,
    this.itemWithHandle,
    this.boardBuilder,
    this.listBuilder,
    this.listLabel,
    this.itemLabel,
    this.message,
    this.autoScroll = true,
    this.scrollInset,
  }) : assert((itemBuilder == null) != (itemWithHandle == null));

  final String label;
  final TransferController controller;
  final Widget Function(String key)? itemBuilder;
  final Widget Function(String key, Widget Function(Widget) handle)?
  itemWithHandle;
  final Widget Function(List<Widget> lists)? boardBuilder;
  final Widget Function(String list, List<Widget> items)? listBuilder;
  final String Function(String list)? listLabel;
  final String Function(String key)? itemLabel;
  final String Function(TransferMessage message, String label, String list)?
  message;
  final bool autoScroll;
  final ViewportPadding? Function(ScrollPosition scroller)? scrollInset;
  @override
  State<SdkTransferBoard> createState() => _TransferState();
}

class _TransferState extends State<SdkTransferBoard> {
  TransferController get c => widget.controller;
  final rows = <String, SortableItem>{};
  final columns = <String, GlobalKey>{};
  String? pressed;
  TransferController? dragOwner;
  Offset origin = Offset.zero, pointer = Offset.zero;
  bool started = false, disposing = false;
  PointerMoveEvent? lastMove;
  SdkDragAutoScroller? scroll;
  DragPreview? preview;
  TransferMessage? heard;
  String announcement = '';
  final focusWatch = SortableFocusWatch();

  CanvasRect? box(GlobalKey? key) {
    final r = sortableBounds(key);
    return r == null
        ? null
        : (left: r.left, top: r.top, right: r.right, bottom: r.bottom);
  }

  @override
  void initState() {
    super.initState();
    heard = c.message;
    c.addListener(changed);
  }

  void changed() {
    if (disposing) return;
    if (focusWatch.key != null && c.draft?.key != focusWatch.key) {
      focusWatch.stop();
    }
    if (started && c.draft?.key != pressed) clearDrag();
    final event = c.message;
    if (event != null && !identical(event, heard)) {
      heard = event;
      final name =
          widget.itemLabel?.call(event.key) ??
          choiceSearchLabel(rows[event.key]?.label.currentContext, event.key);
      final list = widget.listLabel?.call(event.list) ?? event.list;
      announcement =
          widget.message?.call(event, name, list) ?? event.describe(name, list);
    }
    setState(() {});
  }

  @override
  void didUpdateWidget(SdkTransferBoard old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(changed);
      focusWatch.stop();
      clearDrag();
      old.controller.cancel();
      heard = c.message;
      announcement = '';
      c.addListener(changed);
    }
  }

  @override
  void dispose() {
    disposing = true;
    c.removeListener(changed);
    focusWatch.stop();
    clearDrag();
    c.cancel();
    super.dispose();
  }

  KeyEventResult keyDown(String key, FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !node.hasPrimaryFocus && c.draft == null) {
      return KeyEventResult.ignored;
    }
    final k = event.logicalKey;
    // The active drag recognizer handles Escape, including during pointer capture.
    if (started && k == LogicalKeyboardKey.escape) {
      end(key, true);
      return KeyEventResult.handled;
    }
    final name = sortableKey(event);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final input = activationInput(event);
    final held = c.draft != null;
    if (withChangeSource(
      ChangeSource.keyboard,
      () => c.handleKey(key, name, rtl: rtl, input: input),
    )) {
      if (c.draft case final draft? when !held && !draft.pointer) {
        watchFocus(draft.key);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// A keyboard move goes back when focus lands outside its item.
  void watchFocus(String key) {
    final item = rows[key];
    if (item == null) return;
    focusWatch.watch(key, item.boundary, () {
      final draft = c.draft;
      if (draft?.key == key && !draft!.pointer) c.cancel();
    });
  }

  bool start(String key, PointerDownEvent event) {
    if (pressed != null || c.draft != null || c.disabled?.call(key) == true) {
      return false;
    }
    if (box(rows[key]?.boundary) == null) return false;
    pressed = key;
    dragOwner = c;
    origin = pointer = event.position;
    return true;
  }

  bool move(String key, PointerMoveEvent event) {
    if (pressed != key) return false;
    pointer = event.position;
    if (!started) {
      final delta = pointer - origin;
      if (!isDrag(delta.dx, delta.dy)) return false;
      if (!c.grab(key, pointer: true)) return false;
      started = true;
      preview = bindDragPreview(rows[key]!.boundary.currentContext!, (
        x: origin.dx,
        y: origin.dy,
      ));
      if (widget.autoScroll) {
        scroll = SdkDragAutoScroller(
          context: context,
          inset: widget.scrollInset,
          ignore: () =>
              rows[key]?.hit.currentContext?.findRenderObject()
                  as RenderIgnorePointer?,
          onScroll: (_) => place(key),
        );
      }
    }
    lastMove = event;
    preview?.move(pointer.dx, pointer.dy);
    scroll?.update(pointer.dx, pointer.dy);
    place(key);
    return true;
  }

  void place(String key) {
    if (!started || pressed != key || c.draft?.key != key) return;
    final to = transferListAt(
      {
        for (final entry in columns.entries)
          if (box(entry.value) case final r?) entry.key: r,
      },
      (x: pointer.dx, y: pointer.dy),
    );
    if (to == null || !c.lists.containsKey(to)) return;
    final moving = c.draft!.keys.toSet();
    final others = [
      for (final other in c.lists[to]!)
        if (!moving.contains(other)) other,
    ];
    // A list may build only the items in view, so the place among those maps
    // back to the whole list.
    final shown = [
      for (final (i, other) in others.indexed)
        if (box(rows[other]?.boundary) case final r?) (i, r),
    ];
    final at = reorderDropIndex(
      [for (final (_, r) in shown) r],
      (x: pointer.dx, y: pointer.dy),
      ReorderOrientation.vertical,
    );
    c.moveTo(to, at > 0 ? shown[at - 1].$1 + 1 : shown.firstOrNull?.$1 ?? 0);
  }

  void clearDrag() {
    pressed = null;
    dragOwner = null;
    started = false;
    lastMove = null;
    scroll?.stop();
    scroll = null;
    preview?.remove();
    preview = null;
  }

  void end(String key, bool cancelled) {
    if (pressed != key) return;
    final owner = dragOwner, event = lastMove, wasStarted = started;
    clearDrag();
    if (!wasStarted || owner == null || owner.draft?.key != key) return;
    if (cancelled || event == null) {
      owner.cancel();
    } else {
      withChangeSource(
        activationSource(event.kind),
        () => owner.drop(input: activationInput(event)),
      );
    }
  }

  Widget row(String key) => rows
      .putIfAbsent(key, SortableItem.new)
      .build(
        key,
        enabled: c.disabled?.call(key) != true,
        itemBuilder: widget.itemBuilder,
        itemWithHandle: widget.itemWithHandle,
        semanticLabel: widget.itemLabel?.call(key),
        onKeyEvent: (node, event) => keyDown(key, node, event),
        start: (e) => start(key, e),
        move: (e) => move(key, e),
        end: (cancelled) => end(key, cancelled),
      );

  @override
  Widget build(BuildContext context) {
    final lists = c.lists;
    columns.removeWhere((k, _) => !lists.containsKey(k));
    final keys = lists.values.expand((items) => items).toSet();
    rows.removeWhere((k, _) => !keys.contains(k));
    final children = <Widget>[];
    for (final entry in lists.entries) {
      final list = entry.key, items = entry.value.map(row).toList();
      children.add(
        Semantics(
          key: columns.putIfAbsent(list, GlobalKey.new),
          container: true,
          explicitChildNodes: true,
          role: SemanticsRole.list,
          label: widget.listLabel?.call(list) ?? list,
          child:
              widget.listBuilder?.call(list, items) ??
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: Column(mainAxisSize: MainAxisSize.min, children: items),
              ),
        ),
      );
    }
    final layout =
        widget.boardBuilder?.call(children) ??
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.label,
      child: Stack(
        children: [
          layout,
          Positioned(
            left: 0,
            top: 0,
            child: Semantics(
              container: true,
              liveRegion: true,
              label: announcement,
              child: const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}
