import 'package:universal_web/web.dart' as web;

/// An element to focus, or a lookup to run when the popup moves focus.
class PopupFocusTarget {
  const PopupFocusTarget.element(web.HTMLElement element)
    : _element = element,
      _lookup = null;

  const PopupFocusTarget.resolve(web.HTMLElement? Function() lookup)
    : _lookup = lookup,
      _element = null;

  final web.HTMLElement? _element;
  final web.HTMLElement? Function()? _lookup;

  web.HTMLElement? call() => _lookup?.call() ?? _element;
}
