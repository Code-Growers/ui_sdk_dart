import 'package:jaspr/jaspr.dart' show kIsWeb;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// HTML attributes for a disclosure that may be revealed by page search.
Map<String, String> hiddenAttrs(bool shown, bool findable) =>
    shown ? const {} : {'hidden': findable ? 'until-found' : ''};

@JS('Reflect.has')
external bool _hasProperty(JSObject target, String property);

/// Whether the current browser can reveal hidden content from page search.
bool supportsHiddenUntilFound() {
  if (!kIsWeb) return false;
  final body = web.document.body;
  return body != null && _hasProperty(body, 'onbeforematch');
}

/// Call [check] after the panel state changes. Call the binding to detach it.
class FindableBinding {
  const FindableBinding._(this.check, this._detach);
  final void Function() check;
  final void Function() _detach;
  void call() => _detach();
}

/// Maintains the hidden attribute when the browser reveals a closed panel.
/// The owner updates its state in [reveal] and renders its visibility.
FindableBinding bindFindable(
  web.HTMLElement element, {
  required bool Function() shown,
  required bool Function() findable,
  required void Function(web.Event) reveal,
}) {
  void check() {
    if (shown()) return;
    final hidden = element.getAttribute('hidden');
    if (findable()) {
      if (hidden != 'until-found')
        element.setAttribute('hidden', 'until-found');
    } else if (hidden == 'until-found') {
      element.setAttribute('hidden', '');
    }
  }

  check();
  final observer = _hasProperty(globalContext, 'MutationObserver')
      ? (web.MutationObserver(check.toJS)..observe(
          element,
          web.MutationObserverInit(
            attributes: true,
            attributeFilter: ['hidden'.toJS].toJS,
          ),
        ))
      : null;
  final listener = reveal.toJS;
  element.addEventListener('beforematch', listener);
  return FindableBinding._(check, () {
    observer?.disconnect();
    element.removeEventListener('beforematch', listener);
  });
}
