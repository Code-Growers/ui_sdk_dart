import 'package:jaspr/jaspr.dart' show kIsWeb;
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

@JS('Reflect.get')
external JSAny? _get(JSObject target, String property);

/// Lets the devtools check DOM events against the reason vocabulary and read
/// their `defaultPrevented`. Idempotent; a no-op off the web or in release.
void installDevEventChecks() {
  if (!kIsWeb || !SdkDevtools.enabled || SdkDevtools.eventIs != null) return;
  SdkDevtools.eventIs = (event, type) =>
      event is JSObject && event.instanceOfString(type);
  SdkDevtools.describeEvent = (event) {
    if (event is! JSObject || !event.instanceOfString('Event')) {
      return (name: '${event.runtimeType}', type: '');
    }
    final e = event as web.Event;
    final constructor = _get(event, 'constructor') as JSObject;
    final name = (_get(constructor, 'name') as JSString).toDart;
    return (name: name, type: e.type);
  };
  final fallback = SdkDevtools.defaultPrevented;
  SdkDevtools.defaultPrevented = (event) =>
      event is JSObject && event.instanceOfString('Event')
      ? (event as web.Event).defaultPrevented
      : fallback(event);
}
