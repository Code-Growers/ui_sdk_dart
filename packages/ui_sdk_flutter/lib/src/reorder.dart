import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'auto_scroll.dart';
import 'control.dart' show activationInput, activationSource;
import 'sortable_item.dart';
import 'drag_preview.dart';
import 'observation_choices.dart';

/// Render a reorderable column, row or wrapping grid. Supply [itemWithHandle]
/// to limit pointer and keyboard pickup to a handle within each row. Screen
/// readers don't always send keys to a handle, so pair it with Move up and
/// Move down buttons that call the controller's `move`.
class SdkReorderList extends _SortableList<ReorderMessage, ReorderController> {
  const SdkReorderList({
    super.key,
    required super.label,
    required super.controller,
    super.itemBuilder,
    super.itemWithHandle,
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
    required super.label,
    required super.controller,
    super.itemBuilder,
    super.itemWithHandle,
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
    extends StatefulWidget {
  const _SortableList({
    super.key,
    required this.label,
    required this.controller,
    this.itemBuilder,
    this.itemWithHandle,
    this.layoutBuilder,
    this.itemLabel,
    this.message,
    this.preview = false,
    this.autoScroll = true,
    this.scrollInset,
  }) : assert((itemBuilder == null) != (itemWithHandle == null));

  final String label;
  final C controller;
  final Widget Function(String key)? itemBuilder;
  final Widget Function(String key, Widget Function(Widget) handle)?
  itemWithHandle;
  final Widget Function(List<Widget> rows)? layoutBuilder;
  final String Function(String key)? itemLabel;
  final String Function(M message, String label)? message;
  final bool preview, autoScroll;
  final ViewportPadding? Function(ScrollPosition scroller)? scrollInset;
  @override
  State<_SortableList<M, C>> createState() => _ReorderState<M, C>();
}

class _ReorderState<M extends SortableMessage, C extends SortableController<M>>
    extends State<_SortableList<M, C>> {
  C get c => widget.controller;
  final rows = <String, SortableItem>{};
  String? focused, pressed;
  C? dragOwner;
  Offset origin = Offset.zero,
      pointer = Offset.zero,
      startTop = Offset.zero,
      translation = Offset.zero;
  late ReorderDragPosition position;
  CanvasPoint scrolled = (x: 0, y: 0);
  bool started = false, disposing = false;
  PointerMoveEvent? lastMove;
  SdkDragAutoScroller? scroll;
  DragPreview? preview;
  M? heard;
  String announcement = '';
  final focusWatch = SortableFocusWatch();

  Rect? bounds(String key) => sortableBounds(rows[key]?.boundary);

  Iterable<CanvasRect> boxes({bool stationary = false}) sync* {
    final moving = stationary ? c.draft?.keys.toSet() : null;
    for (final key in c.order) {
      if (moving?.contains(key) == true) continue;
      final r = bounds(key);
      if (r != null) {
        yield (left: r.left, top: r.top, right: r.right, bottom: r.bottom);
      }
    }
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
      String name(String key) =>
          widget.itemLabel?.call(key) ??
          choiceSearchLabel(rows[key]?.label.currentContext, key);
      final label = name(event.key);
      final parent = event is TreeReorderMessage ? event.parent : null;
      final description = event is TreeReorderMessage && parent != null
          ? event.describe(label, name(parent))
          : event.describe(label);
      announcement = widget.message?.call(event, label) ?? description;
    }
    setState(() {});
  }

  @override
  void didUpdateWidget(_SortableList<M, C> old) {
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
    final columns = c.orientation == ReorderOrientation.grid
        ? reorderGridColumns(boxes())
        : 1;
    final input = activationInput(event);
    final held = c.draft != null;
    if (withChangeSource(
      ChangeSource.keyboard,
      () => c.handleKey(key, name, rtl: rtl, columns: columns, input: input),
    )) {
      if (c.draft case final draft? when !held && !draft.pointer) {
        watchFocus(draft.key);
      }
      return KeyEventResult.handled;
    }
    if (!input.alt && !input.control && !input.meta) {
      final next = c.focusTarget(key, name, rtl: rtl, columns: columns);
      final target = rows[next]?.focus.currentContext;
      if (target != null) {
        Focus.of(target).requestFocus();
        return KeyEventResult.handled;
      }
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
    final rect = bounds(key);
    if (rect == null) return false;
    pressed = key;
    dragOwner = c;
    startTop = rect.topLeft;
    origin = pointer = event.position;
    position = ReorderDragPosition(
      box: (
        left: rect.left,
        top: rect.top,
        right: rect.right,
        bottom: rect.bottom,
      ),
      origin: (x: origin.dx, y: origin.dy),
    );
    scrolled = (x: 0, y: 0);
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
      if (widget.preview) {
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
            onScroll: (distances) {
              scrolled = distances.fold((
                x: 0,
                y: 0,
              ), (sum, each) => (x: sum.x + each.x, y: sum.y + each.y));
              place(key);
            },
          );
        }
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
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final others = boxes(stationary: true);
    final at = (x: pointer.dx, y: pointer.dy);
    c.placePointer(
      // A tree row goes by the pointer, which also picks its level.
      switch (c) {
        final ReorderController list => position.indexAt(
          others,
          at,
          list.orientation,
          index: list.order.indexOf(list.draft!.keys.first),
          rtl: rtl,
          scrolled: scrolled,
        ),
        _ => reorderDropIndex(others, at, c.orientation, rtl: rtl),
      },
      pointer.dx - origin.dx,
      rtl: rtl,
    );
    if (preview != null || c is TreeReorderController) return;
    void follow() {
      if (!mounted || !started || pressed != key) return;
      final r = bounds(key);
      if (r == null) return;
      final next = pointer - origin - (r.topLeft - startTop);
      if (next != translation) setState(() => translation = next);
    }

    follow();
    WidgetsBinding.instance.addPostFrameCallback((_) => follow());
  }

  void clearDrag() {
    pressed = null;
    dragOwner = null;
    started = false;
    lastMove = null;
    translation = Offset.zero;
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

  Widget row(String key, double? indent, TreeRowPosition? position) => rows
      .putIfAbsent(key, SortableItem.new)
      .build(
        key,
        enabled: c.disabled?.call(key) != true,
        itemBuilder: widget.itemBuilder,
        itemWithHandle: widget.itemWithHandle,
        semanticLabel: widget.itemLabel?.call(key),
        skipTraversal: focused != key,
        indent: indent,
        expanded: position?.expanded,
        semanticValue: position == null
            ? null
            : 'Level ${position.depth + 1}, position ${position.position} of ${position.total}',
        translation: pressed == key ? translation : Offset.zero,
        onFocusChange: (v) {
          if (v && mounted && !disposing && focused != key) {
            setState(() => focused = key);
          }
        },
        onKeyEvent: (node, event) => keyDown(key, node, event),
        start: (e) => start(key, e),
        move: (e) => move(key, e),
        end: (cancelled) => end(key, cancelled),
      );

  @override
  Widget build(BuildContext context) {
    final present = c.order.toSet();
    rows.removeWhere((key, _) => !present.contains(key));
    if (!present.contains(focused) || c.disabled?.call(focused!) == true) {
      focused = c.order
          .where((key) => c.disabled?.call(key) != true)
          .firstOrNull;
    }
    final tree = c is TreeReorderController ? c as TreeReorderController : null;
    final positions = tree?.positions;
    final items = [
      for (final key in c.order)
        row(
          key,
          tree == null ? null : positions![key]!.depth * tree.indent,
          positions?[key],
        ),
    ];
    final layout =
        widget.layoutBuilder?.call(items) ??
        switch (c.orientation) {
          ReorderOrientation.vertical => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: items,
          ),
          ReorderOrientation.horizontal => Row(
            mainAxisSize: MainAxisSize.min,
            children: items,
          ),
          ReorderOrientation.grid => Wrap(children: items),
        };
    return Semantics(
      container: true,
      role: SemanticsRole.list,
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
