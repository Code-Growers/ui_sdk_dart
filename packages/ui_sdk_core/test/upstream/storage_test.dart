// Ported from upstream packages/core/test/storage.test.ts. Upstream runs in
// jsdom; here a fake window's storage stands in, as a renderer supplies it.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'storage_fakes.dart';

void main() {
  late FakeStorageHost host;
  var cleanups = <void Function()>[];
  setUp(() => host = FakeStorageHost());
  tearDown(() {
    for (final cleanup in cleanups) {
      cleanup();
    }
    cleanups = [];
  });

  test('needs an ID', () {
    expect(
      () => ValueStorage.local('', host: host),
      throwsA(
        isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          contains('needs an ID'),
        ),
      ),
    );
  });

  test('keeps, reads and removes a value in localStorage', () {
    final storage = ValueStorage.local('color-scheme', host: host);
    expect(storage.available(), isTrue);
    expect(storage.get(), isNull);
    expect(storage.set('dark'), isTrue);
    expect(host.local.items['color-scheme'], 'dark');
    expect(ValueStorage.local('color-scheme', host: host).get(), 'dark');
    expect(storage.remove(), isTrue);
    expect(storage.get(), isNull);
  });

  test('localStorage and sessionStorage keep separate values', () {
    ValueStorage.local('color-scheme', host: host).set('dark');
    expect(ValueStorage.session('color-scheme', host: host).get(), isNull);
    ValueStorage.session('color-scheme', host: host).set('light');
    expect(host.session.items['color-scheme'], 'light');
    expect(ValueStorage.local('color-scheme', host: host).get(), 'dark');
  });

  test(
    "storages with the same ID hear each other's writes, and others don't",
    () {
      final heard = <String?>[];
      final other = <String?>[];
      cleanups.add(
        ValueStorage.local('color-scheme', host: host).subscribe(heard.add),
      );
      cleanups.add(
        ValueStorage.local('density', host: host).subscribe(other.add),
      );
      cleanups.add(
        ValueStorage.session('color-scheme', host: host).subscribe(other.add),
      );
      final writer = ValueStorage.local('color-scheme', host: host);
      writer.set('dark');
      writer.remove();
      expect(heard, ['dark', null]);
      expect(other, isEmpty);
    },
  );

  test("hears another tab's write through the storage event", () {
    final heard = <String?>[];
    cleanups.add(
      ValueStorage.local('color-scheme', host: host).subscribe(heard.add),
    );
    host.local.items['color-scheme'] = 'light';
    host.dispatchStorage('color-scheme', host.local);
    host.dispatchStorage('density', host.local);
    host.dispatchStorage('color-scheme', host.session);
    expect(heard, ['light']);
  });

  test('a blocked storage reads null and writes nothing', () {
    host.localGetter = () => throw StateError('SecurityError: Blocked');
    final storage = ValueStorage.local('color-scheme', host: host);
    expect(storage.available(), isFalse);
    expect(storage.get(), isNull);
    expect(storage.set('dark'), isFalse);
  });

  test('a full storage reports the write failed', () {
    final full = _FullArea(probeFits: true);
    host.sessionGetter = () => full;
    expect(
      ValueStorage.session('color-scheme', host: host).set('dark'),
      isFalse,
    );
  });

  test('keeps a value in a cookie, encoded, and removes it', () {
    final storage = ValueStorage.cookie('color-scheme', host: host);
    expect(storage.readsOnServer, isTrue);
    expect(storage.available(), isTrue);
    expect(storage.set('dark; or not'), isTrue);
    expect(host.cookie, contains('color-scheme=dark%3B%20or%20not'));
    expect(
      ValueStorage.cookie('color-scheme', host: host).get(),
      'dark; or not',
    );
    storage.remove();
    expect(storage.get(), isNull);
  });

  test('a storage that was full takes writes again once space frees up, and '
      'reads while full', () {
    final area = _FullArea(probeFits: false)..items['color-scheme'] = 'dark';
    host.sessionGetter = () => area;
    final storage = ValueStorage.session('color-scheme', host: host);
    expect(storage.available(), isFalse);
    expect(storage.set('light'), isFalse);
    expect(storage.get(), 'dark');
    area.full = false;
    expect(storage.available(), isTrue);
    expect(storage.set('light'), isTrue);
    expect(ValueStorage.session('color-scheme', host: host).get(), 'light');
  });
}

/// A storage that throws on writes while [full], except for the probe a
/// storage writes to see whether it's available when [probeFits].
class _FullArea extends FakeArea {
  _FullArea({required this.probeFits});
  final bool probeFits;
  var full = true;

  @override
  void setItem(String key, String value) {
    if (full && !(probeFits && key == '__ui-sdk-storage__')) {
      throw StateError('QuotaExceededError: Full');
    }
    super.setItem(key, value);
  }
}
