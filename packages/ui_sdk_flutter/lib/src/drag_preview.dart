import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart' show CanvasPoint;

/// A snapshot in the root overlay. Removing it also releases its image.
class DragPreview {
  DragPreview._(OverlayState overlay, this._image, this._bounds, this._from)
    : _overlayBox = overlay.context.findRenderObject()! as RenderBox {
    _entry = OverlayEntry(builder: _build);
    overlay.insert(_entry);
  }

  final RenderBox _overlayBox;
  final ui.Image _image;
  final Rect _bounds;
  final CanvasPoint _from;
  late final OverlayEntry _entry;
  Offset _offset = Offset.zero;
  bool _removed = false;

  Widget _build(BuildContext context) {
    final rect = _bounds.shift(_offset);
    return Positioned.fromRect(
      rect: Rect.fromPoints(
        _overlayBox.globalToLocal(rect.topLeft),
        _overlayBox.globalToLocal(rect.bottomRight),
      ),
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: RawImage(image: _image, fit: BoxFit.fill),
        ),
      ),
    );
  }

  /// Follow the pointer in global logical pixels, preserving its grab offset.
  void move(double x, double y) {
    if (_removed) return;
    _offset = Offset(x - _from.x, y - _from.y);
    _entry.markNeedsBuild();
  }

  void remove() {
    if (_removed) return;
    _removed = true;
    _entry.remove();
    _entry.dispose();
    _image.dispose();
  }
}

/// Capture the painted [RepaintBoundary] at [source] for a drag beginning at
/// [from]. Call [DragPreview.remove] at drop, cancellation or disposal.
DragPreview bindDragPreview(BuildContext source, CanvasPoint from) {
  final box = source.findRenderObject();
  if (box is! RenderRepaintBoundary || !box.attached || !box.hasSize) {
    throw ArgumentError(
      'The drag preview source must be a painted RepaintBoundary.',
    );
  }
  final overlay = Overlay.of(source, rootOverlay: true);
  final bounds = MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
  final image = box.toImageSync(pixelRatio: View.of(source).devicePixelRatio);
  return DragPreview._(overlay, image, bounds, from);
}
