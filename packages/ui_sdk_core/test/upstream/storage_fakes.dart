import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A storage area like the browser's, kept in a map.
class FakeArea implements StorageArea {
  final items = <String, String>{};
  var reads = 0;

  @override
  String? getItem(String key) {
    reads++;
    return items[key];
  }

  @override
  void setItem(String key, String value) => items[key] = value;

  @override
  void removeItem(String key) => items.remove(key);
}

/// A browser window's storage, as a renderer would supply it: two areas
/// whose getters a test can replace, like a sandboxed frame's that throw, a
/// `storage` event a test fires, and `document.cookie`.
class FakeStorageHost implements StorageHost {
  final local = FakeArea();
  final session = FakeArea();
  StorageArea Function()? localGetter;
  StorageArea Function()? sessionGetter;
  final _storageListeners = <void Function(String?, StorageArea?)>[];
  final _cookieListeners = <void Function(List<String>)>[];

  /// The jar, by encoded name, in the order the browser lists them.
  final cookies = <String, String>{};

  /// What `document.cookie` reads instead of the jar, when set.
  String? cookieOverride;

  /// The last string written to `document.cookie`.
  String? lastCookieWrite;

  @override
  StorageArea get localStorage => (localGetter ?? () => local)();

  @override
  StorageArea get sessionStorage => (sessionGetter ?? () => session)();

  @override
  void Function() onStorage(
    void Function(String? key, StorageArea? area) listener,
  ) {
    _storageListeners.add(listener);
    return () => _storageListeners.remove(listener);
  }

  /// Fires the window's `storage` event, as another tab's write does.
  void dispatchStorage(String? key, StorageArea? area) {
    for (final listener in [..._storageListeners]) {
      listener(key, area);
    }
  }

  @override
  String get cookie =>
      cookieOverride ??
      [
        for (final MapEntry(:key, :value) in cookies.entries) '$key=$value',
      ].join('; ');

  // Like the browser: `name=value; path=/; max-age=0` removes it.
  @override
  set cookie(String value) {
    lastCookieWrite = value;
    final parts = value.split(';').map((part) => part.trim()).toList();
    final at = parts.first.indexOf('=');
    final name = parts.first.substring(0, at);
    if (parts.contains('max-age=0')) {
      cookies.remove(name);
    } else {
      cookies[name] = parts.first.substring(at + 1);
    }
  }

  @override
  bool get cookieEnabled => true;

  @override
  bool get secure => false;

  @override
  void Function() onCookieChange(void Function(List<String> names) listener) {
    _cookieListeners.add(listener);
    return () => _cookieListeners.remove(listener);
  }
}

/// A storage whose writes all fail, around another, like upstream's
/// `{ ...storage, set: () => false }`.
class UnsavedStorage implements ValueStorage {
  UnsavedStorage(this.inner);
  final ValueStorage inner;

  @override
  String get id => inner.id;
  @override
  StorageKind get kind => inner.kind;
  @override
  bool get readsOnServer => inner.readsOnServer;
  @override
  String? script(StorageScriptOptions options) => inner.script(options);
  @override
  bool available() => inner.available();
  @override
  String? get() => inner.get();
  @override
  bool set(String value) => false;
  @override
  bool remove() => inner.remove();
  @override
  void Function() subscribe(void Function(String? value) listener) =>
      inner.subscribe(listener);
}
