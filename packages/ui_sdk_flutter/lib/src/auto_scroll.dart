import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Scroll the lists under a drag in this Flutter view. Pass global logical
/// coordinates to [update], and call [stop] on drop, cancellation and disposal.
class SdkDragAutoScroller extends DragAutoScroller<ScrollPosition> {
  SdkDragAutoScroller({
    required BuildContext context,
    super.edge,
    super.speed,
    super.inset,
    super.onScroll,
    ScrollController? page,
    this.ignore,
  }) : _view = View.of(context),
       _page = page ?? PrimaryScrollController.maybeOf(context);

  final FlutterView _view;
  final ScrollController? _page;

  /// Optional IgnorePointer enclosing an opaque drag preview. Flutter's default
  /// Draggable feedback already lets hits through.
  final RenderIgnorePointer? Function()? ignore;
  ScrollableState? _last;

  @override
  void stop() {
    _last = null;
    super.stop();
  }

  @override
  int scheduleFrame(void Function() run) =>
      WidgetsBinding.instance.scheduleFrameCallback((_) => run());

  @override
  void cancelFrame(int frame) =>
      WidgetsBinding.instance.cancelFrameCallbackWithId(frame);

  RenderObject? _hit(CanvasPoint point) {
    final ignored = ignore?.call();
    final restore = ignored != null && !ignored.ignoring;
    if (restore) ignored.ignoring = true;
    try {
      final result = HitTestResult();
      GestureBinding.instance.hitTestInView(
        result,
        Offset(point.x, point.y),
        _view.viewId,
      );
      return result.path
          .map((entry) => entry.target)
          .whereType<RenderObject>()
          .firstOrNull;
    } finally {
      if (restore) ignored.ignoring = false;
    }
  }

  static RenderBox? _boxOf(ScrollableState? state) {
    if (state == null || !state.mounted) return null;
    final box = state.notificationContext?.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize ? box : null;
  }

  // Only walk element branches on the actual hit path. This also works for
  // SingleChildScrollView, whose viewport does not expose a public offset.
  ScrollableState? _nearest(RenderObject? hit) {
    if (hit == null) return null;
    final path = <RenderObject>{};
    for (RenderObject? node = hit; node != null; node = node.parent) {
      path.add(node);
    }
    ScrollableState? nearest;
    void visit(Element element) {
      if (element is RenderObjectElement &&
          !path.contains(element.renderObject)) {
        return;
      }
      if (element case StatefulElement(state: final ScrollableState state)) {
        if (state.position.hasContentDimensions &&
            state.position.maxScrollExtent > state.position.minScrollExtent &&
            path.contains(_boxOf(state))) {
          nearest = state;
        }
      }
      element.visitChildElements(visit);
    }

    final root = WidgetsBinding.instance.rootElement;
    if (root != null) visit(root);
    return nearest;
  }

  @override
  Iterable<AutoScrollTarget<ScrollPosition>> targetsAt(
    CanvasPoint point,
  ) sync* {
    final hit = _hit(point);
    final old = _boxOf(_last);
    var retain = old != null && hit == null;
    for (
      RenderObject? node = old;
      node != null && !retain;
      node = node.parent
    ) {
      retain = node == hit;
    }
    final inner = retain ? _last : _nearest(hit);
    _last = inner;
    if (inner != null) {
      final chain = [inner];
      inner.context.visitAncestorElements((element) {
        if (element case StatefulElement(state: final ScrollableState state)) {
          chain.add(state);
        }
        return true;
      });
      for (final state in chain) {
        final box = _boxOf(state), pos = state.position;
        if (box == null ||
            !pos.hasContentDimensions ||
            pos.maxScrollExtent <= pos.minScrollExtent) {
          continue;
        }
        final rect = MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        );
        yield (
          scroller: pos,
          bounds: (
            left: rect.left,
            top: rect.top,
            right: rect.right,
            bottom: rect.bottom,
          ),
          horizontal: pos.axis == Axis.horizontal,
          vertical: pos.axis == Axis.vertical,
        );
      }
    }
    final page = _page?.positions.singleOrNull;
    if (page != null &&
        page.hasContentDimensions &&
        page.axis == Axis.vertical) {
      yield (
        scroller: page,
        bounds: (
          left: double.negativeInfinity,
          right: double.infinity,
          top: 0,
          bottom: _view.physicalSize.height / _view.devicePixelRatio,
        ),
        horizontal: false,
        vertical: true,
      );
    }
  }

  @override
  CanvasPoint? positionOf(ScrollPosition scroller) {
    final state = scroller.context;
    if (state is! ScrollableState ||
        !state.mounted ||
        state.position != scroller ||
        !scroller.hasPixels) {
      return null;
    }
    final pixels = axisDirectionIsReversed(scroller.axisDirection)
        ? -scroller.pixels
        : scroller.pixels;
    return scroller.axis == Axis.horizontal
        ? (x: pixels, y: 0)
        : (x: 0, y: pixels);
  }

  @override
  void scrollBy(ScrollPosition scroller, double x, double y) {
    final by = scroller.axis == Axis.horizontal ? x : y;
    final next =
        (scroller.pixels +
                (axisDirectionIsReversed(scroller.axisDirection) ? -by : by))
            .clamp(scroller.minScrollExtent, scroller.maxScrollExtent);
    if (next != scroller.pixels) scroller.jumpTo(next);
  }
}
