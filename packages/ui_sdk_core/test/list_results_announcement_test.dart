import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/src/list_results_announcement.dart';

void main() {
  test(
    'an empty part owns the zero count and a removed part restores the fallback',
    () {
      fakeAsync((clock) {
        final messages = <String>[];
        final announcer = ListResultsAnnouncer(messages.add);
        const delay = Duration(milliseconds: 500);
        const empty = (query: 'zzz', count: 0, loading: false);
        announcer.update((
          query: 'zzz',
          count: 0,
          loading: true,
        ), hasEmptyPart: true);
        clock.elapse(delay);
        expect(messages, ['Loading']);
        announcer.update(
          empty,
          hasEmptyPart: true,
          describe: (_) => fail('empty part owns the announcement'),
        );
        clock.elapse(delay);
        expect(messages, ['Loading', '']);
        announcer.update(empty);
        clock.elapse(delay);
        expect(messages.last, 'No results');
      });
    },
  );

  test('debounces typing and announces results after announced loading', () {
    fakeAsync((clock) {
      final messages = <String>[];
      final announcer = ListResultsAnnouncer(messages.add);
      announcer.update((query: 'a', count: 10, loading: false));
      clock.elapse(const Duration(milliseconds: 250));
      announcer.update((query: 'al', count: 0, loading: true));
      clock.elapse(const Duration(milliseconds: 499));
      expect(messages, isEmpty);
      clock.elapse(const Duration(milliseconds: 1));
      expect(messages, ['Loading']);

      announcer.update((query: 'al', count: 1, loading: false));
      clock.elapse(const Duration(milliseconds: 500));
      expect(messages, ['Loading', '1 result']);
      announcer.update((query: 'am', count: 1, loading: false));
      expect(messages.last, isEmpty);
      clock.elapse(const Duration(milliseconds: 500));
      expect(messages.last, '1 result');
    });
  });

  test('supports local text, silence, and cancellation when closed', () {
    fakeAsync((clock) {
      final messages = <String>[];
      final announcer = ListResultsAnnouncer(messages.add);
      announcer.update(
        (query: 'z', count: 0, loading: false),
        describe: (results) => 'Matches for ${results.query}: ${results.count}',
      );
      clock.elapse(const Duration(milliseconds: 500));
      expect(messages, ['Matches for z: 0']);
      announcer.update((
        query: 'zero',
        count: 0,
        loading: false,
      ), describe: (_) => null);
      clock.elapse(const Duration(milliseconds: 500));
      expect(messages, ['Matches for z: 0', '']);
      announcer.update((query: 'x', count: 7, loading: false));
      announcer.update(null);
      clock.elapse(const Duration(seconds: 1));
      expect(messages, ['Matches for z: 0', '']);
      announcer.dispose();
    });
  });
}
