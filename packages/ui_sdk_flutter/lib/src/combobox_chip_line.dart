import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Measures chips at their natural width and lays out the editor in the space
/// left by the visible prefix and its overflow indicator.
class ComboboxChipLine extends MultiChildRenderObjectWidget {
  ComboboxChipLine({
    required List<Widget> chips,
    required Widget overflow,
    required Widget editor,
    required this.reserve,
    required this.onFit,
  }) : super(children: [...chips, overflow, editor]);

  final double reserve;
  final ValueChanged<int> onFit;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _ChipLine(reserve, Directionality.of(context), onFit);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _ChipLine renderObject,
  ) {
    renderObject.update(reserve, Directionality.of(context), onFit);
  }
}

class _ChipData extends ContainerBoxParentData<RenderBox> {
  bool visible = true;
}

class _ChipLine extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ChipData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ChipData> {
  _ChipLine(this.reserve, this.direction, this.onFit);

  double reserve;
  TextDirection direction;
  ValueChanged<int> onFit;
  int? visibleCount;

  void update(
    double nextReserve,
    TextDirection nextDirection,
    ValueChanged<int> report,
  ) {
    onFit = report;
    if (reserve == nextReserve && direction == nextDirection) return;
    reserve = nextReserve;
    direction = nextDirection;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ChipData) child.parentData = _ChipData();
  }

  Size measure(BoxConstraints bounds, {required bool dry}) {
    final layout = dry
        ? ChildLayoutHelper.dryLayoutChild
        : ChildLayoutHelper.layoutChild;
    final editor = lastChild!;
    final overflow = childBefore(editor)!;
    final chips = <Size>[];
    final loose = BoxConstraints(maxHeight: bounds.maxHeight);
    for (var chip = firstChild; chip != overflow; chip = childAfter(chip)) {
      chips.add(layout(chip!, loose));
    }
    final available = bounds.hasBoundedWidth
        ? bounds.maxWidth
        : math.max(
            bounds.minWidth,
            chips.fold(reserve, (sum, chip) => sum + chip.width),
          );
    final indicator = layout(
      overflow,
      loose.copyWith(maxWidth: math.max(0, available - reserve)),
    );
    final count = comboboxChipsThatFit(
      available: available,
      widths: [for (final chip in chips) chip.width],
      overflow: indicator.width,
      reserve: reserve,
    );
    final showIndicator = count < chips.length;
    final used = chips
        .take(count)
        .fold(
          showIndicator ? indicator.width : 0.0,
          (sum, chip) => sum + chip.width,
        );
    final editorSize = layout(
      editor,
      loose.tighten(width: math.max(0, available - used)),
    );
    final height = chips
        .take(count)
        .fold(
          math.max(editorSize.height, showIndicator ? indicator.height : 0.0),
          (max, chip) => math.max(max, chip.height),
        );
    final result = bounds.constrain(Size(available, height));
    if (dry) return result;

    var x = 0.0, index = 0;
    var visibilityChanged = false;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _ChipData;
      final visible =
          child == editor ||
          (child == overflow ? showIndicator : index < count);
      if (data.visible != visible) visibilityChanged = true;
      data.visible = visible;
      if (visible) {
        data.offset = Offset(
          direction == TextDirection.ltr
              ? x
              : result.width - x - child.size.width,
          (result.height - child.size.height) / 2,
        );
        x += child.size.width;
      }
      index++;
    }
    if (visibilityChanged) markNeedsSemanticsUpdate();
    if (visibilityChanged || count != visibleCount) {
      visibleCount = count;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (attached && visibleCount == count) onFit(count);
      });
    }
    return result;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      measure(constraints, dry: true);

  @override
  void performLayout() => size = measure(constraints, dry: false);

  @override
  void paint(PaintingContext context, Offset offset) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _ChipData;
      if (data.visible) context.paintChild(child, offset + data.offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (var child = lastChild; child != null; child = childBefore(child)) {
      final data = child.parentData! as _ChipData;
      final target = child;
      if (data.visible &&
          result.addWithPaintOffset(
            offset: data.offset,
            position: position,
            hitTest: (result, point) => target.hitTest(result, position: point),
          )) {
        return true;
      }
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if ((child.parentData! as _ChipData).visible) visitor(child);
    }
  }
}
