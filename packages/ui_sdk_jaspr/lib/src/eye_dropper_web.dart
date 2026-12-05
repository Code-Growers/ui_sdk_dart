import 'package:universal_web/js_interop.dart';

import 'dart:js_interop_unsafe';

@JS('EyeDropper')
extension type _EyeDropper._(JSObject _) implements JSObject {
  external _EyeDropper();
  external JSPromise<_ColorResult> open();
}

extension type _ColorResult._(JSObject _) implements JSObject {
  external String get sRGBHex;
}

bool get eyeDropperAvailable => globalContext.has('EyeDropper');
Future<String?> pickScreenColor() async {
  if (!eyeDropperAvailable) return null;
  try {
    return (await _EyeDropper().open().toDart).sRGBHex;
  } catch (error) {
    if (error.toString().contains('AbortError')) return null;
    rethrow;
  }
}
