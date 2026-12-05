import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Whether a press at [x], [y] landed on an element's scrollbar rather than
/// its content. Coordinates are relative to the element's border box.
bool onScrollbar({
  required double x,
  required double y,
  required double width,
  required double height,
  required double clientLeft,
  required double clientTop,
  required double clientWidth,
  required double clientHeight,
  ({double top, double right, double bottom, double left}) borders = (
    top: 0,
    right: 0,
    bottom: 0,
    left: 0,
  ),
}) {
  final inBorders =
      x >= borders.left &&
      x < width - borders.right &&
      y >= borders.top &&
      y < height - borders.bottom;
  // The padding box. In right-to-left layouts, clientLeft includes a
  // scrollbar on the left.
  final inPadding =
      x >= clientLeft &&
      x < clientLeft + clientWidth &&
      y >= clientTop &&
      y < clientTop + clientHeight;
  return inBorders && !inPadding;
}

/// Whether [event] pressed the scrollbar of its target, which isn't a press
/// on the page beside a popup.
bool pressedScrollbar(web.MouseEvent event) {
  final target = event.composedPath().toDart.firstOrNull ?? event.target;
  if (target == null || !target.isA<web.Element>()) return false;
  final el = target as web.Element;
  final doc = el.ownerDocument;
  // The page's own scrollbar sits outside the root element's client area.
  if (doc != null && el == doc.documentElement) {
    return event.clientX >= el.clientWidth || event.clientY >= el.clientHeight;
  }
  if (el.clientWidth == 0 && el.clientHeight == 0) return false;
  final rect = el.getBoundingClientRect();
  final style = web.window.getComputedStyle(el);
  double px(String value) => double.tryParse(value.replaceFirst('px', '')) ?? 0;
  return onScrollbar(
    x: event.clientX - rect.left,
    y: event.clientY - rect.top,
    width: rect.width,
    height: rect.height,
    clientLeft: el.clientLeft.toDouble(),
    clientTop: el.clientTop.toDouble(),
    clientWidth: el.clientWidth.toDouble(),
    clientHeight: el.clientHeight.toDouble(),
    borders: (
      top: px(style.borderTopWidth),
      right: px(style.borderRightWidth),
      bottom: px(style.borderBottomWidth),
      left: px(style.borderLeftWidth),
    ),
  );
}
