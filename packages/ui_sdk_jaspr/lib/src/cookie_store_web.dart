import 'package:universal_web/js_interop.dart';

import 'dart:js_interop_unsafe';

import 'package:universal_web/web.dart' as web;

List<String> _names(JSObject event, String key) {
  final list = event.getProperty<JSArray<JSObject>?>(key.toJS)?.toDart;
  return [
    for (final cookie in list ?? const <JSObject>[])
      if (cookie.getProperty<JSString?>('name'.toJS)?.toDart case final name?)
        name,
  ];
}

/// Hears the cookies another tab changes or deletes, by name, through
/// `cookieStore`, where the browser has it. Returns the function that stops
/// it.
void Function() listenCookieStore(
  web.Window window,
  void Function(List<String> names) listener,
) {
  final store = (window as JSObject).getProperty<JSObject?>('cookieStore'.toJS);
  if (store == null || !store.has('addEventListener')) return () {};
  final target = store as web.EventTarget;
  final onChange = ((web.Event event) {
    final raw = event as JSObject;
    listener([..._names(raw, 'changed'), ..._names(raw, 'deleted')]);
  }).toJS;
  target.addEventListener('change', onChange);
  return () => target.removeEventListener('change', onChange);
}
