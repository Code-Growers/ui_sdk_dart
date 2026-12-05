// Ported from upstream packages/core/test/preference.test.ts. Upstream runs
// in jsdom; here a fake window's storage stands in. The cases that run the
// preferences script in a document need a browser: only what the script's
// text and the storage show is checked here.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'storage_fakes.dart';

const tones = ['default', 'light', 'medium', 'dark'];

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

  test('needs a data attribute and a default among its values', () {
    expect(
      () => Preference(
        values: tones,
        defaultValue: 'default',
        attribute: 'class',
      ),
      throwsA(
        isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          contains('data-*'),
        ),
      ),
    );
    expect(
      () => Preference(
        values: tones,
        defaultValue: 'sepia',
        attribute: 'data-skin-tone',
      ),
      throwsA(
        isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          contains("isn't one"),
        ),
      ),
    );
  });

  test('keeps a value, saves it, and refuses values outside its list', () {
    final changes = <(String, PreferenceReason)>[];
    final skinTone = Preference(
      values: tones,
      defaultValue: 'default',
      attribute: 'data-skin-tone',
      storage: ValueStorage.local('skin-tone', host: host),
      onValueChange: (change) => changes.add((change.value, change.reason)),
    );
    expect(skinTone.get(), const PreferenceState('default'));
    expect(identical(skinTone.get(), skinTone.get()), isTrue);
    expect(skinTone.set('dark', reason: PreferenceReason.itemPress), isTrue);
    expect(host.local.items['skin-tone'], 'dark');
    expect(skinTone.set('purple'), isFalse);
    expect(changes, [('dark', PreferenceReason.itemPress)]);
  });

  test('reads a saved value back once something subscribes, and goes back to '
      "the default once it's removed", () {
    host.local.items['skin-tone'] = 'medium';
    final reasons = <PreferenceReason>[];
    final skinTone = Preference(
      values: tones,
      defaultValue: 'default',
      attribute: 'data-skin-tone',
      storage: ValueStorage.local('skin-tone', host: host),
      onValueChange: (change) => reasons.add(change.reason),
    );
    expect(skinTone.initialState.value, 'default');
    expect(skinTone.get().value, 'medium');
    final stop = skinTone.subscribe((_) {});
    expect(skinTone.get().value, 'medium');
    ValueStorage.local('skin-tone', host: host).remove();
    expect(skinTone.get().value, 'default');
    stop();
    expect(reasons, [PreferenceReason.restore, PreferenceReason.storageSync]);
  });

  test("a cookie starts the value right away, as the server's does", () {
    host.cookies['skin-tone'] = 'dark';
    final skinTone = Preference(
      values: tones,
      defaultValue: 'default',
      attribute: 'data-skin-tone',
      storage: ValueStorage.cookie('skin-tone', host: host),
    );
    expect(skinTone.initialState.value, 'dark');
  });

  test('the script shows the default for nothing saved, a value it '
      "doesn't allow, or no storage", () {
    host.local.items['skin-tone'] = '"><img src=x onerror=alert(1)>';
    final saved = Preference(
      values: tones,
      defaultValue: 'light',
      attribute: 'data-skin-tone',
      storage: ValueStorage.local('skin-tone', host: host),
      global: true,
    );
    final density = Preference(
      values: const ['comfortable', 'compact'],
      defaultValue: 'comfortable',
      attribute: 'data-density',
      global: true,
    );
    final script = preferencesScript([saved, density]);
    expect(script, isNot(contains('<img')));
    // Each preference's storage, attribute, place, values and default,
    // which the script falls back to for a value it doesn't allow.
    expect(
      script,
      contains(
        '[["local","skin-tone","data-skin-tone",true,'
        '["default","light","medium","dark"],"light"],'
        '[null,null,"data-density",true,["comfortable","compact"],'
        '"comfortable"]]',
      ),
    );
  });

  test(
    'the script and the storage read the same cookie when two share a name',
    () {
      // Two cookies named alike, like one for the host and one for its
      // domain. The browser lists the most specific first, and both readers
      // take it.
      host.cookieOverride = 'skin-tone=dark; other=1; skin-tone=light';
      final storage = ValueStorage.cookie('skin-tone', host: host);
      final skinTone = Preference(
        values: tones,
        defaultValue: 'default',
        attribute: 'data-skin-tone',
        storage: storage,
        global: true,
      );
      expect(preferencesScript([skinTone]), contains('"cookie","skin-tone"'));
      expect(storage.get(), 'dark');
      expect(skinTone.initialState.value, 'dark');
    },
  );

  test("follow keeps a primitive's key in step after a microtask", () async {
    host.local.items['skin-tone'] = 'dark';
    final skinTone = Preference(
      values: tones,
      defaultValue: 'default',
      attribute: 'data-skin-tone',
      storage: ValueStorage.local('skin-tone', host: host),
    );
    var state = skinTone.initialState;
    cleanups.add(skinTone.follow((get: () => state, set: (s) => state = s)));
    expect(state.value, 'default');
    await Future<void>.microtask(() {});
    expect(state.value, 'dark');
  });

  test('a value set before anything subscribes shows, even when saving it '
      'failed', () {
    host.local.items['skin-tone'] = 'medium';
    final storage = ValueStorage.local('skin-tone', host: host);
    final skinTone = Preference(
      values: tones,
      defaultValue: 'default',
      attribute: 'data-skin-tone',
      storage: UnsavedStorage(storage),
    );
    expect(skinTone.get().value, 'medium');
    skinTone.set('dark');
    expect(skinTone.get().value, 'dark');
  });

  test('setting the default before anything subscribes goes through when a '
      'different value is saved', () {
    host.local.items['skin-tone'] = 'dark';
    final skinTone = Preference(
      values: tones,
      defaultValue: 'default',
      attribute: 'data-skin-tone',
      storage: ValueStorage.local('skin-tone', host: host),
    );
    expect(skinTone.get().value, 'dark');
    expect(skinTone.set('default'), isTrue);
    expect(skinTone.get().value, 'default');
    expect(host.local.items['skin-tone'], 'default');
  });
}
