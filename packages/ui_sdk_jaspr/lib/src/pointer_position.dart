import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// PointerEvent can report fractional CSS pixels even though the generated
// MouseEvent bindings read clientX and clientY as integers.
extension type _ClientCoordinates(JSObject _) implements JSObject {
  external double get clientX;
  external double get clientY;
}

extension ViewportCoordinates on web.MouseEvent {
  double get viewportX => _ClientCoordinates(this).clientX;
  double get viewportY => _ClientCoordinates(this).clientY;
}

@JS('Reflect.has')
external bool _hasProperty(JSObject target, String property);

/// Hardware samples that preceded this dispatched move, when the browser supplies them.
extension PointerHistory on web.PointerEvent {
  List<web.PointerEvent> get coalescedSamples =>
      _hasProperty(this, 'getCoalescedEvents')
      ? getCoalescedEvents().toDart
      : const [];
}

/// Captures [pointerId] on [element]. A pointer the page made up, like a
/// synthetic or already released one, has nothing to capture, which Firefox
/// reports by throwing.
void capturePointer(web.Element element, int pointerId) {
  try {
    element.setPointerCapture(pointerId);
  } catch (_) {}
}
