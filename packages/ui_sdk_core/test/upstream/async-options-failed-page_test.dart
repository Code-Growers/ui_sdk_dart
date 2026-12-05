import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream async-options-failed-page.test.ts cases.
void main() {
  AsyncOptions<String> pages(bool Function() failNext) =>
      AsyncOptions<String>((query, request) async {
        if (failNext()) throw StateError('offline');
        return OptionsPage(['$query-${request.page}'], hasMore: true);
      }, debounce: Duration.zero);

  test(
    'loadMore after a failed or cancelled page asks for that page again',
    () {
      fakeAsync((async) {
        var fail = false;
        final options = pages(() {
          final now = fail;
          fail = false;
          return now;
        });
        options.setQuery('x');
        async.elapse(const Duration(milliseconds: 1));
        fail = true;
        options.loadMore();
        async.elapse(const Duration(milliseconds: 1));
        expect(options.status, AsyncOptionsStatus.error);
        options.loadMore();
        async.elapse(const Duration(milliseconds: 1));
        expect(options.items, ['x-0', 'x-1']);
        options.loadMore();
        options.cancel();
        options.loadMore();
        async.elapse(const Duration(milliseconds: 1));
        expect(options.items, ['x-0', 'x-1', 'x-2']);
      });
    },
  );

  test(
    "loadMore after a failed first page for new text loads that text's first page",
    () {
      fakeAsync((async) {
        var fail = false;
        final options = pages(() {
          final now = fail;
          fail = false;
          return now;
        });
        options.setQuery('x');
        async.elapse(const Duration(milliseconds: 1));
        options.loadMore();
        async.elapse(const Duration(milliseconds: 1));
        fail = true;
        options.setQuery('y');
        async.elapse(const Duration(milliseconds: 1));
        expect(options.status, AsyncOptionsStatus.error);
        options.loadMore();
        async.elapse(const Duration(milliseconds: 1));
        expect(options.items, ['y-0']);
      });
    },
  );
}
