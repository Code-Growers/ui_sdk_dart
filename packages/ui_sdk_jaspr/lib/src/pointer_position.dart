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
