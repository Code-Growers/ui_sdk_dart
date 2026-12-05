import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of the pinned upstream async-options-empty-result.test.ts case. Dart
/// loaders are typed, so a loader that finds nothing returns an empty page
/// rather than null.
void main() {
  test(
    'a loader that resolves to nothing leaves no items and stops loading',
    () {
      fakeAsync((async) {
        final options = AsyncOptions<String>(
          (query, _) async => OptionsPage(const []),
          debounce: Duration.zero,
        );
        options.setQuery('pa');
        async.elapse(const Duration(milliseconds: 10));
        expect(options.status, AsyncOptionsStatus.idle);
        expect(options.items, isEmpty);
      });
    },
  );
}
