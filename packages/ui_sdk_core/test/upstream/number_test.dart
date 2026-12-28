import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream number.test.ts cases.
void main() {
  NumberRange range(
    double min,
    double max,
    double step, {
    double? largeStep,
    double? smallStep,
    NumberSnap? snap,
  }) => NumberRange(
    min: min,
    max: max,
    step: step,
    largeStep: largeStep,
    smallStep: smallStep,
    snap: snap,
  );
  const inf = double.infinity;

  group('steps', () {
    test('counts decimals, exponents included', () {
      expect(decimalsOf(1), 0);
      expect(decimalsOf(0.25), 2);
      expect(decimalsOf(1e-7), 7);
      expect(decimalsOf(1.5e-7), 8);
    });

    test('snaps to the grid from min, without floating point noise', () {
      expect(range(0, 1, 0.1).snapToStep(0.30000000000000004), 0.3);
      expect(range(1, 100, 5).snapToStep(7), 6);
      expect(range(-10, 10, 0.5).snapToStep(-3.4), -3.5);
    });

    test('never goes past the last step at or below max', () {
      final r = range(0, 100, 3);
      expect(r.maxOnGrid(), 99);
      expect(r.snapToStep(100), 99);
    });

    test('starts the grid at 0 without a min', () {
      expect(range(-inf, inf, 1).snapToStep(12.37), 12);
      expect(range(-inf, inf, 0.25).snapToStep(12.37), 12.25);
    });

    test('steps off-grid values onto the grid first, like stepUp()', () {
      final r = range(0, 10, 1);
      expect(r.stepBy(1.5, 1), 2);
      expect(r.stepBy(1.5, -1), 1);
      expect(r.stepBy(2, 1), 3);
      expect(r.stepBy(10, 1), 10);
    });

    test('adds tiny steps exactly', () {
      var value = 0.0;
      for (var i = 0; i < 3; i++) {
        value = range(0, 1, 0.1).stepBy(value, 1);
      }
      expect(value, 0.3);
      expect(range(0, 1, 1e-7).stepBy(0, 1), 1e-7);
    });

    test('keeps cents on values in the tens of billions', () {
      final cents = range(-inf, inf, 0.01);
      expect(cents.snapToStep(98765432101.23), 98765432101.23);
      expect(cents.stepBy(98765432101.23, 1), 98765432101.24);
    });

    test('steps through decimals on a grid that starts off zero', () {
      const range = NumberRange(min: 36, max: 40, step: .1);
      double from(double value, int direction, int count) {
        for (var i = 0; i < count; i++) {
          value = range.stepBy(value, direction);
        }
        return value;
      }

      expect(from(36, 1, 4), 36.4);
      expect(from(36, 1, 40), 40);
      expect(from(37, -1, 4), 36.6);
      expect(from(37, -1, 10), 36);
    });

    test('reaches a decimal max on a grid that starts off zero', () {
      const range = NumberRange(min: 88, max: 90.6, step: .1);
      expect(range.maxOnGrid(), 90.6);
      expect(range.snapToStep(90.6), 90.6);
    });

    test('keeps the top of the grid within a large max', () {
      const range = NumberRange(
        min: 77496,
        max: 2017983360.7879956,
        step: .001,
      );
      expect(range.maxOnGrid(), 2017983360.787);
      expect(range.snapToStep(range.max), 2017983360.787);
    });
  });

  group('formatting', () {
    test('formats in the locale, or with a function', () {
      expect(formatNumber(1234.5, locale: 'en-US'), '1,234.5');
      expect(formatNumber(1234.5, locale: 'de-DE'), '1.234,5');
      expect(
        formatNumber(3, locale: 'en-US', format: (value) => '$value items'),
        '3 items',
      );
      expect(formatNumber(null), '');
    });

    test('shows at least as many decimals as the step', () {
      expect(formatNumber(0.0001, locale: 'en-US', step: 0.0001), '0.0001');
      expect(formatNumber(1.23456, locale: 'en-US', step: 1), '1.235');
      expect(
        formatNumber(
          0.125,
          locale: 'en-US',
          options: const NumberInputFormat(style: NumberInputStyle.percent),
          step: 0.001,
        ),
        '12.5%',
      );
    });

    test("shows a currency's own decimals unless the step needs more", () {
      const usd = NumberInputFormat(
        style: NumberInputStyle.currency,
        currency: 'USD',
      );
      expect(
        formatNumber(1.2345, locale: 'en-US', options: usd, step: 1),
        r'$1.23',
      );
      expect(
        formatNumber(
          1234.5,
          locale: 'en-US',
          options: const NumberInputFormat(
            style: NumberInputStyle.currency,
            currency: 'JPY',
          ),
          step: 1,
        ),
        '¥1,235',
      );
      expect(
        formatNumber(1.2345, locale: 'en-US', options: usd, step: 0.001),
        r'$1.235',
      );
    });
  });

  group('parsing', () {
    test('reads plain and grouped numbers', () {
      expect(parseNumber('1234.5', locale: 'en-US'), 1234.5);
      expect(parseNumber('1,234.5', locale: 'en-US'), 1234.5);
      expect(parseNumber('-.5', locale: 'en-US'), -0.5);
      expect(parseNumber('', locale: 'en-US'), isNull);
      expect(parseNumber('abc', locale: 'en-US'), isNull);
      expect(parseNumber('1.2.3', locale: 'en-US'), isNull);
    });

    test('rejects a group separator after the decimal one', () {
      expect(parseNumber('1,234.98,7654', locale: 'en-US'), isNull);
      expect(parseNumber('1,5.3', locale: 'de-DE'), isNull);
      expect(isPartialNumber('1.5,', locale: 'en-US'), isFalse);
      expect(isPartialNumber('1,234.5', locale: 'en-US'), isTrue);
      expect(parseNumber('1 234,5', locale: 'fr-FR'), 1234.5);
    });

    test('reads a group separator only where the locale writes one', () {
      double? read(String text, String locale) =>
          parseNumber(text, locale: locale);
      expect(read('1,234', 'en'), 1234);
      expect(read('1234', 'en'), 1234);
      expect(read('1,000.5', 'en'), 1000.5);
      expect(read('12,345,678', 'en'), 12345678);
      expect(read('-1,234', 'en'), -1234);
      expect(read('1.234,5', 'de'), 1234.5);
      expect(read('12,5', 'en'), isNull);
      expect(read('1,00', 'en'), isNull);
      expect(read('1,2,3', 'en'), isNull);
      expect(read('1,0000', 'en'), isNull);
      expect(read('1234,567', 'en'), isNull);
      expect(read('12.5', 'de'), isNull);
      expect(read('12 5', 'fr'), isNull);
      expect(read('1 234 567', 'fr'), 1234567);
    });

    test("reads the locale's group sizes", () {
      expect(parseNumber('1,00,000', locale: 'en-IN'), 100000);
      expect(parseNumber('100,000', locale: 'en-IN'), isNull);
      const percent = NumberInputFormat(style: NumberInputStyle.percent);
      expect(
        parseNumber(
          formatNumber(1234, locale: 'bn', options: percent),
          locale: 'bn',
          options: percent,
        ),
        1234,
      );
    });

    test("reads the group sizes of the app's own format", () {
      final indian = NumberFormat('#,##,##0.##', 'en');
      expect(parseNumber('1,00,000.5', format: indian), 100000.5);
      expect(parseNumber('100,000', format: indian), isNull);
      final plain = NumberFormat('0.##', 'en');
      expect(parseNumber('1,000', format: plain), 1000);
      expect(parseNumber('12,5', format: plain), isNull);
    });

    test('reads long text in linear time', () {
      // Quadratic time takes seconds here, and linear time a few milliseconds.
      final digits = '1' * 40000, spaces = ' ' * 40000;
      for (final (text, locale) in [
        ('${digits}x,123', 'en'),
        ('${digits}x 123', 'fr'),
        ('1,${digits}x', 'en'),
        ('1${spaces}x${spaces}2', 'fr'),
        ('1${',1' * 40000}x', 'en'),
        ('1${' 1' * 40000}x', 'fr'),
        ('$digits-x', 'en'),
      ]) {
        parseNumber('1', locale: locale);
        final watch = Stopwatch()..start();
        expect(parseNumber(text, locale: locale), isNull);
        expect(isPartialNumber(text, locale: locale), isFalse);
        expect(watch.elapsedMilliseconds, lessThan(1000), reason: locale);
      }
    });

    test('counts digits written outside the basic plane as one each', () {
      for (final locale in ['ff-Adlm', 'ccp']) {
        expect(
          parseNumber(formatNumber(1234.5, locale: locale), locale: locale),
          1234.5,
        );
      }
    });

    test(
      'reads a group separator the locale only writes in longer numbers',
      () {
        expect(parseNumber('1.000', locale: 'es'), 1000);
        expect(parseNumber('1.000', locale: 'de'), 1000);
      },
    );

    test("accepts a short last group while typing, until it can't grow", () {
      expect(isPartialNumber('12,5', locale: 'en'), isTrue);
      expect(isPartialNumber('1,00', locale: 'en'), isTrue);
      expect(isPartialNumber('1,2,3', locale: 'en'), isFalse);
      expect(isPartialNumber('1,2.5', locale: 'en'), isFalse);
    });

    test("reads the locale's separators", () {
      expect(parseNumber('1.234,5', locale: 'de-DE'), 1234.5);
      expect(parseNumber('1 234,5', locale: 'fr-FR'), 1234.5);
      expect(parseNumber('1\u202f234,5', locale: 'fr-FR'), 1234.5);
      expect(parseNumber('1’234.5', locale: 'de-CH'), 1234.5);
    });

    test(
      "reads the locale's decimal separator in formats that show no decimals",
      () {
        expect(
          parseNumber(
            '12,5 %',
            locale: 'de-DE',
            options: const NumberInputFormat(style: NumberInputStyle.percent),
          ),
          0.125,
        );
        expect(
          parseNumber(
            '1,5',
            locale: 'de-DE',
            options: const NumberInputFormat(maximumFractionDigits: 0),
          ),
          1.5,
        );
        expect(
          parseNumber(
            '1,5',
            locale: 'de-DE',
            options: const NumberInputFormat(useGrouping: false),
          ),
          1.5,
        );
      },
    );

    test('reads the full-width digits East Asian input methods commit', () {
      expect(parseNumber('１２', locale: 'ja-JP'), 12);
      expect(parseNumber('１２．５', locale: 'ja-JP'), 12.5);
      expect(parseNumber('１，２３４', locale: 'zh-CN'), 1234);
      expect(parseNumber('－１２', locale: 'ja-JP'), -12);
      expect(
        parseNumber(
          '￥１２',
          locale: 'ja-JP',
          options: const NumberInputFormat(
            style: NumberInputStyle.currency,
            currency: 'JPY',
          ),
        ),
        12,
      );
    });

    // Dart has no currencySign option; parsing reads parentheses regardless.
    test('reads accounting negatives in parentheses', () {
      const usd = NumberInputFormat(
        style: NumberInputStyle.currency,
        currency: 'USD',
      );
      expect(
        parseNumber(r'($1,234.56)', locale: 'en-US', options: usd),
        -1234.56,
      );
      expect(isPartialNumber(r'($1', locale: 'en-US', options: usd), isTrue);
    });

    test("reads a point as the decimal where it doesn't group", () {
      expect(parseNumber('12.5', locale: 'fr-FR'), 12.5);
    });

    test("reads the locale's digits and minus signs", () {
      expect(parseNumber('١٢٣', locale: 'ar-EG'), 123);
      expect(parseNumber('۱۲', locale: 'fa-IR'), 12);
      expect(parseNumber('−12', locale: 'en-US'), -12);
    });

    test('reads currency, percent and unit text', () {
      const usd = NumberInputFormat(
        style: NumberInputStyle.currency,
        currency: 'USD',
      );
      const percent = NumberInputFormat(style: NumberInputStyle.percent);
      expect(parseNumber(r'$1,234.50', locale: 'en-US', options: usd), 1234.5);
      expect(parseNumber(r'-$5', locale: 'en-US', options: usd), -5);
      expect(
        parseNumber(
          '1.234,50 €',
          locale: 'de-DE',
          options: const NumberInputFormat(
            style: NumberInputStyle.currency,
            currency: 'EUR',
          ),
        ),
        1234.5,
      );
      expect(parseNumber('50%', locale: 'en-US', options: percent), 0.5);
      expect(parseNumber('12.5', locale: 'en-US', options: percent), 0.125);
      expect(
        parseNumber(
          '5 km',
          locale: 'en-US',
          options: const NumberInputFormat(
            style: NumberInputStyle.unit,
            unit: 'kilometer',
          ),
        ),
        5,
      );
    });

    test('accepts what could still become a number', () {
      expect(isPartialNumber('-', locale: 'en-US'), isTrue);
      expect(isPartialNumber('1.', locale: 'en-US'), isTrue);
      expect(
        isPartialNumber(
          r'$1,2',
          locale: 'en-US',
          options: const NumberInputFormat(
            style: NumberInputStyle.currency,
            currency: 'USD',
          ),
        ),
        isTrue,
      );
      expect(isPartialNumber('1a', locale: 'en-US'), isFalse);
      expect(
        isPartialNumber('-1', locale: 'en-US', allowNegative: false),
        isFalse,
      );
    });
  });

  group('ranges', () {
    test('round-trips start/end', () {
      final slider = SliderController(initial: [20, 80]);
      expect(slider.formValue, '20/80');
      final restored = SliderController(initial: [0, 0]);
      expect(restored.restoreFormValue('20/80'), isTrue);
      expect(restored.values, [20, 80]);
      expect(restored.restoreFormValue('20/x'), isFalse);
      expect(restored.values, [20, 80]);
      final single = SliderController();
      expect(single.restoreFormValue('42'), isTrue);
      expect(single.values, [42]);
    });
  });

  group('@ui-sdk/core/number', () {
    test('wrap keeps a value in a loop, like an angle or a carousel index', () {
      expect(wrap(370, 0, 360), 10);
      expect(wrap(-10, 0, 360), 350);
      expect(wrap(360, 0, 360), 0);
      expect(wrap(7, 0, 5), 2);
      expect(wrap(3, 2, 2), 2);
    });

    test(
      'stepBy moves by the step, the large step and the small step, and to the bounds',
      () {
        final r = range(0, 10, 0.5, largeStep: 2, smallStep: 0.1);
        expect(const NumberStepMove(1, NumberStep.normal).apply(1, r), 1.5);
        expect(const NumberStepMove(-1, NumberStep.large).apply(1, r), 0);
        expect(const NumberStepMove(1, NumberStep.small).apply(1, r), 1.1);
        expect(const NumberStepMove(1, NumberStep.large).apply(9.5, r), 10);
        expect(const NumberBoundMove(NumberBound.min).apply(4, r), 0);
        expect(
          const NumberBoundMove(NumberBound.max).apply(4, range(0, 10, 3)),
          9,
        );
        // Without a large step, it's ten steps; without a small one, the step.
        expect(
          const NumberStepMove(1, NumberStep.large).apply(0, range(0, 100, 1)),
          10,
        );
        expect(
          const NumberStepMove(1, NumberStep.small).apply(0, range(0, 100, 1)),
          1,
        );
      },
    );

    test(
      'fractionOf and valueAt map between values and positions, evenly or along a scale',
      () {
        expect(fractionOf(50, min: 0, max: 200), 0.25);
        expect(valueAt(0.25, min: 0, max: 200), 50);
        expect(fractionOf(-5, min: 0, max: 10), 0);
        expect(fractionOf(15, min: 0, max: 10), 1);
        expect(fractionOf(5, min: 3, max: 3), 0);
        const log = NumberScale.log;
        expect(
          fractionOf(200, min: 2, max: 2000, scale: log),
          closeTo(2 / 3, 1e-9),
        );
        expect(
          valueAt(0.5, min: 20, max: 20000, scale: log),
          closeTo(math.sqrt(20 * 20000), 1e-6),
        );
        expect(
          valueAt(
            fractionOf(1234, min: 20, max: 20000, scale: log),
            min: 20,
            max: 20000,
            scale: log,
          ),
          closeTo(1234, 1e-6),
        );
        final squared = NumberScale(to: math.sqrt, from: (p) => p * p);
        expect(fractionOf(25, min: 0, max: 100, scale: squared), 0.5);
        expect(valueAt(0.5, min: 0, max: 100, scale: squared), 25);
      },
    );

    test(
      'formatNumberRange writes what both ends share once, and a format function joins its texts',
      () {
        expect(
          formatNumberRange(
            5,
            10,
            locale: 'en-US',
            options: const NumberInputFormat(
              style: NumberInputStyle.currency,
              currency: 'USD',
              maximumFractionDigits: 0,
            ),
          ),
          matches(RegExp(r'^\$5\s?[–-]\s?\$?10$')),
        );
        expect(
          formatNumberRange(1, 3, locale: 'en-US', format: (v) => '$v km'),
          '1 km – 3 km',
        );
        expect(formatNumberRange(1, double.nan, locale: 'en-US'), '');
      },
    );

    test('a long unit or currency name reads back in every plural form', () {
      const km = NumberInputFormat(
        style: NumberInputStyle.unit,
        unit: 'kilometer',
        unitDisplay: NumberUnitDisplay.long,
      );
      for (final (locale, values) in [
        ('ru', [1, 2, 5, 21, 50, 1.5]),
        ('pl', [1, 2, 5, 22, 1.5]),
      ]) {
        for (final value in values) {
          expect(
            parseNumber(
              formatNumber(value, locale: locale, options: km),
              locale: locale,
              options: km,
            ),
            value,
            reason: '$locale $value',
          );
        }
      }
      // The currency name case (currencyDisplay: "name") has no Dart option.
    });

    test(
      'a value a locale writes as a word alone reads back, with its sign',
      () {
        const days = NumberInputFormat(
          style: NumberInputStyle.unit,
          unit: 'day',
          unitDisplay: NumberUnitDisplay.long,
        );
        for (final locale in ['ar', 'he']) {
          for (final value in [2, -2, 3]) {
            final text = formatNumber(value, locale: locale, options: days);
            expect(
              parseNumber(text, locale: locale, options: days),
              value,
              reason: '$locale $value',
            );
            expect(
              isPartialNumber(text, locale: locale, options: days),
              isTrue,
              reason: '$locale $value',
            );
          }
        }
        expect(
          formatNumber(-2, locale: 'ar', options: days),
          isNot(formatNumber(2, locale: 'ar', options: days)),
        );
        const whole = NumberInputFormat(
          style: NumberInputStyle.unit,
          unit: 'day',
          unitDisplay: NumberUnitDisplay.long,
          maximumFractionDigits: 0,
        );
        expect(
          parseNumber(
            formatNumber(2, locale: 'ar', options: whole),
            locale: 'ar',
            options: whole,
          ),
          2,
        );
        // new Intl.NumberFormat("zh", { numberingSystem: "hanidec" }).format(-2)
        expect(
          formatNumber(
            -2,
            locale: 'zh',
            options: const NumberInputFormat(numberingSystem: 'hanidec'),
          ),
          '-二',
        );
      },
    );

    test('formatNumberRange writes both ends whole when both are negative', () {
      expect(
        formatNumberRange(
          -0.05,
          -0.02,
          locale: 'en-US',
          options: const NumberInputFormat(style: NumberInputStyle.percent),
        ),
        '-5% – -2%',
      );
    });

    test('formatNumberToParts splits a value into its digits and symbols', () {
      final parts = formatNumberToParts(
        1234.5,
        locale: 'en-US',
        options: const NumberInputFormat(
          style: NumberInputStyle.currency,
          currency: 'USD',
        ),
      );
      expect(parts.map((p) => p.type), [
        'currency',
        'integer',
        'group',
        'integer',
        'decimal',
        'fraction',
      ]);
      expect(parts.map((p) => p.value).join(), r'$1,234.50');
      expect(formatNumberToParts(2, locale: 'en-US', format: (v) => '$v×'), [
        (type: 'literal', value: '2×'),
      ]);
      expect(formatNumberToParts(null), isEmpty);
    });

    // keyCode 229 and React's nativeEvent are read by the renderer, which
    // passes `composing`; see the Jaspr number stepper browser test.
    test(
      "stepFromKey leaves keys an input method is composing with alone, Safari's last one too",
      () {
        expect(stepFromKey('ArrowDown', composing: true), isNull);
        final move = stepFromKey('ArrowDown')! as NumberStepMove;
        expect((move.direction, move.size), (-1, NumberStep.normal));
      },
    );

    (int, NumberStep)? step(NumberMove? move) =>
        move is NumberStepMove ? (move.direction, move.size) : null;
    NumberBound? bound(NumberMove? move) =>
        move is NumberBoundMove ? move.bound : null;

    test('stepFromKey reads the APG keys into a move', () {
      expect(step(stepFromKey('ArrowUp')), (1, NumberStep.normal));
      expect(step(stepFromKey('ArrowRight')), (1, NumberStep.normal));
      expect(step(stepFromKey('ArrowLeft', shift: true)), (
        -1,
        NumberStep.large,
      ));
      expect(step(stepFromKey('ArrowDown', alt: true)), (-1, NumberStep.small));
      expect(step(stepFromKey('PageUp')), (1, NumberStep.large));
      expect(step(stepFromKey('PageDown')), (-1, NumberStep.large));
      expect(bound(stepFromKey('Home')), NumberBound.min);
      expect(bound(stepFromKey('End')), NumberBound.max);
      expect(stepFromKey('a'), isNull);
    });

    test(
      'right to left flips Left and Right only on a horizontal control, and a field leaves them to the caret',
      () {
        expect(step(stepFromKey('ArrowRight', rtl: true)), (
          -1,
          NumberStep.normal,
        ));
        expect(step(stepFromKey('ArrowLeft', rtl: true)), (
          1,
          NumberStep.normal,
        ));
        expect(step(stepFromKey('ArrowRight', rtl: true, vertical: true)), (
          1,
          NumberStep.normal,
        ));
        expect(step(stepFromKey('ArrowUp', rtl: true)), (1, NumberStep.normal));
        expect(stepFromKey('ArrowLeft', arrows: NumberArrows.vertical), isNull);
        expect(step(stepFromKey('ArrowUp', arrows: NumberArrows.vertical)), (
          1,
          NumberStep.normal,
        ));
      },
    );

    test("a key's move applied with stepBy is what a slider does", () {
      final r = range(0, 100, 5, largeStep: 20);
      double? press(String key, double value, {bool shift = false}) =>
          stepFromKey(key, shift: shift)?.apply(value, r);
      expect(press('ArrowRight', 50), 55);
      expect(press('ArrowRight', 50, shift: true), 70);
      expect(press('End', 50), 100);
      expect(press('Tab', 50), isNull);
    });

    test('arrows: horizontal leaves Up and Down to the page', () {
      expect(stepFromKey('ArrowUp', arrows: NumberArrows.horizontal), isNull);
      expect(stepFromKey('ArrowDown', arrows: NumberArrows.horizontal), isNull);
      expect(step(stepFromKey('ArrowRight', arrows: NumberArrows.horizontal)), (
        1,
        NumberStep.normal,
      ));
      expect(
        step(
          stepFromKey('ArrowRight', arrows: NumberArrows.horizontal, rtl: true),
        ),
        (-1, NumberStep.normal),
      );
    });
  });

  group('scrubbing', () {
    // A minute-long timeline with sections, landing within 1.5 seconds of each.
    final snap = NumberSnap([0, 9.5, 24, 38.5, 52], threshold: 1.5);
    final timeline = range(0, 60, 0.1, largeStep: 5, snap: snap);
    NumberRange withStep(double step, {NumberSnap? points}) =>
        range(0, 60, step, largeStep: 5, snap: points ?? snap);

    test(
      'scrubTo lands on the nearest point within the threshold, or else on the step grid',
      () {
        expect(timeline.scrubTo(23).value, 24);
        expect(timeline.scrubTo(25.4).value, 24);
        expect(timeline.scrubTo(25.6).value, 25.6);
        expect(timeline.scrubTo(30.04).value, 30);
        expect(timeline.scrubTo(23, useSnap: false).value, 23);
        expect(timeline.scrubTo(23.456, useSnap: false).value, 23.5);
        expect(withStep(0).scrubTo(23.456, useSnap: false).value, 23.456);
        expect(withStep(0).scrubTo(70, useSnap: false).value, 60);
        expect(
          withStep(
            0.1,
            points: NumberSnap([22, 23.5], threshold: 2),
          ).scrubTo(23).value,
          23.5,
        );
        expect(
          range(
            0,
            10,
            1,
            snap: NumberSnap([-1], threshold: 3),
          ).scrubTo(1).value,
          0,
        );
        expect(timeline.scrubTo(23), (value: 24.0, point: 24.0));
        expect(timeline.scrubTo(30), (value: 30.0, point: null));
      },
    );

    test(
      'eases toward a point: unchanged at the threshold, faster as it closes in, and onto the point',
      () {
        expect(timeline.scrubTo(22.5, ease: true), (value: 22.5, point: 24.0));
        expect(timeline.scrubTo(23.25, ease: true), (
          value: 23.625,
          point: 24.0,
        ));
        expect(timeline.scrubTo(24, ease: true), (value: 24.0, point: 24.0));
        expect(
          timeline.scrubTo(23.25, curve: (t) => t * t).value,
          closeTo(23.4375, 1e-9),
        );
        // Two points a threshold apart on each side meet without a jump.
        final collapse = range(
          0,
          160,
          1,
          snap: NumberSnap([0, 160], threshold: 80),
        );
        final shown = [
          79.9,
          80.0,
          80.1,
        ].map((p) => collapse.scrubTo(p, ease: true).value).toList();
        expect(shown[1], 80);
        expect((shown[2] - shown[0]).abs(), lessThan(0.5));
        expect(
          range(
            0,
            160,
            1,
            snap: NumberSnap([0], threshold: 0),
          ).scrubTo(5, ease: true),
          (value: 5.0, point: null),
        );
      },
    );

    test(
      "a step stops at the first point it reaches ahead, and leaves the point it's on",
      () {
        expect(timeline.stepBy(22.4, 1), 24);
        expect(timeline.stepBy(22.3, 1), 22.4);
        expect(timeline.stepBy(24, 1), 24.1);
        expect(timeline.stepBy(24.1, -1), 24);
        // A large step stops at the first point it passes.
        expect(timeline.stepBy(5, 1, size: NumberStep.large), 9.5);
        expect(timeline.stepBy(24, 1, size: NumberStep.large), 29);
        // Bounds don't snap, and `snap: false` steps past points.
        expect(const NumberBoundMove(NumberBound.max).apply(30, timeline), 60);
        expect(timeline.stepBy(22.4, 1, useSnap: false), 22.5);
      },
    );
  });
}
