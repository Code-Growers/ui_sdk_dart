import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

final _unit = RegExp(r'(?:px|%)$');

/// Computes a CSS border-box dimension, using the integer offset for inline
/// elements or when the computed size does not describe the actual box.
(double, bool) layoutAxis(
  web.CSSStyleDeclaration style,
  String axis,
  String start,
  String end,
  int offset,
) {
  double pixels(String name) =>
      double.tryParse(style.getPropertyValue(name).replaceFirst(_unit, '')) ??
      0;
  var size = pixels(axis);
  if (style.boxSizing != 'border-box') {
    size +=
        pixels('padding-$start') +
        pixels('padding-$end') +
        pixels('border-$start-width') +
        pixels('border-$end-width');
  }
  return (size - offset).abs() < 1 ? (size, true) : (offset.toDouble(), false);
}

(double, double) _size(web.HTMLElement node, web.CSSStyleDeclaration style) => (
  layoutAxis(style, 'width', 'left', 'right', node.offsetWidth).$1,
  layoutAxis(style, 'height', 'top', 'bottom', node.offsetHeight).$1,
);

bool _movesRects(web.HTMLElement node, web.HTMLElement parent) {
  for (
    web.Element? el = node;
    el != null && el != parent;
    el = el.parentElement
  ) {
    if (el != node && (el.scrollLeft != 0 || el.scrollTop != 0)) return true;
    final style = web.window.getComputedStyle(el);
    for (final prop in const ['transform', 'translate', 'scale', 'rotate']) {
      final value = style.getPropertyValue(prop);
      if (value.isNotEmpty && value != 'none') return true;
    }
  }
  return false;
}

(double, double) _origin(web.HTMLElement element) {
  var x = 0.0, y = 0.0;
  for (web.HTMLElement? node = element; node != null;) {
    final parent = node.offsetParent;
    var dx = node.offsetLeft.toDouble(), dy = node.offsetTop.toDouble();
    if (parent == null || !parent.isA<web.HTMLElement>()) {
      return (x + dx, y + dy);
    }
    final box = parent as web.HTMLElement;
    dx += box.clientLeft;
    dy += box.clientTop;
    // Keep subpixel layout positions when the rects agree with the offsets.
    if (box != node.ownerDocument?.body && !_movesRects(node, box)) {
      final rect = node.getBoundingClientRect(),
          base = box.getBoundingClientRect();
      final (width, height) = _size(box, web.window.getComputedStyle(box));
      final rx = (rect.left - base.left) * width / base.width + box.scrollLeft;
      final ry = (rect.top - base.top) * height / base.height + box.scrollTop;
      if ((rx - dx).abs() < 1) dx = rx;
      if ((ry - dy).abs() < 1) dy = ry;
    }
    x += dx;
    y += dy;
    node = box;
  }
  return (x, y);
}

/// Local layout coordinates inside the container's scrollable padding box.
Map<String, num> layoutBox(web.HTMLElement item, web.HTMLElement container) {
  final (x, y) = _origin(item);
  final (cx, cy) = _origin(container);
  final left = x - cx - container.clientLeft,
      top = y - cy - container.clientTop;
  final (width, height) = _size(item, web.window.getComputedStyle(item));
  final style = web.window.getComputedStyle(container);
  final (outerWidth, outerHeight) = _size(container, style);
  double extent(
    int scroll,
    int client,
    int offset,
    double outer,
    String start,
    String end,
  ) {
    if (scroll > client) return scroll.toDouble();
    double border(String side) =>
        double.tryParse(
          style.getPropertyValue('border-$side-width').replaceFirst('px', ''),
        ) ??
        0;
    final edges = border(start) + border(end);
    final inner = outer - edges;
    if ((inner - client).abs() < 1) return inner;
    final gutter = offset - client - edges.round();
    return gutter > 0 ? inner - gutter : inner;
  }

  return {
    'left': left,
    'top': top,
    'width': width,
    'height': height,
    'right':
        extent(
          container.scrollWidth,
          container.clientWidth,
          container.offsetWidth,
          outerWidth,
          'left',
          'right',
        ) -
        left -
        width,
    'bottom':
        extent(
          container.scrollHeight,
          container.clientHeight,
          container.offsetHeight,
          outerHeight,
          'top',
          'bottom',
        ) -
        top -
        height,
  };
}
