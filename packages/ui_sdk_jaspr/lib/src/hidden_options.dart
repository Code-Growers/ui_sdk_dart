import 'package:universal_web/web.dart' as web;

/// Whether the page shows [el]: it isn't inert or hidden, by itself or by an
/// ancestor.
bool pageShows(web.Element el) =>
    el.closest('[inert]') == null &&
    el.checkVisibility(web.CheckVisibilityOptions(visibilityProperty: true));

/// Tells which options of a list the page hides. A list that isn't showing,
/// like a closed popup's, hides none.
bool Function(String value) optionsHiddenIn(
  web.Element? Function() list,
  web.Element? Function(String value) option,
) => (value) {
  final root = list();
  if (root == null || !pageShows(root)) return false;
  final el = option(value);
  return el != null && el.isConnected && !pageShows(el);
};
