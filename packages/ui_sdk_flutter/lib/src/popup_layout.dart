import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Separates an open choice popup from an overlay retained while closed.
class ChoiceOverlayController extends OverlayPortalController {
  final panelKey = GlobalKey();
  bool _open = false, _mountedOverlay = false;
  int _revision = 0;

  /// Returns whether the disclosure changed, including when a retained panel
  /// reopens. Showing it again raises it above overlays opened in the meantime.
  bool sync(bool open, {required bool keepMounted}) {
    final changed = _open != open;
    _open = open;
    final visible = open || keepMounted;
    if (_mountedOverlay == visible && !(changed && open)) return changed;
    _mountedOverlay = visible;
    final revision = ++_revision;
    void update() {
      if (_revision != revision) return;
      if (visible) {
        show();
      } else if (isShowing) {
        hide();
      }
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => update());
    } else {
      update();
    }
    return changed;
  }
}

/// Tracks which popup most recently claimed keyboard focus in this app.
class PopupFocusOrder {
  static int _opening = 0;
  static void opened() => _opening++;
  static int get current => _opening;
  static final _orders = Expando<int>();

  /// Records which opening showed the layer that [scope] belongs to.
  static void mark(FocusScopeNode scope, int order) => _orders[scope] = order;

  /// Whether focus is in a layer that opened after [order] and isn't inside
  /// [scope], like a confirm whose opening closed the dialog under it.
  static bool heldAbove(int order, FocusNode? scope) {
    final focused = FocusManager.instance.primaryFocus;
    if (focused == null) return false;
    final path = [focused, ...focused.ancestors];
    return !path.contains(scope) &&
        path.any((node) => (_orders[node] ?? 0) > order);
  }
}

void returnPopupFocus(
  Iterable<FocusNode?> candidates, {
  PopupReturnPath? path,
  FocusNode? exclude,
  FocusNode? fallback,
  bool strict = false,
}) {
  Iterable<FocusNode> targets() sync* {
    yield* candidates.nonNulls;
    if (path != null) yield* path.targets(exclude: exclude, strict: strict);
    if (fallback != null) yield fallback;
  }

  FocusNode? focus() {
    for (final node in targets()) {
      if (node.parent != null &&
          node.context?.mounted == true &&
          node.canRequestFocus) {
        node.requestFocus();
        return node;
      }
    }
    return null;
  }

  final order = PopupFocusOrder.current;
  final returned = focus();
  if (returned == null || path == null) return;
  // The consumer may remove the newly focused row on the next build.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (returned.parent != null || order != PopupFocusOrder.current) return;
    final active = FocusManager.instance.primaryFocus;
    if (active == null || active is FocusScopeNode || active.parent == null) {
      focus();
    }
  });
  WidgetsBinding.instance.ensureVisualUpdate();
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
class PopupReturnPath {
  FocusNode? anchor;
  final _steps = <_FocusStep>[];

  static final _panels = Expando<PopupReturnPath>();
  static FocusNode? _lastClosed;
  final _bound = <FocusNode>{};
  PopupReturnPath? _parent;
  FocusNode? _before, _lastTarget;
  bool _beforeFirst = false;

  void open({required bool preferBefore, bool shortcut = false}) {
    anchor = null;
    _steps.clear();
    final active = FocusManager.instance.primaryFocus;
    _before = active is FocusScopeNode ? null : active;
    _parent = _ownerOf(active);
    _lastTarget = _parent == null ? _lastClosed : null;
    _beforeFirst =
        preferBefore || (shortcut && _parent == null && _lastTarget == null);
  }

  PopupReturnPath? _ownerOf(FocusNode? node) {
    for (var current = node; current != null; current = current.parent) {
      final owner = _panels[current];
      if (owner != null && owner != this) return owner;
    }
    return null;
  }

  void bind(FocusNode node) {
    _panels[node] = this;
    _bound.add(node);
  }

  /// Flutter can detach a popup's focus scope before disposing its owner.
  /// Give replacement overlays and focus requests from the same frame priority.
  void restoreOnUnmount(FocusNode? chosen) {
    if (_bound.isEmpty) return;
    final manager = FocusManager.instance;
    final active = manager.primaryFocus;
    if (active != null &&
        active is! FocusScopeNode &&
        active.parent != null &&
        !_bound.any((scope) => scope.hasFocus)) {
      return;
    }
    final order = PopupFocusOrder.current;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      scheduleMicrotask(() {
        manager.applyFocusChangesIfNeeded();
        if (order != PopupFocusOrder.current) return;
        final now = manager.primaryFocus;
        if (now != null &&
            now is! FocusScopeNode &&
            now != active &&
            now.parent != null) {
          return;
        }
        returnPopupFocus([chosen], path: this, strict: true);
      });
    });
  }

  void close() {
    if (_bound.isEmpty) return;
    for (final node in _bound) {
      if (_panels[node] == this) _panels[node] = null;
    }
    _bound.clear();
    final target = targets()
        .where(
          (node) =>
              node.parent != null &&
              node.context?.mounted == true &&
              node.canRequestFocus,
        )
        .firstOrNull;
    _lastClosed = target;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_lastClosed == target) _lastClosed = null;
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Iterable<FocusNode> targets({
    FocusNode? exclude,
    bool strict = false,
    Set<PopupReturnPath>? seen,
  }) sync* {
    final visited = seen ?? <PopupReturnPath>{};
    if (!visited.add(this)) return;
    if (!_beforeFirst && anchor != null) yield anchor!;
    if (_before != null) yield _before!;
    if (_parent case final parent?) {
      yield* parent.targets(exclude: exclude, strict: strict, seen: visited);
    }
    if (_lastTarget != null) yield _lastTarget!;
    if (_beforeFirst && anchor != null) yield anchor!;
    yield* _neighbours(exclude: exclude, strict: strict);
  }

  void remember(FocusNode? trigger) {
    if (trigger == null ||
        trigger is FocusScopeNode ||
        trigger.parent == null ||
        anchor == trigger) {
      return;
    }
    if (anchor != null) {
      _before = trigger;
      _parent = _ownerOf(trigger);
      _lastTarget = null;
      _beforeFirst = false;
    }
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

  Iterable<FocusNode> _neighbours({
    FocusNode? exclude,
    required bool strict,
  }) sync* {
    Iterable<FocusNode> stops(FocusNode branch) sync* {
      if (branch == exclude || branch.context?.mounted != true) return;
      if (branch is! FocusScopeNode &&
          branch.canRequestFocus &&
          !branch.skipTraversal) {
        yield branch;
      }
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
      if (strict && index < 0) {
        final gap = next >= 0
            ? (next == 0 ? null : siblings[next - 1]) == step.previous
            : step.next == null && (siblings.lastOrNull == step.previous);
        if (!gap) return;
      }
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
        HardwareKeyboard.instance.isShiftPressed) {
      return false;
    }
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
        !opener!.canRequestFocus) {
      return false;
    }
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

/// Places a popup next to its anchor, flipping and shifting it to stay on
/// screen.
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

/// Lays out a popup surface and its arrow with a [PopupLayoutDelegate].
class PopupSurfaceLayout extends StatelessWidget {
  const PopupSurfaceLayout({
    super.key,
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
        PopupSide.start ||
        PopupSide.inlineStart => Offset(panel.width - arrow.width / 2, across),
        PopupSide.right ||
        PopupSide.end ||
        PopupSide.inlineEnd => Offset(-arrow.width / 2, across),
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
