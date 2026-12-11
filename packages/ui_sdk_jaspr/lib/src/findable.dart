import 'package:jaspr/jaspr.dart' show kIsWeb;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'layer_styles.dart';

/// HTML attributes for a disclosure that may be revealed by page search.
Map<String, String> hiddenAttrs(bool shown, bool findable) {
  if (!shown && !findable) ensureHiddenGuard();
  return shown ? const {} : {'hidden': findable ? 'until-found' : ''};
}

/// Writes, once, the rule that keeps a hidden part hidden against author CSS
/// that sets its `display`, as upstream does for kept, hidden parts.
void ensureHiddenGuard() {
  if (!kIsWeb || web.document.getElementById('ui-sdk-hidden') != null) return;
  final style = web.document.createElement('style')
    ..id = 'ui-sdk-hidden'
    ..textContent = hiddenPartsRule;
  (web.document.head ?? web.document.documentElement)?.append(style);
}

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
    final hidden = element.getAttribute('hidden');
    if (shown()) {
      if (hidden == 'until-found') {
        element.removeAttribute('hidden');
      }
      return;
    }
    if (findable()) {
      if (hidden != 'until-found') {
        element.setAttribute('hidden', 'until-found');
      }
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
