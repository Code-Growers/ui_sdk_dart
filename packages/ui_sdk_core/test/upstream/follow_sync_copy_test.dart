import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

typedef _Options = ({Map<String, List<String>>? filters});
typedef _State = ({Map<String, List<String>> filters, int count});

/// Port of the pinned upstream follow-sync-copy.test.ts case. Dart runs
/// `sync` once per `updateOptions`, not on every read, so a copy it makes
/// can't loop with a listener that reads state and writes it.
void main() {
  test(
    'a followed option that sync copies, read by a listener that writes, settles',
    () {
      final table = PrimitiveDefinition<_Options, _State, void, void>(
        name: 'filters',
        initial: (options) => (filters: {...?options.filters}, count: 0),
        sync: (options, previous) => options.filters == null
            ? previous
            : (filters: {...options.filters!}, count: previous.count),
        api: (context) {
          var previous = context.state.filters;
          context.listenTo(context, () {
            final filters = context.state.filters;
            if (identical(filters, previous)) return;
            previous = filters;
            context.setState((
              filters: filters,
              count: filters['status']?.length ?? 0,
            ));
          });
        },
        parts: (_, _) {},
      );
      final options = (
        filters: {
          'status': ['Paid'],
        },
      );
      final instance = table.create(options);
      addTearDown(instance.dispose);
      instance.updateOptions(options);
      expect(instance.context.state.count, 1);
    },
  );
}
