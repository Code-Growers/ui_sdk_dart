import 'package:universal_web/web.dart' as web;

/// Whether a press landed on selectable text. Off the web, never.
bool pressedSelectableText(web.PointerEvent event) => false;
