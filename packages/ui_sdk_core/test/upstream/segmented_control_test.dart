import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream segmented-control.test.ts cases.
void main() {
  group('segmented control', () {
    test(
      'the root is the radio group, horizontal unless it says otherwise',
      () {
        final instance = segmentedControlPrimitive.create(
          const SdkSegmentedControlOptions.declarative(),
        );
        addTearDown(instance.dispose);
        expect(
          instance.parts.root.resolve(null).orientation,
          SegmentedControlOrientation.horizontal,
        );
        final vertical = segmentedControlPrimitive.create(
          const SdkSegmentedControlOptions.declarative(
            orientation: SegmentedControlOrientation.vertical,
          ),
        );
        addTearDown(vertical.dispose);
        expect(
          vertical.parts.root.resolve(null).orientation,
          SegmentedControlOrientation.vertical,
        );
      },
    );

    test('items are radios, checked by the value', () {
      final instance = segmentedControlPrimitive.create(
        const SdkSegmentedControlOptions.declarative(defaultValue: 'grid'),
      );
      addTearDown(instance.dispose);
      expect(instance.parts.item.resolve('grid').checked, isTrue);
      expect(instance.parts.item.resolve('list').checked, isFalse);
    });

    test('a change to orientation reaches the root and the indicator', () {
      final instance = segmentedControlPrimitive.create(
        const SdkSegmentedControlOptions.declarative(),
      );
      addTearDown(instance.dispose);
      instance.updateOptions(
        const SdkSegmentedControlOptions.declarative(
          orientation: SegmentedControlOrientation.vertical,
        ),
      );
      expect(
        instance.parts.root.resolve(null).orientation,
        SegmentedControlOrientation.vertical,
      );
      expect(
        instance.parts.indicator.resolve(false).orientation,
        SegmentedControlOrientation.vertical,
      );
    });
  });
}
