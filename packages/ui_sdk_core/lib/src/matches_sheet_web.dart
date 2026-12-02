import 'dart:js_interop';
import 'dart:js_interop_unsafe';

bool matchesSheet() {
  final window = globalContext.getProperty<JSObject?>('window'.toJS);
  final matchMedia = window?.getProperty<JSAny?>('matchMedia'.toJS);
  if (window == null ||
      matchMedia == null ||
      !matchMedia.typeofEquals('function')) {
    return false;
  }
  final result =
      (matchMedia as JSFunction).callAsFunction(
            window,
            '(max-width: 640px) and (pointer: coarse)'.toJS,
          )
          as JSObject;
  return result.getProperty<JSBoolean>('matches'.toJS).toDart;
}
