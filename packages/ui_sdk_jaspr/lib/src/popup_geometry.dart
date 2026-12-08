import 'pointer_position.dart';
import 'layout_box.dart' show layoutAxis;

import 'dart:math' as math;

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

PointerPosition popupPointerPosition(web.MouseEvent event) =>
    (x: event.viewportX, y: event.viewportY);

AnchorBox popupViewport() {
  final visible = web.window.visualViewport;
  return (
    x: visible?.offsetLeft ?? 0,
    y: visible?.offsetTop ?? 0,
    width:
        visible?.width ?? web.document.documentElement!.clientWidth.toDouble(),
    height:
        visible?.height ??
        web.document.documentElement!.clientHeight.toDouble(),
  );
}

/// The anchor a popup's [selector] names: the first match in the content's
/// own shadow root, then in its document.
web.Element? popupContentAnchor(web.Element content, String selector) {
  final tree = content.getRootNode();
  final own = tree.isA<web.DocumentFragment>()
      ? (tree as web.DocumentFragment).querySelector(selector)
      : null;
  return own ?? content.ownerDocument?.querySelector(selector);
}

/// Reads rendered anchor bounds and reports each hiding once, even if a close
/// request is vetoed. A detached anchor leaves the popup at its last position.
class PopupAnchorWatch {
  PopupAnchorWatch(this.update, this.onHidden);
  final void Function() update, onHidden;
  web.Element? _anchor;
  web.ResizeObserver? _resize;
  web.MutationObserver? _mutation;
  bool _rendered = false;

  AnchorBox? read(web.Element? element) {
    if (_anchor != element) {
      clear();
      if (element != null) _watch(element);
    }
    if (element == null || !element.isConnected) return null;
    final rect = _renderedRect(element);
    if (rect != null) {
      _rendered = true;
      return (x: rect.x, y: rect.y, width: rect.width, height: rect.height);
    }
    if (_rendered) {
      _rendered = false;
      onHidden();
    }
    return null;
  }

  web.DOMRect? _renderedRect(web.Element element) {
    if (element.getClientRects().length != 0) {
      return element.getBoundingClientRect();
    }
    if (web.window.getComputedStyle(element).display != 'contents') return null;
    final range = web.document.createRange()..selectNodeContents(element);
    return range.getClientRects().length == 0
        ? null
        : range.getBoundingClientRect();
  }

  void _watch(web.Element element) {
    _anchor = element;
    _resize = web.ResizeObserver((() => update()).toJS)..observe(element);
    final changes = [
      'class'.toJS,
      'style'.toJS,
      'hidden'.toJS,
      'open'.toJS,
    ].toJS;
    _mutation = web.MutationObserver((() => update()).toJS)
      ..observe(
        element,
        web.MutationObserverInit(
          attributes: true,
          attributeFilter: changes,
          childList: true,
          subtree: true,
          characterData: true,
        ),
      );
    // Sibling insertions such as a caret measurement mirror must not trigger
    // another measurement. Ancestor attributes still catch a section hiding.
    for (
      var parent = element.parentElement;
      parent != null;
      parent = parent.parentElement
    ) {
      _mutation!.observe(
        parent,
        web.MutationObserverInit(attributes: true, attributeFilter: changes),
      );
    }
  }

  void clear() {
    _resize?.disconnect();
    _resize = null;
    _mutation?.disconnect();
    _mutation = null;
    _anchor = null;
    _rendered = false;
  }
}

bool _vertical(PopupSide side) =>
    side == PopupSide.top || side == PopupSide.bottom;

typedef _PositionInputs = ({
  AnchorBox anchor,
  AnchorBox viewport,
  PopupSide side,
  PopupAlign align,
  double gap,
  double offset,
  double padding,
  bool rtl,
});

final _inside = Expando<_PositionInputs>();

class BrowserPopupPlacement {
  const BrowserPopupPlacement(this.details, this.scaleX, this.scaleY);
  final PopupPlacementDetails details;
  final double scaleX, scaleY;
}

/// Positions a fixed popup in screen pixels, then writes its local CSS offsets.
BrowserPopupPlacement positionPopup(
  web.HTMLElement element,
  AnchorBox anchor, {
  required PopupSide side,
  required PopupAlign align,
  required double gap,
  double alignOffset = 0,
  double padding = 4,
  required bool rtl,
  AnchorBox? viewport,
  bool matchAnchorWidth = false,
}) {
  if (element.style.left.isEmpty) element.style.left = '0px';
  if (element.style.top.isEmpty) element.style.top = '0px';
  final style = web.window.getComputedStyle(element);
  var box = _measurePopup(element, style);
  if (matchAnchorWidth) {
    final width = '${anchor.width / box.scaleX}px';
    if (element.style.minWidth != width) {
      element.style.minWidth = width;
      box = _measurePopup(element, style);
    }
  }
  final bounds = viewport ?? popupViewport();
  final key = (
    anchor: anchor,
    viewport: bounds,
    side: side,
    align: align,
    gap: gap,
    offset: alignOffset,
    padding: padding,
    rtl: rtl,
  );
  final vertical = _vertical(side);
  var width = box.width * box.scaleX, height = box.height * box.scaleY;
  PopupPlacementDetails place(double width, double height) => placePopupDetails(
    anchor,
    width: width,
    height: height,
    viewport: bounds,
    side: side,
    align: align,
    gap: gap * (vertical ? box.scaleY : box.scaleX),
    alignOffset: alignOffset * (vertical ? box.scaleX : box.scaleY),
    padding: padding,
    rtl: rtl,
    inside: _inside[element] == key,
  );
  var placement = place(width, height);
  // A popup capped by the room it was given always fits it, so it's measured
  // with the other side's room. Uncapped, a cap of its own, like `max-height:
  // min(var(--available-height), 20rem)`, would make it swap sides.
  final placedVertical = _vertical(placement.side);
  final room = placedVertical ? '--available-height' : '--available-width';
  final given = element.style.getPropertyValue(room);
  final givenLength = double.tryParse(given.replaceFirst('px', ''));
  final length = placedVertical ? box.height : box.width;
  if (givenLength != null && length >= givenLength - 1) {
    final larger = placedVertical
        ? place(width, height + 1)
        : place(width + 1, height);
    if (larger.side != placement.side) {
      final scale = placedVertical ? box.scaleY : box.scaleX;
      final available = placedVertical
          ? larger.availableHeight
          : larger.availableWidth;
      element.style.setProperty(room, '${available / scale}px');
      final measured = _measurePopup(element, style);
      element.style.setProperty(room, given);
      final grownWidth = placedVertical ? width : measured.width * scale;
      final grownHeight = placedVertical ? measured.height * scale : height;
      final flipped = place(grownWidth, grownHeight);
      if (flipped.side != placement.side) {
        width = grownWidth;
        height = grownHeight;
        placement = flipped;
      }
    }
  }
  _inside[element] = placement.inside ? key : null;

  final ratio = web.window.devicePixelRatio;
  double snap(double value) =>
      ratio > 0 ? (value * ratio).round() / ratio : value;
  final left = _number(style.left) + (placement.x - box.x) / box.scaleX;
  final top = _number(style.top) + (placement.y - box.y) / box.scaleY;
  element.style.left = '${snap(left)}px';
  element.style.top = '${snap(top)}px';
  final edge = placement.side;
  final cross = switch (align) {
    PopupAlign.start => _vertical(edge) && rtl ? 1.0 : 0.0,
    PopupAlign.end => _vertical(edge) && rtl ? 0.0 : 1.0,
    PopupAlign.center => .5,
  };
  // The popup grows out of its anchor's edge, across the side offset; inside
  // its anchor that edge is past it, so it grows from its own.
  final inside = placement.inside;
  final originX = switch (edge) {
    PopupSide.top ||
    PopupSide.bottom => anchor.x + anchor.width * cross - placement.x,
    PopupSide.left => inside ? width : anchor.x - placement.x,
    _ => inside ? 0.0 : anchor.x + anchor.width - placement.x,
  };
  final originY = switch (edge) {
    PopupSide.top => inside ? height : anchor.y - placement.y,
    PopupSide.bottom => inside ? 0.0 : anchor.y + anchor.height - placement.y,
    _ => anchor.y + anchor.height * cross - placement.y,
  };
  element.style
    ..setProperty(
      '--available-width',
      '${placement.availableWidth / box.scaleX}px',
    )
    ..setProperty(
      '--available-height',
      '${placement.availableHeight / box.scaleY}px',
    )
    ..setProperty('--anchor-width', '${anchor.width / box.scaleX}px')
    ..setProperty('--anchor-height', '${anchor.height / box.scaleY}px')
    ..setProperty(
      '--transform-origin',
      '${(originX / box.scaleX).round()}px ${(originY / box.scaleY).round()}px',
    );
  element.setAttribute('data-side', edge.name);
  element.setAttribute('data-align', align.name);
  element.toggleAttribute('data-inside', placement.inside);
  return BrowserPopupPlacement(placement, box.scaleX, box.scaleY);
}

void watchPopupViewport(
  JSFunction callback, {
  required bool active,
  web.Window? window,
}) {
  final view = (window ?? web.window).visualViewport;
  for (final type in const ['scroll', 'resize']) {
    if (active) {
      view?.addEventListener(type, callback);
    } else {
      view?.removeEventListener(type, callback);
    }
  }
}

double _number(String value) =>
    double.tryParse(value.replaceFirst(RegExp(r'(?:px|%)$'), '')) ?? 0;

List<String> _parts(String value) =>
    value.isEmpty || value == 'none' ? const [] : value.split(RegExp(r'\s+'));

double _degrees(String angle) {
  final number =
      double.tryParse(
        angle.replaceFirst(RegExp(r'(?:deg|grad|rad|turn)$'), ''),
      ) ??
      0;
  if (angle.endsWith('turn')) return 360 * number;
  if (angle.endsWith('grad')) return .9 * number;
  if (angle.endsWith('rad')) return number * 180 / math.pi;
  return number;
}

typedef _PopupBox = ({
  double x,
  double y,
  double width,
  double height,
  double scaleX,
  double scaleY,
});

_PopupBox _measurePopup(
  web.HTMLElement element,
  web.CSSStyleDeclaration style,
) {
  final (width, exactWidth) = layoutAxis(
    style,
    'width',
    'left',
    'right',
    element.offsetWidth,
  );
  final (height, exactHeight) = layoutAxis(
    style,
    'height',
    'top',
    'bottom',
    element.offsetHeight,
  );
  final bounds = element.getBoundingClientRect();
  final translation = _parts(style.getPropertyValue('translate'));
  final rotation = _parts(style.getPropertyValue('rotate'));
  final scale = _parts(style.getPropertyValue('scale'));
  final transform = style.transform;
  final matrixTransform = transform.isNotEmpty && transform != 'none';
  var left = 0.0, top = 0.0, right = width, bottom = height;
  if (translation.isNotEmpty ||
      rotation.isNotEmpty ||
      scale.isNotEmpty ||
      matrixTransform) {
    final origin = _parts(style.transformOrigin);
    double part(List<String> parts, int index) =>
        index < parts.length ? _number(parts[index]) : 0;
    double translate(int index, double size) => index >= translation.length
        ? 0
        : translation[index].endsWith('%')
        ? part(translation, index) * size / 100
        : part(translation, index);
    final ox = part(origin, 0), oy = part(origin, 1), oz = part(origin, 2);
    final matrix = web.DOMMatrix()
      ..translateSelf(ox, oy, oz)
      ..translateSelf(
        translate(0, width),
        translate(1, height),
        translate(2, 0),
      );
    if (rotation.isNotEmpty) {
      final (x, y, z) = switch (rotation) {
        ['x', _] => (1.0, 0.0, 0.0),
        ['y', _] => (0.0, 1.0, 0.0),
        [final a, final b, final c, _] => (_number(a), _number(b), _number(c)),
        _ => (0.0, 0.0, 1.0),
      };
      matrix.rotateAxisAngleSelf(x, y, z, _degrees(rotation.last));
    }
    if (scale.isNotEmpty) {
      final sx = part(scale, 0);
      matrix.scaleSelf(
        sx,
        scale.length > 1 ? part(scale, 1) : sx,
        scale.length > 2 ? part(scale, 2) : 1,
      );
    }
    if (matrixTransform) {
      matrix.multiplySelf(web.DOMMatrix(transform.toJS) as web.DOMMatrixInit);
    }
    matrix.translateSelf(-ox, -oy, -oz);
    final corners = [
      for (final (x, y) in [
        (0.0, 0.0),
        (width, 0.0),
        (0.0, height),
        (width, height),
      ])
        matrix.transformPoint(web.DOMPointInit(x: x, y: y)),
    ];
    final xs = corners.map((p) => p.w == 0 ? p.x : p.x / p.w);
    final ys = corners.map((p) => p.w == 0 ? p.y : p.y / p.w);
    left = xs.reduce(math.min);
    top = ys.reduce(math.min);
    right = xs.reduce(math.max);
    bottom = ys.reduce(math.max);
  }
  double remainingScale(double shown, double whole, bool exact) =>
      shown > 0 && whole > .01 && (shown - whole).abs() >= (exact ? .05 : 1)
      ? shown / whole
      : 1;
  final sx = remainingScale(bounds.width, right - left, exactWidth);
  final sy = remainingScale(bounds.height, bottom - top, exactHeight);
  return (
    x: bounds.x - sx * left,
    y: bounds.y - sy * top,
    width: width,
    height: height,
    scaleX: sx,
    scaleY: sy,
  );
}

void applyPopupArrow(
  web.HTMLElement panel, {
  required AnchorBox anchor,
  required BrowserPopupPlacement placement,
  required String selector,
  required double padding,
  required PopupAlign align,
}) {
  final node = panel.querySelector(selector) as web.HTMLElement?;
  final details = placement.details, side = placement.details.side;
  final vertical = _vertical(side);
  final position = placePopupArrow(
    anchor: (
      x: (anchor.x - details.x) / placement.scaleX,
      y: (anchor.y - details.y) / placement.scaleY,
      width: anchor.width / placement.scaleX,
      height: anchor.height / placement.scaleY,
    ),
    popup: (
      x: panel.clientLeft.toDouble(),
      y: panel.clientTop.toDouble(),
      width: panel.clientWidth.toDouble(),
      height: panel.clientHeight.toDouble(),
    ),
    side: side,
    length:
        (vertical ? node?.offsetWidth : node?.offsetHeight)?.toDouble() ?? 0,
    padding: padding,
  );
  panel.style.setProperty('--arrow-offset', '${position.center}px');
  if (node == null) return;
  node.setAttribute('data-side', side.name);
  node.setAttribute('data-align', align.name);
  node.toggleAttribute('data-arrow-clamped', position.clamped);
  node.style.left = vertical ? '${position.offset}px' : '';
  node.style.top = vertical ? '' : '${position.offset}px';
}
