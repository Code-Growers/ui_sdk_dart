import 'package:flutter/gestures.dart' show HitTestResult;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'direct_drag.dart';

/// Reveals measured action trays by dragging the content or using the arrow
/// keys. Share a controller among the rows that should close one another.
class SdkSwipeRow<K extends Object> extends StatefulWidget {
  const SdkSwipeRow({
    super.key,
    required this.controller,
    required this.rowKey,
    required this.child,
    this.startActions,
    this.endActions,
    this.disabled = false,
    this.label,
    this.focusNode,
  });
  final SwipeActionsController<K> controller;
  final K rowKey;
  final Widget child;
  final Widget? startActions, endActions;
  final bool disabled;
  final String? label;
  final FocusNode? focusNode;

  @override
  State<SdkSwipeRow<K>> createState() => _SwipeRowState<K>();
}

class _SwipeRowState<K extends Object> extends State<SdkSwipeRow<K>> {
  final root = GlobalKey(), ownFocus = FocusNode();
  final trays = {for (final side in SwipeSide.values) side: GlobalKey()};
  final trayFocus = {
    for (final side in SwipeSide.values)
      side: FocusNode(canRequestFocus: false, skipTraversal: true),
  };
  SwipeActionsController<K> get c => widget.controller;
  K get row => widget.rowKey;
  FocusNode get focus => widget.focusNode ?? ownFocus;
  SwipeSide? get shown => c.open?.key == row ? c.open!.side : null;
  void Function()? unbind;
  SwipeDrag<K>? drag;
  bool rtl = false;
  SwipeSide? renderedSide;
  double x = 0;
  bool measuring = false, watchingOutside = false;

  void watchOutside(bool watch) {
    if (watchingOutside == watch) return;
    watchingOutside = watch;
    final router = WidgetsBinding.instance.pointerRouter;
    if (watch) {
      router.addGlobalRoute(outside);
    } else {
      router.removeGlobalRoute(outside);
    }
  }

  void outside(PointerEvent e) {
    if (e is! PointerDownEvent ||
        drag != null ||
        shown == null ||
        e.viewId != View.of(context).viewId) {
      return;
    }
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, e.position, e.viewId);
    final box = root.currentContext?.findRenderObject();
    if (!result.path.any((entry) => entry.target == box)) c.close();
  }

  double width(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size.width : 0;
  }

  SwipeRowGeometry measure() => (
    width: width(root),
    start: width(trays[SwipeSide.start]!),
    end: width(trays[SwipeSide.end]!),
    rtl: rtl,
  );

  List<FocusNode> actions(SwipeSide side) => trayFocus[side]!
      .traversalDescendants
      .where((node) => !node.skipTraversal && node.canRequestFocus)
      .toList();
  void focusAction(SwipeSide side, int index) {
    final target = actions(side).elementAtOrNull(index);
    if (target != null) {
      target.requestFocus();
      return;
    }
    // A newly opened tray excludes focus until its next render.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && shown == side) {
        actions(side).elementAtOrNull(index)?.requestFocus();
      }
    });
  }

  void bind() {
    c.addListener(sync);
    unbind = c.bindRow(
      row,
      measure: measure,
      disabled: () => widget.disabled,
      focusRow: () => focus.requestFocus(),
      focusAction: focusAction,
    );
  }

  void sync() {
    final side = shown, offset = c.offset(row);
    watchOutside(side != null);
    if (renderedSide == side && x == offset) return;
    setState(() {
      renderedSide = side;
      x = offset;
    });
  }

  void measureAfterLayout() {
    if (measuring) return;
    measuring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      measuring = false;
      if (mounted) sync();
    });
  }

  @override
  void initState() {
    super.initState();
    bind();
  }

  @override
  void didUpdateWidget(SdkSwipeRow<K> old) {
    super.didUpdateWidget(old);
    if (old.controller != c || old.rowKey != row) {
      watchOutside(false);
      old.controller.removeListener(sync);
      unbind?.call();
      drag = null;
      renderedSide = null;
      x = 0;
      bind();
    }
    measureAfterLayout();
  }

  @override
  void dispose() {
    watchOutside(false);
    c.removeListener(sync);
    unbind?.call();
    ownFocus.dispose();
    for (final node in trayFocus.values) {
      node.dispose();
    }
    super.dispose();
  }

  KeyEventResult keydown(FocusNode _, KeyEvent event) {
    final kb = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        kb.isAltPressed ||
        kb.isControlPressed ||
        kb.isMetaPressed ||
        kb.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final name = key == LogicalKeyboardKey.arrowRight
        ? 'ArrowRight'
        : key == LogicalKeyboardKey.arrowLeft
        ? 'ArrowLeft'
        : key == LogicalKeyboardKey.escape
        ? 'Escape'
        : null;
    if (name == null) return KeyEventResult.ignored;
    final side = shown, items = side == null ? <FocusNode>[] : actions(side);
    return c.keydown(
          row,
          name,
          actionIndex: items.indexWhere((node) => node.hasPrimaryFocus),
          actionCount: items.length,
        )
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  Widget tray(SwipeSide side, Widget child) {
    final hidden = renderedSide != side;
    return PositionedDirectional(
      start: side == SwipeSide.start ? 0 : null,
      end: side == SwipeSide.end ? 0 : null,
      top: 0,
      bottom: 0,
      child: SizeChangedLayoutNotifier(
        child: SizedBox(
          key: trays[side],
          child: ExcludeSemantics(
            excluding: hidden,
            child: IgnorePointer(
              ignoring: hidden,
              child: Focus(
                focusNode: trayFocus[side],
                canRequestFocus: false,
                skipTraversal: true,
                descendantsAreFocusable: !hidden,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  double time(PointerEvent e) => e.timeStamp.inMicroseconds / 1000;
  @override
  Widget build(BuildContext context) {
    rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      label: widget.label,
      container: true,
      child: Focus(
        focusNode: focus,
        onKeyEvent: keydown,
        child: NotificationListener<SizeChangedLayoutNotification>(
          onNotification: (_) {
            measureAfterLayout();
            return false;
          },
          child: ClipRect(
            child: Stack(
              key: root,
              fit: StackFit.passthrough,
              children: [
                if (widget.startActions case final start?)
                  tray(SwipeSide.start, start),
                if (widget.endActions case final end?) tray(SwipeSide.end, end),
                Transform.translate(
                  offset: Offset(x, 0),
                  child: DirectDragSurface(
                    escapeAfterThreshold: true,
                    start: (event) {
                      if (c.open != null && c.open!.key != row) c.close();
                      drag = c.begin(
                        row,
                        x: event.position.dx,
                        y: event.position.dy,
                        time: time(event),
                      );
                      return drag != null;
                    },
                    move: (event) =>
                        drag?.move(
                          event.position.dx,
                          event.position.dy,
                          time(event),
                        ) ??
                        false,
                    endWithEvent: (cancelled, event) {
                      final pending = drag;
                      drag = null;
                      pending?.end(
                        event is PointerEvent ? time(event) : double.infinity,
                        cancelled: cancelled,
                        event: event,
                      );
                    },
                    child: widget.child,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
