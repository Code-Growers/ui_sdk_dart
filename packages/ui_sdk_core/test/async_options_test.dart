import 'dart:async';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a chosen label loads all options between searches', () async {
    final queries = <String>[];
    final source = AsyncOptions<String>((query, _) {
      queries.add(query);
      return OptionsPage([query]);
    }, debounce: Duration.zero);
    source.setQuery('Ro', reason: SuggestionReason.input);
    await Future<void>.delayed(Duration.zero);
    source.setQuery('Rome', reason: SuggestionReason.choose);
    await Future<void>.delayed(Duration.zero);
    source.setQuery('Mi', reason: SuggestionReason.imperative);
    await Future<void>.delayed(Duration.zero);
    expect(queries, ['Ro', '', 'Mi']);
  });

  test(
    'completed app-managed pages load again only after results or query change',
    () async {
      final select = SelectController(const [SelectOption('a', 'Alpha')]);
      var calls = 0;
      select.syncStatus(
        AsyncOptionsStatus.idle,
        loadMore: () {
          calls++;
        },
      );
      await select.loadMore();
      await select.loadMore();
      expect(calls, 1);
      select.replaceOptions(const [
        SelectOption('a', 'Alpha'),
        SelectOption('b', 'Beta'),
      ]);
      await select.loadMore();
      expect(calls, 2);
      select.setQuery('a');
      await select.loadMore();
      await select.loadMore();
      expect(calls, 3);
    },
  );

  test(
    'app-managed pagination deduplicates pending requests and ignores stale failures',
    () async {
      final select = SelectController(const [SelectOption('a', 'A')]);
      final gate = Completer<void>();
      var calls = 0;
      select.syncStatus(
        AsyncOptionsStatus.idle,
        loadMore: () {
          calls++;
          return gate.future;
        },
      );
      final first = select.loadMore();
      expect(select.loadMore(), same(first));
      await Future<void>.delayed(Duration.zero);
      expect(calls, 1);
      select.syncStatus(AsyncOptionsStatus.idle);
      gate.completeError(StateError('superseded'));
      await first;
      expect(select.status, AsyncOptionsStatus.idle);
      expect(select.hasMore, false);
      final combo = ComboboxController(const [SelectOption('a', 'A')]);
      combo.syncStatus(
        AsyncOptionsStatus.idle,
        loadMore: () => throw StateError('cannot load'),
      );
      await combo.loadMore();
      expect(combo.status, AsyncOptionsStatus.error);
      expect(combo.loadError, isA<StateError>());
    },
  );

  test(
    'latest query wins and cancelled transports can observe cancellation',
    () async {
      final requests = <OptionsRequest>[];
      final results = <Completer<OptionsPage<String>>>[];
      final source = AsyncOptions<String>(
        (q, request) {
          requests.add(request);
          results.add(Completer());
          return results.last.future;
        },
        debounce: Duration.zero,
        minLength: 2,
      );
      source.setQuery('ab', composing: true);
      expect(source.status, AsyncOptionsStatus.idle);
      source.setQuery('ab');
      await Future<void>.delayed(Duration.zero);
      source.setQuery('abc');
      await requests.first.whenCancelled;
      await Future<void>.delayed(Duration.zero);
      results.last.complete(OptionsPage(['new']));
      results.first.complete(OptionsPage(['old']));
      await Future<void>.delayed(Duration.zero);
      expect(source.items, ['new']);
      source.setQuery(' ');
      expect(source.items, isEmpty);
    },
  );

  test(
    'combobox retains chips across queries and retries the failed page',
    () async {
      var fail = true;
      final pages = <int>[];
      final source = AsyncOptions<SelectOption>((text, request) {
        pages.add(request.page);
        if (request.page == 1 && fail) throw StateError('offline');
        return OptionsPage([
          SelectOption('$text-${request.page}', text),
        ], hasMore: request.page == 0);
      }, query: 'A');
      final box = ComboboxController(
        [],
        multiple: true,
        filter: SuggestionFilter.none,
      )..bindSource(source);
      await source.reload();
      expect(box.choose('A-0'), true);
      box.edit('B');
      await source.reload();
      expect(box.selectedOptions.single.label, 'A');
      await box.loadMore();
      expect(box.status, AsyncOptionsStatus.error);
      expect(box.visible.single.label, 'B');
      fail = false;
      await box.loadMore();
      expect(pages, [0, 0, 1, 1]);
      expect(box.visible.map((o) => o.value), ['B-0', 'B-1']);
      expect(box.remove('A-0'), true);
      box.dispose();
    },
  );
}
