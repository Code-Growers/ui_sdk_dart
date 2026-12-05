import 'package:ui_sdk_core/ui_sdk_core.dart' show StorageArea, StorageHost;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'cookie_store_stub.dart'
    if (dart.library.js_interop) 'cookie_store_web.dart';

final class _WebArea implements StorageArea {
  _WebArea(this.raw);
  final web.Storage raw;

  @override
  String? getItem(String key) => raw.getItem(key);

  @override
  void setItem(String key, String value) => raw.setItem(key, value);

  @override
  void removeItem(String key) => raw.removeItem(key);
}

final class _WebStorageHost implements StorageHost {
  _WebStorageHost(this._window);
  final web.Window _window;
  _WebArea? _local, _session;

  // The same wrapper while the window hands out the same storage, so a
  // storage can tell its own area from the other in a `storage` event.
  static _WebArea _keep(_WebArea? kept, web.Storage raw) =>
      kept != null && kept.raw.strictEquals(raw).toDart ? kept : _WebArea(raw);

  @override
  StorageArea get localStorage => _local = _keep(_local, _window.localStorage);

  @override
  StorageArea get sessionStorage =>
      _session = _keep(_session, _window.sessionStorage);

  StorageArea? _areaOf(web.Storage? raw) {
    if (raw == null) return null;
    for (final read in [() => localStorage, () => sessionStorage]) {
      try {
        final area = read() as _WebArea;
        if (area.raw.strictEquals(raw).toDart) return area;
      } catch (_) {
        // Blocked: the event can't be about this area.
      }
    }
    return _WebArea(raw);
  }

  @override
  void Function() onStorage(
    void Function(String? key, StorageArea? area) listener,
  ) {
    final onEvent = ((web.StorageEvent event) => listener(
      event.key,
      _areaOf(event.storageArea),
    )).toJS;
    _window.addEventListener('storage', onEvent);
    return () => _window.removeEventListener('storage', onEvent);
  }

  @override
  String get cookie => _window.document.cookie;

  @override
  set cookie(String value) => _window.document.cookie = value;

  @override
  bool get cookieEnabled => _window.navigator.cookieEnabled;

  @override
  bool get secure => _window.location.protocol == 'https:';

  @override
  void Function() onCookieChange(void Function(List<String> names) listener) =>
      listenCookieStore(_window, listener);
}

final _hosts = Expando<_WebStorageHost>('storage hosts');

/// The storage of [window], the page's own by default, for [ValueStorage]'s
/// `host`: its localStorage, sessionStorage, `storage` event and cookies.
/// The same host for the same window, so storages on it with one ID hear
/// each other's writes.
StorageHost webStorageHost([web.Window? window]) {
  final view = window ?? web.window;
  return _hosts[view] ??= _WebStorageHost(view);
}
