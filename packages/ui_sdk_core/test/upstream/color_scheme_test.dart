// Ported from upstream packages/core/test/color-scheme.test.ts. A fake view
// stands in for the window, so each test owns its query, and a fake window's
// storage for jsdom's. A primitive's part binding stands in for an adapter.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'storage_fakes.dart';

/// A window whose `prefers-color-scheme: dark` query a test can flip. A
/// browser without the feature reports the query's media as "not all".
final class _Page implements MediaQueryView {
  _Page([this.dark = false, this.supported = true]);
  bool dark;
  final bool supported;
  var queries = 0;
  final listeners = <void Function()>{};

  @override
  MediaQueryWatch matchMedia(String query) {
    queries++;
    return _Query(this);
  }

  void setDark(bool next) {
    dark = next;
    for (final listener in [...listeners]) {
      listener();
    }
  }
}

final class _Query implements MediaQueryWatch {
  _Query(this.page);
  final _Page page;

  @override
  String get media =>
      page.supported ? '(prefers-color-scheme: dark)' : 'not all';

  @override
  bool get matches => page.supported && page.dark;

  @override
  void Function() listen(void Function() onChange) {
    page.listeners.add(onChange);
    return () => page.listeners.remove(onChange);
  }
}

ColorSchemeState state(ColorSchemeValue value, SystemColorScheme system) =>
    ColorSchemeState(value: value, system: system);

Future<void> tick() => Future<void>.microtask(() {});

const system = ColorSchemeValue.system;
const light = ColorSchemeValue.light;
const dark = ColorSchemeValue.dark;

void main() {
  var cleanups = <void Function()>[];
  tearDown(() {
    for (final cleanup in cleanups) {
      cleanup();
    }
    cleanups = [];
  });

  test("system follows the browser's preference, and shows it", () {
    final page = _Page(true);
    final colorScheme = ColorSchemePreference(view: page);
    expect(colorScheme.get(), state(system, SystemColorScheme.dark));
    expect(colorScheme.get().resolved, SystemColorScheme.dark);
    page.setDark(false);
    expect(colorScheme.get(), state(system, SystemColorScheme.light));
    expect(colorScheme.get().resolved, SystemColorScheme.light);
  });

  test('a chosen scheme shows whatever the browser prefers', () {
    final page = _Page(true);
    final colorScheme = ColorSchemePreference(view: page, defaultValue: light);
    expect(colorScheme.get(), state(light, SystemColorScheme.dark));
    expect(colorScheme.get().resolved, SystemColorScheme.light);
  });

  test('get returns the same object until something changes', () {
    final page = _Page();
    final colorScheme = ColorSchemePreference(view: page);
    final first = colorScheme.get();
    expect(identical(colorScheme.get(), first), isTrue);
    page.setDark(true);
    expect(identical(colorScheme.get(), first), isFalse);
  });

  test('set changes the scheme through onValueChange, with its reason', () {
    final page = _Page(true);
    final changes = <(ColorSchemeValue, PreferenceReason, ChangeSource)>[];
    final colorScheme = ColorSchemePreference(
      view: page,
      onValueChange: (change) =>
          changes.add((change.value, change.reason, change.source)),
    );
    final heard = <ColorSchemeState>[];
    cleanups.add(colorScheme.subscribe(heard.add));
    expect(colorScheme.set(light), isTrue);
    expect(colorScheme.set(light), isFalse);
    expect(colorScheme.set(system, reason: PreferenceReason.itemPress), isTrue);
    expect(changes, [
      (light, PreferenceReason.imperative, ChangeSource.programmatic),
      (system, PreferenceReason.itemPress, ChangeSource.programmatic),
    ]);
    expect(heard.map((state) => state.resolved), [
      SystemColorScheme.light,
      SystemColorScheme.dark,
    ]);
  });

  test('a canceled change keeps the scheme', () {
    final colorScheme = ColorSchemePreference(
      onValueChange: (change) => change.cancel(),
    );
    expect(colorScheme.set(dark), isFalse);
    expect(colorScheme.get().value, system);
  });

  test('onSystemValueChange hears the browser while something subscribes', () {
    final page = _Page();
    final heard = <SystemColorScheme>[];
    final colorScheme = ColorSchemePreference(
      view: page,
      onSystemValueChange: heard.add,
    );
    page.setDark(true);
    final stop = colorScheme.subscribe((_) {});
    page.setDark(false);
    page.setDark(true);
    stop();
    page.setDark(false);
    expect(heard, [SystemColorScheme.light, SystemColorScheme.dark]);
  });

  test(
    'color schemes on one window share one query and one change listener',
    () {
      final page = _Page();
      final first = ColorSchemePreference(view: page);
      final second = ColorSchemePreference(view: page, defaultValue: dark);
      final stops = [
        first.subscribe((_) {}),
        first.subscribe((_) {}),
        second.subscribe((_) {}),
      ];
      expect(page.queries, 1);
      expect(page.listeners, hasLength(1));
      for (final stop in stops) {
        stop();
      }
      expect(page.listeners, isEmpty);
    },
  );

  test('the same listener subscribed twice stops once per call', () {
    final page = _Page();
    final colorScheme = ColorSchemePreference(view: page);
    final heard = <SystemColorScheme>[];
    void listener(ColorSchemeState state) => heard.add(state.system);
    final stopFirst = colorScheme.subscribe(listener);
    cleanups.add(colorScheme.subscribe(listener));
    stopFirst();
    stopFirst();
    page.setDark(true);
    expect(heard, [SystemColorScheme.dark]);
  });

  test('a browser without prefers-color-scheme keeps the initial preference, '
      'with no listener', () {
    final page = _Page(true, false);
    final colorScheme = ColorSchemePreference(view: page);
    cleanups.add(colorScheme.subscribe((_) {}));
    expect(colorScheme.get(), state(system, SystemColorScheme.unknown));
    expect(colorScheme.get().resolved, SystemColorScheme.unknown);
    expect(page.listeners, isEmpty);
  });

  test(
    'reads its initial preference without a matchMedia, as jsdom has none',
    () {
      final colorScheme = ColorSchemePreference(
        initial: SystemColorScheme.dark,
      );
      expect(colorScheme.get(), state(system, SystemColorScheme.dark));
      expect(colorScheme.get().resolved, SystemColorScheme.dark);
      cleanups.add(colorScheme.subscribe((_) {}));
    },
  );

  test(
    'follow keeps the initial state until a microtask after it starts',
    () async {
      final page = _Page(true);
      final colorScheme = ColorSchemePreference(view: page);
      var current = colorScheme.initialState;
      cleanups.add(
        colorScheme.follow((get: () => current, set: (s) => current = s)),
      );
      expect(current, state(system, SystemColorScheme.unknown));
      expect(current.resolved, SystemColorScheme.unknown);
      await tick();
      expect(current.resolved, SystemColorScheme.dark);
      page.setDark(false);
      expect(current.resolved, SystemColorScheme.light);
      colorScheme.set(dark);
      expect(current, state(dark, SystemColorScheme.light));
      expect(current.resolved, SystemColorScheme.dark);
    },
  );

  test('follow stopped before its microtask never subscribes', () async {
    final page = _Page(true);
    final colorScheme = ColorSchemePreference(view: page);
    var current = colorScheme.initialState;
    colorScheme.follow((get: () => current, set: (s) => current = s))();
    await tick();
    expect(current.system, SystemColorScheme.unknown);
    expect(page.listeners, isEmpty);
  });

  test('primitives render the preseeded state, then follow the color scheme '
      'once a part binds', () async {
    final page = _Page(false);
    final colorScheme = ColorSchemePreference(
      view: page,
      initial: SystemColorScheme.dark,
    );
    final themed =
        PrimitiveDefinition<
          void,
          ColorSchemeState,
          PrimitiveContext<void, ColorSchemeState>,
          void
        >(
          name: 'themed',
          initial: (_) => colorScheme.initialState,
          api: (context) => context,
          parts: (_, _) {},
          bindings: (context) => {
            'root': (_) => (
              update: (_) {},
              dispose: colorScheme.follow((
                get: () => context.state,
                set: context.setState,
              )),
            ),
          },
        );
    final instances = [themed.create(null), themed.create(null)];
    for (final instance in instances) {
      instance.mountPart('root').update(const {}, const {}, const {});
      cleanups.add(instance.dispose);
    }
    List<SystemColorScheme> resolved() => [
      for (final instance in instances) instance.context.state.resolved,
    ];
    expect(resolved(), [SystemColorScheme.dark, SystemColorScheme.dark]);
    await tick();
    expect(resolved(), [SystemColorScheme.light, SystemColorScheme.light]);
    colorScheme.set(dark, reason: PreferenceReason.itemPress);
    expect(resolved(), [SystemColorScheme.dark, SystemColorScheme.dark]);
    expect(page.listeners, hasLength(1));
  });

  group('with a storage', () {
    late FakeStorageHost host;
    setUp(() => host = FakeStorageHost());

    test('reads a saved choice back once something subscribes, with the '
        'reason restore', () {
      host.local.items['color-scheme-restore'] = 'dark';
      final reasons = <PreferenceReason>[];
      final colorScheme = ColorSchemePreference(
        storage: ValueStorage.local('color-scheme-restore', host: host),
        onValueChange: (change) => reasons.add(change.reason),
      );
      expect(colorScheme.initialState.value, system);
      // A render in the browser only reads it right away, and hydration
      // starts from initialState.
      final before = colorScheme.get();
      expect(before.value, dark);
      cleanups.add(colorScheme.subscribe((_) {}));
      expect(identical(colorScheme.get(), before), isTrue);
      expect(reasons, [PreferenceReason.restore]);
    });

    test('saves each choice, and hears another storage with the same ID', () {
      final reasons = <PreferenceReason>[];
      final colorScheme = ColorSchemePreference(
        storage: ValueStorage.local('color-scheme-save', host: host),
        onValueChange: (change) => reasons.add(change.reason),
      );
      cleanups.add(colorScheme.subscribe((_) {}));
      colorScheme.set(light, reason: PreferenceReason.itemPress);
      expect(host.local.items['color-scheme-save'], 'light');
      ValueStorage.local('color-scheme-save', host: host).set('dark');
      expect(colorScheme.get().value, dark);
      ValueStorage.local('color-scheme-save', host: host).set('not a scheme');
      expect(colorScheme.get().value, system);
      expect(reasons, [
        PreferenceReason.itemPress,
        PreferenceReason.storageSync,
        PreferenceReason.storageSync,
      ]);
    });

    test("ignores a saved value that isn't a scheme", () {
      host.local.items['color-scheme-bad'] = 'sepia';
      final colorScheme = ColorSchemePreference(
        storage: ValueStorage.local('color-scheme-bad', host: host),
      );
      cleanups.add(colorScheme.subscribe((_) {}));
      expect(colorScheme.get().value, system);
    });

    test(
      'a cookie starts the choice right away, since the server reads it too',
      () {
        host.cookies['color-scheme-cookie'] = 'light';
        final colorScheme = ColorSchemePreference(
          storage: ValueStorage.cookie('color-scheme-cookie', host: host),
        );
        expect(colorScheme.initialState.value, light);
      },
    );

    test(
      'a choice removed while nothing subscribes goes back to the default on '
      'the next subscribe',
      () {
        final reasons = <PreferenceReason>[];
        final colorScheme = ColorSchemePreference(
          storage: ValueStorage.local('color-scheme-removed', host: host),
          onValueChange: (change) => reasons.add(change.reason),
        );
        final stop = colorScheme.subscribe((_) {});
        colorScheme.set(dark, reason: PreferenceReason.itemPress);
        stop();
        host.local.items.remove('color-scheme-removed');
        cleanups.add(colorScheme.subscribe((_) {}));
        expect(colorScheme.get().value, system);
        expect(reasons, [PreferenceReason.itemPress, PreferenceReason.restore]);
      },
    );

    test('a choice saved elsewhere while nothing subscribes comes back on the '
        'next subscribe', () {
      final colorScheme = ColorSchemePreference(
        storage: ValueStorage.local('color-scheme-elsewhere', host: host),
      );
      final stop = colorScheme.subscribe((_) {});
      colorScheme.set(dark);
      stop();
      host.local.items['color-scheme-elsewhere'] = 'light';
      cleanups.add(colorScheme.subscribe((_) {}));
      expect(colorScheme.get().value, light);
    });

    test("a choice that couldn't be saved survives subscribing again", () {
      final storage = ValueStorage.local('color-scheme-unsaved', host: host);
      final colorScheme = ColorSchemePreference(
        storage: UnsavedStorage(storage),
      );
      final stop = colorScheme.subscribe((_) {});
      colorScheme.set(dark);
      stop();
      cleanups.add(colorScheme.subscribe((_) {}));
      expect(colorScheme.get().value, dark);
    });
  });
}
