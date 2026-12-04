import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'currency ranges keep their approximate sign and percent grouping follows the numbering system',
    () {
      final euro = numberFormatter(
        locale: 'ar-EG-u-nu-latn',
        options: const NumberInputFormat(
          style: NumberInputStyle.currency,
          currency: 'EUR',
        ),
      );
      expect(euro.formatRangeToParts(1, 1).take(2), [
        (type: 'literal', value: '‏', source: 'shared'),
        (type: 'approximatelySign', value: '~', source: 'shared'),
      ]);
      final percent = numberFormatter(
        locale: 'hi-IN-u-nu-arab',
        options: const NumberInputFormat(style: NumberInputStyle.percent),
      );
      expect(percent.formatRange(1000, 2000), '١٠٠٬٠٠٠–٢٠٠٬٠٠٠٪؜');
    },
  );

  test('decimal grids step from an offset, in either direction', () {
    const range = NumberRange(min: -.1, max: 1.05, step: .2, smallStep: .01);
    expect(range.maxOnGrid(), .9);
    expect(range.snapToStep(.2), .3);
    expect(range.stepBy(.2, 1), .3);
    expect(range.stepBy(.2, -1), .1);
    expect(range.stepBy(.2, -2), -.1);
    expect(range.stepBy(.19, 1, size: NumberStep.small), .2);
    expect(range.stepBy(.1, 1, size: NumberStep.large), .9);
    const unbounded = NumberRange(
      min: double.negativeInfinity,
      max: 3,
      step: 1,
    );
    expect(unbounded.snapToStep(-1.5), -1);
    const tiny = NumberRange(min: 0, max: 4e-9, step: 1e-9);
    expect(tiny.stepBy(2e-9, 1), 3e-9);
  });

  test('steps land on the first stop ahead and leave the current one', () {
    final range = NumberRange(
      min: 0,
      max: 100,
      step: 1,
      snap: NumberSnap([19, 12.5, 28, 25], threshold: 1),
    );
    expect(range.stepBy(10, 1, size: NumberStep.large), 12.5);
    expect(range.stepBy(12.5, 1), 13);
    expect(range.stepBy(28, -1, size: NumberStep.large), 25);
    expect(range.stepBy(10, 1, size: NumberStep.large, useSnap: false), 20);
  });

  test('scrubs report the release stop separately from the eased value', () {
    final range = NumberRange(
      min: 0,
      max: 100,
      step: 0,
      snap: NumberSnap([50, 60], threshold: 10),
    );
    expect(range.scrubTo(55), (value: 50.0, point: 50.0));
    expect(range.scrubTo(55, ease: true), (value: 52.5, point: 50.0));
    expect(range.scrubTo(55, curve: (v) => v * v), (value: 53.75, point: 50.0));
    expect(range.scrubTo(71.3), (value: 71.3, point: null));
    expect(range.scrubTo(55.01, useSnap: false), (value: 55.01, point: null));
    expect(range.scrubTo(-4), (value: 0.0, point: null));
  });
}
