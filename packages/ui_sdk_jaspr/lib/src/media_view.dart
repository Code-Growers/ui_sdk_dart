import 'package:ui_sdk_core/ui_sdk_core.dart'
    show MediaQueryView, MediaQueryWatch;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

final class _WebQuery implements MediaQueryWatch {
  _WebQuery(this._list);
  final web.MediaQueryList _list;

  @override
  bool get matches => _list.matches;

  @override
  String get media => _list.media;

  @override
  void Function() listen(void Function() onChange) {
    final listener = ((web.Event _) => onChange()).toJS;
    _list.addEventListener('change', listener);
    return () => _list.removeEventListener('change', listener);
  }
}

final class _WebMediaView implements MediaQueryView {
  _WebMediaView(this._window);
  final web.Window _window;

  @override
  MediaQueryWatch matchMedia(String query) =>
      _WebQuery(_window.matchMedia(query));
}

final _views = Expando<_WebMediaView>('media views');

/// The media queries of [window], the page's own by default, for
/// [PointerKind] and other preferences. The same view for the same window,
/// so the pointer kinds on it share their queries.
MediaQueryView webMediaView([web.Window? window]) {
  final view = window ?? web.window;
  return _views[view] ??= _WebMediaView(view);
}
