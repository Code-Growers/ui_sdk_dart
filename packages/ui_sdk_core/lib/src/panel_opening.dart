/// Mount skips entrance keyframes. A search match opens immediately.
enum PanelOpening { mount, instant, animate }

/// A controlled parent can accept a search on a later render. As upstream
/// does, attribute its next value to the search for at most 100 milliseconds.
class PanelOpeningRequest {
  PanelOpeningRequest({required bool findInPage})
    : _search = findInPage ? (Stopwatch()..start()) : null;
  final Stopwatch? _search;
  PanelOpening get opening =>
      _search != null && _search.elapsedMilliseconds < 100
      ? PanelOpening.instant
      : PanelOpening.animate;
}
