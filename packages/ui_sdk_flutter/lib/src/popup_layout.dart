import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Tracks which popup most recently claimed keyboard focus in this app.
class PopupFocusOrder {
  static int _opening = 0;
  static void opened() => _opening++;
  static int get current => _opening;
}

FocusNode? popupInvocationFocus(PopupReason? reason) {
  if (reason != PopupReason.shortcut && reason != PopupReason.imperative)
    return null;
  final node = FocusManager.instance.primaryFocus;
  return node is FocusScopeNode ? null : node;
}

void returnPopupFocus(
  Iterable<FocusNode?> candidates, {
  PopupFocusNeighbours? path,
  FocusNode? exclude,
  FocusNode? fallback,
}) {
  Iterable<FocusNode> targets() sync* {
    yield* candidates.nonNulls;
    if (path != null) yield* path.candidates(exclude: exclude);
    if (fallback != null) yield fallback;
  }

  for (final node in targets()) {
    if (node.parent != null &&
        node.context?.mounted == true &&
        node.canRequestFocus) {
      node.requestFocus();
      return;
    }
  }
}

typedef _FocusStep = ({
  FocusNode node,
  FocusNode parent,
  FocusNode? next,
  FocusNode? previous,
});

/// A GlobalKey can still point at an inactive element during overlay layout.
RenderBox? popupAnchorBox(BuildContext? context) {
  final renderObject = context is Element ? context.renderObject : null;
  return renderObject is RenderBox &&
          renderObject.attached &&
          renderObject.hasSize
      ? renderObject
      : null;
}

/// Saves sibling positions in the opening focus scope. At close, surviving
/// branches contribute their current focusable controls.
class PopupFocusNeighbours {
  FocusNode? anchor;
  final _steps = <_FocusStep>[];

  void remember(FocusNode? trigger) {
    if (trigger == null ||
        trigger is FocusScopeNode ||
        trigger.parent == null ||
        anchor == trigger)
      return;
    anchor = trigger;
    _steps.clear();
    var node = trigger;
    while (node.parent != null) {
      final parent = node.parent!;
      final siblings = parent.children.toList();
      final i = siblings.indexOf(node);
      if (i < 0) break;
      _steps.add((
        node: node,
        parent: parent,
        next: siblings.elementAtOrNull(i + 1),
        previous: i > 0 ? siblings[i - 1] : null,
      ));
      if (parent is FocusScopeNode) break;
      node = parent;
    }
  }

  Iterable<FocusNode> candidates({FocusNode? exclude}) sync* {
    Iterable<FocusNode> stops(FocusNode branch) sync* {
      if (branch == exclude || branch.context?.mounted != true) return;
      if (branch is! FocusScopeNode &&
          branch.canRequestFocus &&
          !branch.skipTraversal)
        yield branch;
      for (final child in branch.children) {
        yield* stops(child);
      }
    }

    for (final step in _steps) {
      final parent = step.parent;
      if (parent.parent == null || parent.context?.mounted != true) continue;
      final siblings = parent.children.toList();
      final index = siblings.indexOf(step.node);
      final next = step.next == null ? -1 : siblings.indexOf(step.next!),
          previous = step.previous == null
              ? -1
              : siblings.indexOf(step.previous!);
      final split = index >= 0
          ? index + 1
          : next >= 0
          ? next
          : previous + 1;
      for (final branch in siblings.skip(split)) {
        yield* stops(branch);
      }
      for (final branch
          in siblings.take(index >= 0 ? index : split).toList().reversed) {
        yield* stops(branch).toList().reversed;
      }
    }
  }
}

/// Connects a nonmodal overlay's focus scope to its opening control.
class PopupTabFlow {
  static final _content = Expando<FocusScopeNode>();
  static void bind(
    Object controller,
    FocusScopeNode scope, {
    required bool open,
  }) {
    if (open) {
      _content[controller] = scope;
    } else if (_content[controller] == scope) {
      _content[controller] = null;
    }
  }

  static bool _isTab(KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    return (event is KeyDownEvent || event is KeyRepeatEvent) &&
        event.logicalKey == LogicalKeyboardKey.tab &&
        !keys.isAltPressed &&
        !keys.isControlPressed &&
        !keys.isMetaPressed;
  }

  static bool enter(Object controller, KeyEvent event) {
    final scope = _content[controller];
    if (scope == null ||
        scope.context == null ||
        !_isTab(event) ||
        HardwareKeyboard.instance.isShiftPressed)
      return false;
    final policy = FocusTraversalGroup.maybeOfNode(scope);
    final first = policy?.findFirstFocus(scope, ignoreCurrentFocus: true);
    if (first == null || first == scope) {
      scope.requestScopeFocus();
    } else {
      first.requestFocus();
    }
    return true;
  }

  static bool leave(Object controller, KeyEvent event, FocusNode? opener) {
    final scope = _content[controller];
    if (scope == null ||
        !_isTab(event) ||
        opener?.context == null ||
        !opener!.canRequestFocus)
      return false;
    final active = FocusManager.instance.primaryFocus;
    if (active == null || active.nearestScope != scope) return false;
    final policy = FocusTraversalGroup.maybeOfNode(scope);
    if (policy == null) return false;
    final backwards = HardwareKeyboard.instance.isShiftPressed;
    final edge = backwards
        ? policy.findFirstFocus(scope, ignoreCurrentFocus: true)
        : policy.findLastFocus(scope, ignoreCurrentFocus: true);
    if (active != edge && !(backwards && active == scope)) return false;
    opener.requestFocus();
    if (!backwards) {
      // The overlay may paint next to its opener. Exclude its scope while
      // asking the page's traversal policy for the following control.
      final skip = scope.skipTraversal;
      scope.skipTraversal = true;
      try {
        opener.nextFocus();
      } finally {
        scope.skipTraversal = skip;
      }
    }
    return true;
  }
}

// A portal inherits the trigger's MediaQuery, even though its panel is laid
// out by the overlay. A Scaffold body may already have consumed the keyboard.
MediaQueryData popupOverlayMedia(BuildContext context, [OverlayState? host]) {
  final overlay = host ?? Overlay.maybeOf(context);
  final media = overlay?.context
      .getElementForInheritedWidgetOfExactType<MediaQuery>();
  if (media == null) return MediaQuery.of(context);
  return (context.dependOnInheritedElement(media) as MediaQuery).data;
}

bool popupPresentsAsSheet(
  BuildContext context,
  PopupPresentation presentation,
) {
  if (kIsWeb || presentation != PopupPresentation.auto) {
    return presentation.resolvesToSheet;
  }
  return presentsAsSheet(
    presentation,
    width: context.getInheritedWidgetOfExactType<MediaQuery>()!.data.size.width,
    coarsePointer: const {
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.fuchsia,
    }.contains(defaultTargetPlatform),
  );
}

class PopupLayoutDelegate extends SingleChildLayoutDelegate {
  const PopupLayoutDelegate(
    this.anchor,
    this.side,
    this.align,
    this.gap,
    this.alignOffset,
    this.padding,
    this.rtl,
    this.sheet, {
    this.alignmentCenter,
  });
  final Rect anchor;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset, padding;
  final bool rtl, sheet;
  final double? alignmentCenter;
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => sheet
      ? BoxConstraints(
          minWidth: c.maxWidth,
          maxWidth: c.maxWidth,
          maxHeight: c.maxHeight,
        )
      : BoxConstraints.loose(
          Size(
            (c.maxWidth - 2 * padding).clamp(0, c.maxWidth),
            (c.maxHeight - 2 * padding).clamp(0, c.maxHeight),
          ),
        );
  @override
  Offset getPositionForChild(Size size, Size childSize) {
    if (sheet) return Offset(0, size.height - childSize.height);
    final pos = placement(size, childSize);
    return Offset(pos.x, pos.y);
  }

  PopupPlacement placement(Size size, Size childSize) {
    final bounds = (
      x: anchor.left,
      y: anchor.top,
      width: anchor.width,
      height: anchor.height,
    );
    final viewport = (x: 0.0, y: 0.0, width: size.width, height: size.height);
    final center = alignmentCenter;
    final top = center == null || sheet
        ? null
        : itemAlignedPopupTop(
            bounds,
            viewport,
            itemCenter: center,
            popupHeight: childSize.height,
          );
    return placePopup(
      top == null
          ? bounds
          : (x: bounds.x, y: top, width: bounds.width, height: 0),
      width: childSize.width,
      height: childSize.height,
      viewport: viewport,
      side: top == null ? side : PopupSide.bottom,
      align: top == null ? align : PopupAlign.start,
      gap: top == null ? gap : 0,
      alignOffset: alignOffset,
      padding: padding,
      rtl: rtl,
    );
  }

  @override
  bool shouldRelayout(PopupLayoutDelegate old) =>
      old.anchor != anchor ||
      old.side != side ||
      old.align != align ||
      old.gap != gap ||
      old.alignOffset != alignOffset ||
      old.padding != padding ||
      old.alignmentCenter != alignmentCenter ||
      old.rtl != rtl ||
      old.sheet != sheet;
}

/// Keeps pointer interaction in a nested overlay inside its parent popup.
class PopupTapScope extends InheritedWidget {
  const PopupTapScope({required this.group, required super.child});
  final Object group;

  static Widget includeParent(BuildContext context, Widget child) {
    final scope = context.dependOnInheritedWidgetOfExactType<PopupTapScope>();
    return scope == null
        ? child
        : TapRegion(groupId: scope.group, child: child);
  }

  @override
  bool updateShouldNotify(PopupTapScope oldWidget) => group != oldWidget.group;
}

class PopupSurfaceLayout extends StatelessWidget {
  const PopupSurfaceLayout({
    required this.layout,
    required this.arrowPadding,
    required this.child,
    this.arrow,
  });
  final PopupLayoutDelegate layout;
  final double arrowPadding;
  final Widget child;
  final Widget? arrow;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: popupOverlayMedia(context).viewInsets.bottom,
      ),
      child: layout.sheet || arrow == null
          ? CustomSingleChildLayout(delegate: layout, child: child)
          : CustomMultiChildLayout(
              delegate: _ArrowLayout(layout, arrowPadding),
              children: [
                LayoutId(id: 0, child: child),
                LayoutId(
                  id: 1,
                  child: ExcludeSemantics(child: IgnorePointer(child: arrow!)),
                ),
              ],
            ),
    );
  }
}

Offset popupArrowOffset(
  AnchorBox anchor,
  PopupPlacement position,
  Size panel,
  Size arrow,
  double padding,
) {
  final side = position.side;
  final vertical = side == PopupSide.top || side == PopupSide.bottom;
  final across = placePopupArrow(
    anchor: anchor,
    popup: (
      x: position.x,
      y: position.y,
      width: panel.width,
      height: panel.height,
    ),
    side: side,
    length: vertical ? arrow.width : arrow.height,
    padding: padding,
  ).offset.toDouble();
  return Offset(position.x, position.y) +
      switch (side) {
        PopupSide.top => Offset(across, panel.height - arrow.height / 2),
        PopupSide.bottom => Offset(across, -arrow.height / 2),
        PopupSide.left ||
        PopupSide.start => Offset(panel.width - arrow.width / 2, across),
        PopupSide.right || PopupSide.end => Offset(-arrow.width / 2, across),
      };
}

class _ArrowLayout extends MultiChildLayoutDelegate {
  _ArrowLayout(this.layout, this.padding);
  final PopupLayoutDelegate layout;
  final double padding;
  @override
  void performLayout(Size size) {
    final panel = layoutChild(
      0,
      layout.getConstraintsForChild(BoxConstraints.tight(size)),
    );
    final pos = layout.placement(size, panel);
    positionChild(0, Offset(pos.x, pos.y));
    final arrow = layoutChild(1, BoxConstraints.loose(size));
    final a = layout.anchor;
    positionChild(
      1,
      popupArrowOffset(
        (x: a.left, y: a.top, width: a.width, height: a.height),
        pos,
        panel,
        arrow,
        padding,
      ),
    );
  }

  @override
  bool shouldRelayout(_ArrowLayout old) =>
      padding != old.padding || layout.shouldRelayout(old.layout);
}
