import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream rating.test.ts cases. The typed parts expose
/// what upstream reads as attributes; styles and roles are renderer work.
void main() {
  PrimitiveInstance<SdkRatingOptions, double?, RatingApi, RatingParts> rating(
    SdkRatingOptions options,
  ) {
    final instance = ratingPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  group('rating', () {
    test('each star holds a radio per step', () {
      expect(ratingItemValues(3), [3]);
      expect(ratingItemValues(3, step: .5), [2.5, 3]);
    });

    test('stars fill up to the score, with a partial star for a fraction', () {
      final i = rating(const SdkRatingOptions.declarative(defaultValue: 2.5));
      expect([1, 2, 3, 4].map((n) => i.parts.item.resolve(n).fill), [
        1,
        1,
        .5,
        0,
      ]);
      expect(i.parts.item.resolve(3).checked, isTrue);
    });

    test('radios are named by their score and split their star', () {
      final i = rating(const SdkRatingOptions.declarative(step: .5));
      expect(i.parts.radio.resolve(1).label, '1 star');
      expect(i.parts.radio.resolve(2.5).label, '2.5 stars');
      expect(i.parts.item.resolve(3).scores, [2.5, 3]);
    });

    test('the controller reads and writes numbers', () {
      final i = rating(const SdkRatingOptions.declarative(defaultValue: 3));
      expect(i.api.value, 3);
      expect(i.api.setValue(4), isTrue);
      expect(i.api.value, 4);
    });

    test('pressing the checked star clears a deselectable rating', () {
      final i = rating(
        const SdkRatingOptions.declarative(defaultValue: 3, deselectable: true),
      );
      i.parts.radio.resolve(3).press();
      expect(i.api.value, isNull);
      final kept = rating(const SdkRatingOptions.declarative(defaultValue: 3));
      kept.parts.radio.resolve(3).press();
      expect(kept.api.value, 3);
    });
  });
}
