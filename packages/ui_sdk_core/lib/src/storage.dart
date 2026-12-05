import 'dart:convert';

/// Where a [ValueStorage] keeps its value.
enum StorageKind { local, session, cookie }

/// localStorage or sessionStorage as a renderer reaches it, like the
/// browser's `Storage`. Each method may throw, like a blocked or full
/// storage does.
abstract interface class StorageArea {
  String? getItem(String key);
  void setItem(String key, String value);
  void removeItem(String key);
}

/// The browser's storage, as a renderer supplies it: its storage areas, its
/// `storage` event, and its cookies. Storages without one, like on a server,
/// read null and write nothing, except a cookie given the request's header.
abstract interface class StorageHost {
  /// The page's localStorage. Throws where reading it does, like in a
  /// sandboxed frame.
  StorageArea get localStorage;

  /// The page's sessionStorage. Throws where reading it does.
  StorageArea get sessionStorage;

  /// Hears the window's `storage` event, which another tab's write fires,
  /// with its key (null for a clear) and area. Returns the function that
  /// stops it.
  void Function() onStorage(
    void Function(String? key, StorageArea? area) listener,
  );

  /// `document.cookie`. Reading or writing it may throw.
  String get cookie;
  set cookie(String value);

  /// Whether the browser takes cookies, like `navigator.cookieEnabled`.
  bool get cookieEnabled;

  /// Whether the page is on HTTPS, so cookies default to `secure`.
  bool get secure;

  /// Hears cookies another tab changed or deleted, by their encoded names,
  /// where the browser has `cookieStore`. Returns the function that stops it.
  void Function() onCookieChange(void Function(List<String> names) listener);
}

/// Options for [ValueStorage.cookie].
final class CookieStorageOptions {
  const CookieStorageOptions({
    this.cookie,
    this.maxAge = 31536000,
    this.path = '/',
    this.domain,
    this.sameSite = 'lax',
    this.secure,
  });

  /// The request's `Cookie` header, so the server reads the same value the
  /// browser will.
  final String? cookie;

  /// How long the cookie lasts, in seconds.
  final int maxAge;

  /// The paths that send the cookie.
  final String path;

  /// The domain that sends the cookie. Defaults to the page's host.
  final String? domain;

  /// Whether other sites' requests send the cookie: `strict`, `lax` or `none`.
  final String sameSite;

  /// Whether only HTTPS requests send the cookie. Defaults to true on HTTPS
  /// pages.
  final bool? secure;
}

/// What [ValueStorage.script] puts on the component's root.
final class StorageScriptOptions {
  const StorageScriptOptions({required this.attribute, required this.values});

  /// The attribute that shows the value, which has to start with `data-`.
  final String attribute;

  /// The values it may show. Anything else saved leaves the root as the
  /// server rendered it.
  final List<String> values;
}

/// What every script reads with: the value saved under an ID, read once per
/// kind and ID however many scripts ask, and cached on the window. ES5, since
/// it runs before any bundle.
const readSavedScript =
    'function(k,i){var c=window.__uiSdkStorage||(window.__uiSdkStorage={}),n=k+":"+i;if(!(n in c)){var s=null;try{if(k==="cookie"){var m=("; "+document.cookie).split("; "+encodeURIComponent(i)+"=");if(m.length>1)s=decodeURIComponent(m[1].split(";")[0])}else s=(k==="local"?localStorage:sessionStorage).getItem(i)}catch(e){}c[n]=s}return c[n]}';

// Puts a value it allows on the element right before the script.
const _seed =
    'function(k,i,a,v){try{var s=($readSavedScript)(k,i),t=document.currentScript,r=t&&t.previousElementSibling;if(r&&s!==null&&v.indexOf(s)>-1)r.setAttribute(a,s)}catch(e){}}';

/// [value] as a JavaScript literal, with `<` escaped so it can't close the
/// script element around it.
String scriptLiteral(Object? value) =>
    jsonEncode(value).replaceAll('<', r'\u003c');

final _dataAttribute = RegExp(r'^data-[a-z0-9-]+$');

/// Whether [attribute] is a `data-*` attribute a script may set.
bool isDataAttribute(String attribute) => _dataAttribute.hasMatch(attribute);

// The listeners of every storage with one kind and ID, per host. Storages
// without a host never write, so they share one map.
final _listenersByHost = Expando<Map<String, Set<void Function(String?)>>>(
  'storage listeners',
);
final _serverListeners = <String, Set<void Function(String?)>>{};

Set<void Function(String?)> _listenersOf(
  StorageHost? host,
  StorageKind kind,
  String id,
) {
  final map = host == null
      ? _serverListeners
      : _listenersByHost[host] ??= <String, Set<void Function(String?)>>{};
  return map['${kind.name}:$id'] ??= <void Function(String?)>{};
}

// The areas that took a write. Only success is remembered: a full storage
// can take writes again once space frees up.
final _writable = Expando<bool>('writable storage areas');

const _probe = '__ui-sdk-storage__';

bool _canWrite(StorageArea area) {
  if (_writable[area] == true) return true;
  try {
    area.setItem(_probe, _probe);
    area.removeItem(_probe);
    _writable[area] = true;
    return true;
  } catch (_) {
    return false;
  }
}

/// A value kept under an ID: in localStorage, sessionStorage or a cookie.
/// Upstream's `createLocalStorage`, `createSessionStorage` and
/// `createCookieStorage`. Any of them can be unavailable, like without a
/// [StorageHost], in a sandboxed frame or with storage blocked, and then
/// reads return null and writes do nothing.
///
/// Every storage with the same host, kind and ID shares its listeners, so a
/// write through one reaches the others, which the browser's `storage` event
/// never reports to the page that wrote.
abstract class ValueStorage {
  /// A value kept in localStorage under [id], which lasts until it's removed
  /// and reaches every tab on the site. The server can't read it.
  factory ValueStorage.local(String id, {StorageHost? host}) =>
      _AreaStorage(StorageKind.local, id, host);

  /// A value kept in sessionStorage under [id], which lasts while the tab is
  /// open and stays in that tab. The server can't read it.
  factory ValueStorage.session(String id, {StorageHost? host}) =>
      _AreaStorage(StorageKind.session, id, host);

  /// A value kept in a cookie named [id], which the server reads from the
  /// request's `Cookie` header, so the value renders from the first render.
  factory ValueStorage.cookie(
    String id, {
    StorageHost? host,
    CookieStorageOptions options,
  }) = _CookieStorage;

  /// The ID the value is kept under: the storage key, or the cookie's name.
  String get id;

  /// Where the value is kept.
  StorageKind get kind;

  /// Whether the server reads the value too, so it renders right from the
  /// first render. True for cookies.
  bool get readsOnServer;

  /// The inline script a component renders right after its root, which puts
  /// the saved value on the root before hydration. Null for a cookie, since
  /// the server renders its value.
  String? script(StorageScriptOptions options);

  /// Whether storage appears available. A later write can still fail.
  bool available();

  /// The value kept under the ID, or null when nothing is or the storage is
  /// unavailable.
  String? get();

  /// Saves [value]. Returns false when writing is unavailable or fails.
  bool set(String value);

  /// Removes the value. Returns false when writing is unavailable or fails.
  bool remove();

  /// Hears the value change, through another storage with the same ID on the
  /// page or in another tab. Returns the function that stops it.
  void Function() subscribe(void Function(String? value) listener);
}

abstract base class _BaseStorage implements ValueStorage {
  _BaseStorage(this.kind, this.id, this.host) {
    if (id.isEmpty) {
      throw ArgumentError.value(
        id,
        'id',
        'A storage needs an ID, like ValueStorage.local("color-scheme").',
      );
    }
  }

  @override
  final StorageKind kind;
  @override
  final String id;
  final StorageHost? host;

  late final _listeners = _listenersOf(host, kind, id);

  bool _write(String? value);
  void Function() _watch(void Function() heard);

  bool _save(String? value) {
    if (!_write(value)) return false;
    for (final listener in [..._listeners]) {
      listener(value);
    }
    return true;
  }

  @override
  bool set(String value) => _save(value);

  @override
  bool remove() => _save(null);

  @override
  void Function() subscribe(void Function(String? value) listener) {
    // A wrapper per subscription, so the same listener subscribed twice
    // stops once per call.
    void entry(String? value) => listener(value);
    _listeners.add(entry);
    final unwatch = _watch(() => listener(get()));
    return () {
      _listeners.remove(entry);
      unwatch();
    };
  }
}

final class _AreaStorage extends _BaseStorage {
  _AreaStorage(super.kind, super.id, super.host);

  StorageArea? _area() {
    final host = this.host;
    if (host == null) return null;
    try {
      return kind == StorageKind.local
          ? host.localStorage
          : host.sessionStorage;
    } catch (_) {
      return null;
    }
  }

  @override
  bool get readsOnServer => false;

  @override
  String script(StorageScriptOptions options) {
    if (!isDataAttribute(options.attribute)) {
      throw ArgumentError.value(
        options.attribute,
        'attribute',
        'A storage script only sets data-* attributes',
      );
    }
    final args = [
      kind.name,
      id,
      options.attribute,
      options.values,
    ].map(scriptLiteral).join(',');
    return '($_seed)($args)';
  }

  @override
  bool available() {
    final area = _area();
    return area != null && _canWrite(area);
  }

  @override
  String? get() {
    try {
      return _area()?.getItem(id);
    } catch (_) {
      return null;
    }
  }

  @override
  bool _write(String? value) {
    final area = _area();
    if (area == null) return false;
    try {
      if (value == null) {
        area.removeItem(id);
      } else {
        area.setItem(id, value);
      }
      return true;
    } catch (_) {
      // Blocked, or full.
      return false;
    }
  }

  @override
  void Function() _watch(void Function() heard) {
    final host = this.host;
    if (host == null) return () {};
    return host.onStorage((key, area) {
      if (key != id && key != null) return;
      if (!identical(area, _area())) return;
      heard();
    });
  }
}

String? _cookieValue(String? header, String name) {
  if (header == null || header.isEmpty) return null;
  for (final pair in header.split(';')) {
    final at = pair.indexOf('=');
    if (at < 0 || pair.substring(0, at).trim() != name) continue;
    try {
      return Uri.decodeComponent(pair.substring(at + 1).trim());
    } catch (_) {
      return null;
    }
  }
  return null;
}

final class _CookieStorage extends _BaseStorage {
  _CookieStorage(
    String id, {
    StorageHost? host,
    this.options = const CookieStorageOptions(),
  }) : name = Uri.encodeComponent(id),
       super(StorageKind.cookie, id, host);

  final CookieStorageOptions options;
  final String name;

  bool _enabled() {
    final host = this.host;
    if (host == null) return false;
    try {
      host.cookie;
      return host.cookieEnabled;
    } catch (_) {
      return false;
    }
  }

  @override
  bool get readsOnServer => true;

  @override
  String? script(StorageScriptOptions options) => null;

  /// On the server, a cookie with a request header is available for reading
  /// only.
  @override
  bool available() => host == null ? options.cookie != null : _enabled();

  @override
  String? get() {
    final host = this.host;
    if (host == null) return _cookieValue(options.cookie, name);
    try {
      return _cookieValue(host.cookie, name);
    } catch (_) {
      return null;
    }
  }

  /// For cookies, true means the assignment didn't throw; it doesn't confirm
  /// the cookie was saved.
  @override
  bool _write(String? value) {
    final host = this.host;
    if (host == null || !_enabled()) return false;
    final secure = options.secure ?? host.secure;
    final parts = [
      '$name=${value == null ? '' : Uri.encodeComponent(value)}',
      'path=${options.path}',
      'max-age=${value == null ? 0 : options.maxAge}',
      'samesite=${options.sameSite}',
      if (options.domain case final domain?) 'domain=$domain',
      if (secure) 'secure',
    ];
    try {
      host.cookie = parts.join('; ');
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void Function() _watch(void Function() heard) {
    final host = this.host;
    if (host == null) return () {};
    return host.onCookieChange((names) {
      if (names.contains(name)) heard();
    });
  }
}
