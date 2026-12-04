import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'parts page through a range, hold link targets and act for agents',
    () async {
      final changes = <(int, PageAction)>[];
      final registry = ObservationRegistry();
      SdkPaginationOptions options({int total = 200, bool disabled = false}) =>
          SdkPaginationOptions.declarative(
            total: total,
            pageSize: 10,
            defaultPage: 5,
            disabled: disabled,
            getHref: (page) => '?page=$page',
            onPageChange: (change) => changes.add((change.page, change.action)),
          );
      final instance = paginationPrimitive.create(
        options(),
        observer: registry,
        label: 'Results',
      );
      addTearDown(instance.dispose);
      final api = instance.api, parts = instance.parts;
      expect(parts.root.resolve(null).pageCount, 20);
      expect(parts.list.resolve(null).range, [1, null, 4, 5, 6, null, 20]);
      expect(parts.link.resolve(5).current, isTrue);
      expect(parts.link.resolve(6).href, '?page=6');
      expect(parts.previous.resolve(null).label, 'Previous page');
      expect(parts.first.resolve(null).page, 1);

      // Following a link to the current page is allowed but changes nothing.
      expect(parts.link.resolve(5).press(), isTrue);
      expect(changes, isEmpty);

      // A pressed next link keeps its page until the browser has followed it.
      expect(parts.next.resolve(null).press(), isTrue);
      expect((api.page, instance.context.state), (6, 6));
      expect(parts.next.resolve(null).page, 6, reason: 'Held for navigation.');
      await Future<void>.delayed(Duration.zero);
      expect(parts.next.resolve(null).page, 7);

      expect(parts.last.resolve(null).press(), isTrue);
      expect(parts.last.resolve(null).disabled, isFalse, reason: 'Held.');
      expect(parts.next.resolve(null).disabled, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(parts.last.resolve(null).disabled, isTrue);
      expect(parts.last.resolve(null).press(), isFalse);
      expect(changes, [(6, PageAction.next), (20, PageAction.last)]);

      // A smaller total clamps the page.
      instance.updateOptions(options(total: 30));
      expect((api.page, instance.context.state), (3, 3));

      Future<AgentStatus> act(
        String action, [
        List<Object?> args = const [],
      ]) async =>
          (await registry.act([AgentStep('Results', action, args)])).status;
      expect(await act('setPage', [1]), AgentStatus.completed);
      expect(await act('next'), AgentStatus.completed);
      expect(api.page, 2);
      expect(await act('setPage', [9]), AgentStatus.refused);
      expect(await act('setPage', [1.5]), AgentStatus.refused);

      instance.updateOptions(options(total: 30, disabled: true));
      expect(parts.link.resolve(1).press(), isFalse);
      expect(parts.link.resolve(1).disabled, isTrue);
      expect(await act('setPage', [1]), isNot(AgentStatus.completed));
    },
  );

  test(
    'a controlled page waits for its owner, and a refusal blocks the link',
    () {
      final requested = <int>[];
      var accept = true;
      SdkPaginationOptions options(int page) =>
          SdkPaginationOptions.declarative(
            page: page,
            pageCount: 4,
            onPageChange: (change) {
              requested.add(change.page);
              if (!accept) change.cancel();
            },
          );
      final instance = paginationPrimitive.create(options(2));
      addTearDown(instance.dispose);
      expect(instance.parts.link.resolve(3).press(), isTrue);
      expect(requested, [3]);
      expect(instance.api.page, 2);
      instance.updateOptions(options(3));
      expect(instance.context.state, 3);
      accept = false;
      expect(instance.parts.link.resolve(1).press(), isFalse);
      expect(instance.api.page, 3);
    },
  );
}
