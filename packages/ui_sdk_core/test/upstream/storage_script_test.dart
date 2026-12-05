// Ported from upstream packages/core/test/storage-script.test.ts. Upstream
// runs each script in jsdom; that part needs a browser, so only the cases
// about the script's text are here.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

const values = ['system', 'light', 'dark'];

void main() {
  test("only sets data attributes, and can't be closed by its own text", () {
    final storage = ValueStorage.local('</script><script>alert(1)</script>');
    expect(
      () => storage.script(
        const StorageScriptOptions(attribute: 'onclick', values: values),
      ),
      throwsA(
        isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          contains('data-*'),
        ),
      ),
    );
    final script = storage.script(
      const StorageScriptOptions(
        attribute: 'data-color-scheme',
        values: ['</script>'],
      ),
    )!;
    expect(script, isNot(contains('</script>')));
    expect(script, isNot(contains('<')));
  });

  test('a cookie needs no script, since the server renders its value', () {
    expect(
      ValueStorage.cookie('color-scheme').script(
        const StorageScriptOptions(
          attribute: 'data-color-scheme',
          values: values,
        ),
      ),
      isNull,
    );
  });
}
