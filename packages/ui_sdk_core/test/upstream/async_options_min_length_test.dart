import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream async-options-min-length.test.ts cases.
void main() {
  FutureOr<OptionsPage<String>> Function(String, OptionsRequest) search(
    List<String> calls,
  ) => (query, _) {
    calls.add(query);
    return Future.delayed(
      const Duration(milliseconds: 50),
      () => OptionsPage(['$query-result']),
    );
  };

  test('text shorter than minLength loads nothing and clears the items', () {
    fakeAsync((async) {
      final calls = <String>[];
      final options = AsyncOptions<String>(
        search(calls),
        debounce: const Duration(milliseconds: 20),
        minLength: 3,
      );
      options.setQuery('pa');
      expect(options.status, AsyncOptionsStatus.idle);
      expect(options.items, isEmpty);
      options.setQuery('par');
      expect(options.status, AsyncOptionsStatus.loading);
      async.elapse(const Duration(milliseconds: 100));
      expect(options.items, ['par-result']);
      options.setQuery('pa ');
      async.elapse(const Duration(milliseconds: 100));
      expect(calls, ['par']);
      expect(options.query, 'pa ');
      expect(options.items, isEmpty);
      expect(options.status, AsyncOptionsStatus.idle);
    });
  });

  test('going below minLength aborts a load in flight', () {
    fakeAsync((async) {
      var aborted = 0;
      final options = AsyncOptions<String>(
        (_, request) {
          request.whenCancelled.then((_) => aborted++);
          return Completer<OptionsPage<String>>().future;
        },
        debounce: Duration.zero,
        minLength: 2,
      );
      options.setQuery('pa');
      async.elapse(const Duration(milliseconds: 10));
      options.setQuery('p');
      async.flushMicrotasks();
      expect(aborted, 1);
      expect(options.status, AsyncOptionsStatus.idle);
    });
  });

  test('an immediate load or a reload for short text loads nothing', () {
    fakeAsync((async) {
      final calls = <String>[];
      final options = AsyncOptions<String>(
        search(calls),
        immediate: true,
        minLength: 1,
      );
      unawaited(options.reload());
      async.flushMicrotasks();
      expect(calls, isEmpty);
      expect(options.status, AsyncOptionsStatus.idle);
    });
  });
}
