// Ported from upstream packages/core/test/color-scheme-server.test.ts. A
// color scheme without a view is on the server, and answers with what it
// assumes.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('follows the system on the server, with the preference unknown', () {
    final colorScheme = ColorSchemePreference();
    expect(
      colorScheme.get(),
      const ColorSchemeState(
        value: ColorSchemeValue.system,
        system: SystemColorScheme.unknown,
      ),
    );
    expect(colorScheme.get().resolved, SystemColorScheme.unknown);
    expect(identical(colorScheme.initialState, colorScheme.get()), isTrue);
  });

  test('renders a saved choice and a preseeded preference on the server', () {
    final colorScheme = ColorSchemePreference(
      defaultValue: ColorSchemeValue.light,
      initial: SystemColorScheme.dark,
    );
    expect(
      colorScheme.get(),
      const ColorSchemeState(
        value: ColorSchemeValue.light,
        system: SystemColorScheme.dark,
      ),
    );
    expect(colorScheme.get().resolved, SystemColorScheme.light);
    expect(colorScheme.subscribe((_) {}), isA<void Function()>());
  });

  test('reads the Sec-CH-Prefers-Color-Scheme hint, quoted or not', () {
    expect(colorSchemeOf('"dark"'), SystemColorScheme.dark);
    expect(colorSchemeOf('light'), SystemColorScheme.light);
    expect(colorSchemeOf(' "dark" '), SystemColorScheme.dark);
  });

  test('reads a missing or unknown hint as unknown', () {
    expect(colorSchemeOf(null), SystemColorScheme.unknown);
    expect(colorSchemeOf('"no-preference"'), SystemColorScheme.unknown);
    expect(colorSchemeOf(''), SystemColorScheme.unknown);
  });

  test("renders the choice a cookie keeps, from the request's header", () {
    final colorScheme = ColorSchemePreference(
      storage: ValueStorage.cookie(
        'color-scheme',
        options: const CookieStorageOptions(cookie: 'color-scheme=dark'),
      ),
    );
    expect(
      colorScheme.initialState,
      const ColorSchemeState(
        value: ColorSchemeValue.dark,
        system: SystemColorScheme.unknown,
      ),
    );
    expect(colorScheme.initialState.resolved, SystemColorScheme.dark);
  });
}
