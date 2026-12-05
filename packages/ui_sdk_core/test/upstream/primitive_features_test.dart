import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

// Ported from upstream packages/core/test/primitive-features.test.ts: a list
// whose badge part ships with a feature, like a select's select-all option.
// The feature fills a hook its api calls.

class _ListApi {
  String Function()? labelHook;
  String label() => labelHook?.call() ?? 'none';
}

final _list = PrimitiveDefinition<void, int, _ListApi, void>(
  name: 'list',
  initial: (_) => 2,
  api: (_) => _ListApi(),
  parts: (_, _) {},
);

({PrimitiveFeature<int, _ListApi> feature, List<_ListApi> extended})
_badgeFeature() {
  final extended = <_ListApi>[];
  return (
    feature: PrimitiveFeature<int, _ListApi>(
      slots: {
        'badge': (count, _) => {
          'data-slot': 'list-badge',
          'data-count': '$count',
        },
      },
      extend: (api) {
        extended.add(api);
        api.labelHook = () => 'badge';
      },
    ),
    extended: extended,
  );
}

void main() {
  group('features', () {
    test("a feature's slots read like the primitive's own once it's used", () {
      final instance = _list.create(null);
      addTearDown(instance.dispose);
      expect(instance.featureSlot('badge'), isNull);
      instance.use(_badgeFeature().feature);
      expect(instance.featureSlot('badge')!.resolve(null), {
        'data-slot': 'list-badge',
        'data-count': '2',
      });
      // It reads the state as it is when it renders.
      instance.context.setState(5);
      expect(
        (instance.featureSlot('badge')!.resolve(null)! as Map)['data-count'],
        '5',
      );
    });

    test('using a feature again extends the api once', () {
      final instance = _list.create(null);
      addTearDown(instance.dispose);
      final (:feature, :extended) = _badgeFeature();
      expect(instance.use(feature), isTrue);
      expect(instance.use(feature), isFalse);
      expect(extended, hasLength(1));
      expect(instance.api.label(), 'badge');
    });

    test('features belong to the instance that used them', () {
      final used = _list.create(null), other = _list.create(null);
      addTearDown(used.dispose);
      addTearDown(other.dispose);
      used.use(_badgeFeature().feature);
      expect(used.api.label(), 'badge');
      expect(other.api.label(), 'none');
      expect(other.featureSlot('badge'), isNull);
    });
  });
}
