// Ported from upstream packages/core/test/storage-server.test.ts. A storage
// without a StorageHost is on the server.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('localStorage and sessionStorage are unavailable on the server', () {
    for (final storage in [
      ValueStorage.local('color-scheme'),
      ValueStorage.session('color-scheme'),
    ]) {
      expect(storage.available(), isFalse);
      expect(storage.readsOnServer, isFalse);
      expect(storage.get(), isNull);
      expect(storage.set('dark'), isFalse);
      expect(storage.subscribe((_) {}), isA<void Function()>());
    }
  });

  test("a cookie reads the request's Cookie header on the server", () {
    final storage = ValueStorage.cookie(
      'color-scheme',
      options: const CookieStorageOptions(
        cookie: 'density=compact; color-scheme=dark',
      ),
    );
    expect(storage.available(), isTrue);
    expect(storage.get(), 'dark');
    expect(storage.set('light'), isFalse);
  });

  test("a cookie without the request's header reads nothing", () {
    final storage = ValueStorage.cookie('color-scheme');
    expect(storage.available(), isFalse);
    expect(storage.get(), isNull);
  });
}
