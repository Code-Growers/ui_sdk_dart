import 'package:universal_web/web.dart' as web;

/// Hears `cookieStore` changes by cookie name. Off the web, never.
void Function() listenCookieStore(
  web.Window window,
  void Function(List<String> names) listener,
) => () {};
