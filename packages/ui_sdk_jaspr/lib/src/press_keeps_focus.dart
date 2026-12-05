import 'package:universal_web/web.dart' as web;

const _fields =
    'input, textarea, select, [contenteditable]:not([contenteditable="false"])';

/// Cancels a press on [el] so it takes no focus, like a press on a list while
/// typing goes on in its field, or on a token's remove button while the caret
/// stays in the editor around it. A press on a field still focuses it, like a
/// search field in the list or one a portal renders from inside it; a field
/// around [el], like that editor, doesn't count. Upstream's `holdFocus`.
void holdFocus(web.Event event, web.Element? el) {
  final target = event.target;
  if (target is! web.Element) return;
  final field = target.closest(_fields);
  if (field != null && !field.contains(el)) return;
  event.preventDefault();
}

/// Both press events [holdFocus] cancels: Firefox moves focus on mousedown
/// even when pointerdown was canceled. Upstream's `pressKeepsFocus`. The part's
/// element is [el], or the element the listener is on.
Map<String, void Function(web.Event)> pressKeepsFocus([
  web.Element? Function()? el,
]) {
  void hold(web.Event event) =>
      holdFocus(event, el?.call() ?? event.currentTarget as web.Element?);
  return {'pointerdown': hold, 'mousedown': hold};
}
