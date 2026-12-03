import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'direct_drag.dart';

Rect? sortableBounds(GlobalKey? key) {
  final box = key?.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

class SortableItem {
  final boundary = GlobalKey(), label = GlobalKey(), hit = GlobalKey();
  final focus = GlobalKey();
  Widget build(
    String key, {
    required bool enabled,
    required Widget Function(String key)? itemBuilder,
    required Widget Function(String key, Widget Function(Widget) handle)?
    itemWithHandle,
    required FocusOnKeyEventCallback onKeyEvent,
    required bool Function(PointerDownEvent) start,
    required bool Function(PointerMoveEvent) move,
    required void Function(bool cancelled) end,
    String? semanticLabel,
    bool skipTraversal = false,
    ValueChanged<bool>? onFocusChange,
    double? indent,
    bool? expanded,
    String? semanticValue,
    Offset translation = Offset.zero,
  }) {
    Widget handle(Widget child) => Focus(
      canRequestFocus: enabled,
      skipTraversal: skipTraversal,
      onKeyEvent: onKeyEvent,
      onFocusChange: onFocusChange,
      child: KeyedSubtree(
        key: focus,
        child: DirectDragSurface(
          escapeAfterThreshold: true,
          start: start,
          move: move,
          end: end,
          child: child,
        ),
      ),
    );
    final Widget content;
    if (itemWithHandle case final builder?) {
      content = KeyedSubtree(key: label, child: builder(key, handle));
    } else {
      content = handle(KeyedSubtree(key: label, child: itemBuilder!(key)));
    }
    return RepaintBoundary(
      key: boundary,
      child: IgnorePointer(
        key: hit,
        ignoring: false,
        child: Transform.translate(
          offset: translation,
          child: Semantics(
            container: true,
            role: SemanticsRole.listItem,
            enabled: enabled,
            label: semanticLabel,
            expanded: expanded,
            value: semanticValue,
            child: indent == null
                ? content
                : Padding(
                    padding: EdgeInsetsDirectional.only(start: indent),
                    child: content,
                  ),
          ),
        ),
      ),
    );
  }
}

String sortableKey(KeyEvent event) => switch (event.logicalKey) {
  LogicalKeyboardKey.space => ' ',
  LogicalKeyboardKey.enter => 'Enter',
  LogicalKeyboardKey.escape => 'Escape',
  LogicalKeyboardKey.tab => 'Tab',
  LogicalKeyboardKey.home => 'Home',
  LogicalKeyboardKey.end => 'End',
  _ =>
    dragArrow(event.logicalKey) ?? event.character ?? event.logicalKey.keyLabel,
};
