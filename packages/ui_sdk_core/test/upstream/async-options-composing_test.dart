import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of the pinned upstream async-options-composing.test.ts case.
void main() {
  test("text an input method is still composing loads once it's committed", () {
    fakeAsync((async) {
      final asked = <String>[];
      final options = AsyncOptions<String>((query, _) {
        asked.add(query);
        return OptionsPage([query]);
      }, debounce: Duration.zero);
      options.setQuery('とうk', composing: true);
      options.setQuery('東京', composing: true);
      async.elapse(const Duration(milliseconds: 10));
      expect(asked, isEmpty);
      expect(options.status, AsyncOptionsStatus.idle);
      options.setQuery('東京');
      async.elapse(const Duration(milliseconds: 10));
      expect(asked, ['東京']);
    });
  });
}
