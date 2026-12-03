
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'auto_scroll.dart';
import 'control.dart' show activationInput, activationSource;
import 'direct_drag.dart';
import 'drag_preview.dart';
import 'observation_choices.dart';

/// Render a reorderable column, row or wrapping grid. Supply [itemWithHandle]
/// to limit pointer and keyboard pickup to a handle within each row.
class SdkReorderList extends StatefulWidget {
  const SdkReorderList({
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
  final ReorderController controller;
  final Widget Function(String key)? itemBuilder;
  final Widget Function(String key, Widget Function(Widget) handle)?
  itemWithHandle;
  final Widget Function(List<Widget> rows)? layoutBuilder;
  final String Function(String key)? itemLabel;
  final String Function(ReorderMessage message, String label)? message;
  final bool preview, autoScroll;
  final ViewportPadding? Function(ScrollPosition scroller)? scrollInset;
  @override
  State<SdkReorderList> createState() => _ReorderState();
}

class _RowKeys {
  final boundary = GlobalKey(), label = GlobalKey(), hit = GlobalKey();
  final focus = GlobalKey();
}

class _ReorderState extends State<SdkReorderList> {
  ReorderController get c => widget.controller;
  final rows = <String, _RowKeys>{};
  String? focused, pressed;
  ReorderController? dragOwner;
  Offset origin = Offset.zero,
      pointer = Offset.zero,
      startTop = Offset.zero,
      translation = Offset.zero;
  bool started = false, disposing = false;
  PointerMoveEvent? lastMove;
  SdkDragAutoScroller? scroll;
  DragPreview? preview;
  ReorderMessage? heard;
  String announcement = '';

  Rect? bounds(String key) {
    final box = rows[key]?.boundary.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
  }

  Iterable<CanvasRect> boxes({bool stationary = false}) sync* {
    final moving = stationary ? c.draft?.keys.toSet() : null;
    for (final key in c.order) {
      if (moving?.contains(key) == true) continue;
      final r = bounds(key);
      if (r != null)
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
    if (disposing) return;
    if (started && c.draft?.key != pressed) clearDrag();
    final event = c.message;
    if (event != null && !identical(event, heard)) {
      heard = event;
      final name =
          widget.itemLabel?.call(event.key) ??
          choiceSearchLabel(rows[event.key]?.label.currentContext, event.key);
      announcement = widget.message?.call(event, name) ?? event.describe(name);
    }
    setState(() {});
  }

  @override
  void didUpdateWidget(SdkReorderList old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(changed);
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
    clearDrag();
    c.cancel();
    super.dispose();
  }

  KeyEventResult keyDown(String key, FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !node.hasPrimaryFocus && c.draft == null)
      return KeyEventResult.ignored;
    final k = event.logicalKey;
    // The active drag recognizer handles Escape, including during pointer capture.
    if (started && k == LogicalKeyboardKey.escape) {
      end(key, true);
      return KeyEventResult.handled;
    }
    final name = switch (k) {
      LogicalKeyboardKey.space => ' ',
      LogicalKeyboardKey.enter => 'Enter',
      LogicalKeyboardKey.escape => 'Escape',
      LogicalKeyboardKey.tab => 'Tab',
      LogicalKeyboardKey.home => 'Home',
      LogicalKeyboardKey.end => 'End',
      _ => dragArrow(k) ?? event.character ?? k.keyLabel,
    };
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final columns = c.orientation == ReorderOrientation.grid
        ? reorderGridColumns(boxes())
        : 1;
    final input = activationInput(event);
    if (withChangeSource(
      ChangeSource.keyboard,
      () => c.handleKey(key, name, rtl: rtl, columns: columns, input: input),
    ))
      return KeyEventResult.handled;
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

  bool start(String key, PointerDownEvent event) {
    if (pressed != null || c.draft != null || c.disabled?.call(key) == true)
      return false;
    final rect = bounds(key);
    if (rect == null) return false;
    pressed = key;
    dragOwner = c;
    startTop = rect.topLeft;
    origin = pointer = event.position;
    return true;
  }

  bool move(String key, PointerMoveEvent event) {
    if (pressed != key) return false;
    pointer = event.position;
    if (!started) {
      final delta = pointer - origin;
      if (delta.dx.abs() < 3 && delta.dy.abs() < 3) return false;
      if (!c.grab(key, pointer: true)) return false;
      started = true;
      if (widget.preview) {
        preview = bindDragPreview(rows[key]!.boundary.currentContext!, (
          x: origin.dx,
          y: origin.dy,
        ));
        if (widget.autoScroll)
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
    c.moveTo(
      reorderDropIndex(
        boxes(stationary: true),
        (x: pointer.dx, y: pointer.dy),
        c.orientation,
        rtl: Directionality.of(context) == TextDirection.rtl,
      ),
    );
    if (preview != null) return;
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

  Widget row(String key) {
    final keys = rows.putIfAbsent(key, _RowKeys.new);
    final enabled = c.disabled?.call(key) != true;
    Widget handle(Widget child) => Focus(
      canRequestFocus: enabled,
      skipTraversal: focused != key,
      onKeyEvent: (node, event) => keyDown(key, node, event),
      onFocusChange: (v) {
        if (v && mounted && !disposing && focused != key)
          setState(() => focused = key);
      },
      child: KeyedSubtree(
        key: keys.focus,
        child: DirectDragSurface(
          start: (e) => start(key, e),
          move: (e) => move(key, e),
          end: (cancelled) => end(key, cancelled),
          child: child,
        ),
      ),
    );
    final Widget content;
    if (widget.itemWithHandle case final builder?) {
      content = KeyedSubtree(key: keys.label, child: builder(key, handle));
    } else {
      content = handle(
        KeyedSubtree(key: keys.label, child: widget.itemBuilder!(key)),
      );
    }
    return RepaintBoundary(
      key: keys.boundary,
      child: IgnorePointer(
        key: keys.hit,
        ignoring: false,
        child: Transform.translate(
          offset: pressed == key ? translation : Offset.zero,
          child: Semantics(
            container: true,
            role: SemanticsRole.listItem,
            enabled: enabled,
            label: widget.itemLabel?.call(key),
            child: content,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final present = c.order.toSet();
    rows.removeWhere((key, _) => !present.contains(key));
    if (!present.contains(focused) || c.disabled?.call(focused!) == true) {
      focused = c.order
          .where((key) => c.disabled?.call(key) != true)
          .firstOrNull;
    }
    final items = c.order.map(row).toList();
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
