import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'significant digit limits follow the quantity across decimal places',
    () {
      const options = NumberInputFormat(
        minimumSignificantDigits: 3,
        maximumSignificantDigits: 3,
      );
      final f = numberFormatter(locale: 'en', options: options);
      expect([0, .00001234, 1, 12345, 999.9].map(f.format), [
        '0.00',
        '0.0000123',
        '1.00',
        '12,300',
        '1,000',
      ]);
      final field = NumberInputController(
        locale: 'en',
        formatOptions: options,
        initial: 1.23456,
        step: .000001,
      );
      expect(field.text, '1.23');
      expect(field.value, 1.23456);
      expect(field.parse(field.text), 1.23);
      final compact = numberFormatter(
        locale: 'en',
        options: const NumberInputFormat(
          compactDisplay: NumberCompactDisplay.short,
          minimumSignificantDigits: 3,
          maximumSignificantDigits: 3,
        ),
      );
      expect(compact.format(999.9), '1.00K');
      expect(compact.format(1200), '1.20K');
      expect(compact.formatRange(1200, 1200.1), '~1.20K');
      final ignored = numberFormatter(
        locale: 'en',
        options: const NumberInputFormat(
          maximumSignificantDigits: 2,
          minimumFractionDigits: 5,
          maximumFractionDigits: 1,
        ),
      );
      expect(ignored.format(1.25), '1.3');
    },
  );

  test('rounding priority resolves a tie again after a carry', () {
    for (final (priority, expected) in [
      (NumberRoundingPriority.morePrecision, ['2.0', '10.00', '10.00']),
      (NumberRoundingPriority.lessPrecision, ['2.00', '10', '10']),
    ]) {
      final f = numberFormatter(
        locale: 'en',
        options: NumberInputFormat(
          minimumFractionDigits: 2,
          maximumFractionDigits: 2,
          minimumSignificantDigits: 2,
          maximumSignificantDigits: 3,
          roundingPriority: priority,
        ),
      );
      expect([1.9999, 9.9999, 10].map(f.format), expected);
    }
    const compact = NumberInputFormat(
      compactDisplay: NumberCompactDisplay.short,
      minimumFractionDigits: 2,
    );
    expect(
      numberFormatter(locale: 'en', options: compact, step: 1).format(1234.5),
      '1.235K',
    );
  });

  test(
    'significant digit validation honors bounds and increment conflicts',
    () {
      for (final options in [
        const NumberInputFormat(minimumSignificantDigits: 0),
        const NumberInputFormat(maximumSignificantDigits: 22),
        const NumberInputFormat(
          minimumSignificantDigits: 3,
          maximumSignificantDigits: 2,
        ),
        const NumberInputFormat(
          minimumSignificantDigits: 1,
          roundingIncrement: 5,
        ),
        const NumberInputFormat(
          roundingPriority: NumberRoundingPriority.morePrecision,
          roundingIncrement: 5,
          maximumFractionDigits: 0,
        ),
      ]) {
        expect(
          () => numberFormatter(locale: 'en', options: options),
          throwsArgumentError,
        );
      }
    },
  );

  test('native general increments use exact decimal endpoints in ranges', () {
    final f = numberFormatter(
      locale: 'en',
      options: const NumberInputFormat(
        minimumFractionDigits: 3,
        maximumFractionDigits: 3,
        roundingIncrement: 2,
      ),
    );
    const x = 123456789012345.38;
    expect(f.formatToParts(x).last, (type: 'fraction', value: '400'));
    expect(f.formatRangeToParts(x, x).last, (
      type: 'fraction',
      value: '380',
      source: 'shared',
    ));
  }, testOn: 'vm');

  test('cash rounding uses the fixed precision of the displayed currency', () {
    const cash = NumberInputFormat(
      style: NumberInputStyle.currency,
      currency: 'USD',
      roundingIncrement: 5,
      roundingMode: NumberRoundingMode.halfEven,
    );
    final field = NumberInputController(
      locale: 'en',
      initial: 1.075,
      formatOptions: cash,
    );
    expect(field.text, r'$1.10');
    expect(field.value, 1.075);
    expect(field.parse(field.text), 1.1);
    final f = numberFormatter(locale: 'en', options: cash);
    expect(f.format(-1.025), r'-$1.00');
    expect(f.formatRange(1.021, 1.024), r'~$1.00');
    expect(f.formatRange(1.021, 1.026), r'$1.00 – $1.05');
    final percent = numberFormatter(
      locale: 'en',
      options: const NumberInputFormat(
        style: NumberInputStyle.percent,
        roundingIncrement: 25,
      ),
    );
    expect(percent.format(.62), '50%');
    expect(percent.format(.63), '75%');
  });

  test('compact increments round again at a magnitude boundary', () {
    final f = numberFormatter(
      locale: 'en',
      options: const NumberInputFormat(
        compactDisplay: NumberCompactDisplay.short,
        maximumFractionDigits: 0,
        roundingIncrement: 2,
      ),
    );
    expect(f.format(998.5), '998');
    expect(f.format(999.5), '2K');
    expect(f.format(-999500), '-2M');
    final coarse = numberFormatter(
      locale: 'en',
      options: const NumberInputFormat(
        compactDisplay: NumberCompactDisplay.short,
        maximumFractionDigits: 0,
        roundingIncrement: 1000,
        roundingMode: NumberRoundingMode.ceil,
      ),
    );
    expect(coarse.format(.01), '1000K');
    expect(coarse.format(1000), '1000M');
  });

  test(
    'increment validation uses resolved fraction digits and control steps',
    () {
      for (final options in [
        const NumberInputFormat(roundingIncrement: 0),
        const NumberInputFormat(roundingIncrement: 3, maximumFractionDigits: 0),
        const NumberInputFormat(roundingIncrement: 5),
        const NumberInputFormat(
          roundingIncrement: 5,
          minimumFractionDigits: 1,
          maximumFractionDigits: 2,
        ),
        const NumberInputFormat(
          roundingIncrement: 5,
          compactDisplay: NumberCompactDisplay.short,
        ),
      ]) {
        expect(
          () => numberFormatter(locale: 'en', options: options),
          throwsArgumentError,
        );
      }
      const cash = NumberInputFormat(
        style: NumberInputStyle.currency,
        currency: 'USD',
        roundingIncrement: 5,
      );
      expect(
        () => numberFormatter(locale: 'en', options: cash, step: .001),
        throwsArgumentError,
      );
      const precise = NumberInputFormat(
        roundingIncrement: 25,
        minimumFractionDigits: 4,
      );
      expect(
        numberFormatter(locale: 'en', options: precise).format(.1263),
        '0.1275',
      );
    },
  );

  test('rounding modes resolve positive and negative decimal ties', () {
    for (final (mode, expected) in [
      (NumberRoundingMode.ceil, ['-2', '-2', '3', '3']),
      (NumberRoundingMode.floor, ['-3', '-3', '2', '2']),
      (NumberRoundingMode.expand, ['-3', '-3', '3', '3']),
      (NumberRoundingMode.trunc, ['-2', '-2', '2', '2']),
      (NumberRoundingMode.halfCeil, ['-3', '-2', '3', '3']),
      (NumberRoundingMode.halfFloor, ['-3', '-3', '2', '3']),
      (NumberRoundingMode.halfExpand, ['-3', '-3', '3', '3']),
      (NumberRoundingMode.halfTrunc, ['-3', '-2', '2', '3']),
      (NumberRoundingMode.halfEven, ['-3', '-2', '2', '3']),
    ]) {
      final f = numberFormatter(
        locale: 'en',
        options: NumberInputFormat(
          maximumFractionDigits: 0,
          roundingMode: mode,
        ),
      );
      expect(
        [-2.501, -2.5, 2.5, 2.501].map(f.format),
        expected,
        reason: mode.name,
      );
    }
    const cents = NumberInputFormat(
      maximumFractionDigits: 2,
      roundingMode: NumberRoundingMode.halfEven,
    );
    final field = NumberInputController(
      locale: 'en',
      initial: 1.125,
      formatOptions: cents,
    );
    expect(field.text, '1.12');
    final f = numberFormatter(locale: 'en', options: cents);
    expect(f.format(-1.135), '-1.14');
    expect(f.formatRange(1.12, 1.125), '~1.12');
    final compact = numberFormatter(
      locale: 'en',
      options: const NumberInputFormat(
        compactDisplay: NumberCompactDisplay.short,
        maximumFractionDigits: 0,
        roundingMode: NumberRoundingMode.ceil,
      ),
    );
    expect(compact.format(999.1), '1K');
    expect(compact.format(-999.1), '-999');
  });

  test('ranges place the shared unit inside a compact prefix', () {
    final sw = numberFormatter(
      locale: 'sw',
      options: const NumberInputFormat(
        style: NumberInputStyle.percent,
        compactDisplay: NumberCompactDisplay.long,
      ),
    );
    expect(sw.formatRange(1000, 2000), 'elfu asilimia 100–200');
  });

  test('native repeated compact words preserve thin range spaces', () {
    final mk = numberFormatter(
      locale: 'mk',
      options: const NumberInputFormat(
        compactDisplay: NumberCompactDisplay.long,
      ),
    );
    expect(mk.formatRange(1000, 2000), '1 илјада  –  2 илјади');
  }, testOn: 'vm');

  test(
    'native compact currency range parts follow ICU currency spacing spans',
    () {
      final amount = numberFormatter(
        locale: 'en',
        options: const NumberInputFormat(
          style: NumberInputStyle.currency,
          currency: 'XYZ',
          compactDisplay: NumberCompactDisplay.short,
        ),
      );
      expect(amount.formatRangeToParts(1000, 2000), [
        (type: 'currency', value: 'XYZ', source: 'shared'),
        (type: 'literal', value: ' ', source: 'startRange'),
        (type: 'integer', value: '1', source: 'shared'),
        (type: 'literal', value: '–', source: 'endRange'),
        (type: 'integer', value: '2', source: 'shared'),
        (type: 'compact', value: 'K', source: 'shared'),
      ]);
    },
    testOn: 'vm',
  );

  test('native compact magnitudes follow the locale’s available patterns', () {
    const words = NumberInputFormat(compactDisplay: NumberCompactDisplay.long);
    final pashto = numberFormatter(locale: 'ps-u-nu-latn', options: words);
    expect(pashto.format(1000), '1000');
    expect(pashto.format(1e9), '1G');
    final asturian = numberFormatter(locale: 'ast', options: words);
    expect(asturian.format(3e9), '3000 millones');
  }, testOn: 'vm');

  test('the currency code can change numeric separators within one locale', () {
    NumberInputController field(String locale, String code) =>
        NumberInputController(
          initial: 1234.5,
          locale: locale,
          formatOptions: NumberInputFormat(
            style: NumberInputStyle.currency,
            currency: code,
            minimumFractionDigits: 2,
          ),
        );
    final euro = field('en-DK', 'EUR'), dollar = field('en-DK', 'USD');
    expect(euro.text, '€1,234.50');
    expect(dollar.text, r'1.234,50 US$');
    for (final input in [euro, dollar, field('pt-PT', 'PTE')]) {
      expect(input.parse(input.text), 1234.5);
    }
  });

  test('native escudo amounts use the monetary decimal separator', () {
    expect(
      numberFormatter(
        locale: 'pt-PT',
        options: const NumberInputFormat(
          style: NumberInputStyle.currency,
          currency: 'PTE',
          minimumFractionDigits: 2,
        ),
      ).formatToParts(1.5).where((p) => p.type == 'decimal').single.value,
      r'$',
    );
  }, testOn: 'vm');

  test(
    'compact patterns position the sign and currency around the magnitude',
    () {
      final sw = numberFormatter(
        locale: 'sw',
        options: const NumberInputFormat(
          style: NumberInputStyle.currency,
          currency: 'EUR',
          compactDisplay: NumberCompactDisplay.short,
        ),
      );
      expect(sw.format(-12000), '€ elfu -12');
      expect(sw.formatRangeToParts(-12000, -12000), [
        (type: 'currency', value: '€', source: 'shared'),
        (type: 'literal', value: ' ', source: 'shared'),
        (type: 'compact', value: 'elfu', source: 'shared'),
        (type: 'literal', value: ' ', source: 'shared'),
        (type: 'approximatelySign', value: '~', source: 'shared'),
        (type: 'minusSign', value: '-', source: 'shared'),
        (type: 'integer', value: '12', source: 'shared'),
      ]);
      final he = numberFormatter(
        locale: 'he',
        options: const NumberInputFormat(
          compactDisplay: NumberCompactDisplay.short,
        ),
      );
      expect(he.formatToParts(1000).last, (type: 'literal', value: '‏'));
      final euros = numberFormatter(
        locale: 'en-u-nu-arab',
        options: const NumberInputFormat(
          style: NumberInputStyle.currency,
          currency: 'EUR',
          compactDisplay: NumberCompactDisplay.long,
        ),
      );
      expect(euros.format(12000), '€١٢K');
    },
  );

  test('unit patterns and plurals follow the resolved number locale', () {
    const days = NumberInputFormat(
      style: NumberInputStyle.unit,
      unit: 'day',
      unitDisplay: NumberUnitDisplay.long,
    );
    final fallback = numberFormatter(locale: 'zz', options: days);
    expect(fallback.format(1), '1 day');
    expect(fallback.format(2), '2 days');
    final marked = numberFormatter(
      locale: 'zz',
      options: const NumberInputFormat(
        style: NumberInputStyle.unit,
        unit: 'day',
        unitDisplay: NumberUnitDisplay.long,
        numberingSystem: 'arab',
      ),
    );
    expect(marked.format(1), '١ day');
  });

  test('compact percentages use localized unit parts after scaling', () {
    const percent = NumberInputFormat(
      style: NumberInputStyle.percent,
      compactDisplay: NumberCompactDisplay.short,
    );
    final field = NumberInputController(
      locale: 'de',
      formatOptions: percent,
      initial: .25,
    );
    expect(field.text, '25 %');
    expect(field.parse(field.text), .25);
    expect(numberFormatter(locale: 'de', options: percent).formatToParts(.25), [
      (type: 'integer', value: '25'),
      (type: 'literal', value: ' '),
      (type: 'unit', value: '%'),
    ]);
    expect(
      numberFormatter(locale: 'sw', options: percent).format(1.25),
      'asilimia 125',
    );
    final unit = numberFormatter(
      locale: 'de',
      options: const NumberInputFormat(
        style: NumberInputStyle.unit,
        unit: 'percent',
        compactDisplay: NumberCompactDisplay.short,
      ),
    );
    expect(unit.format(.25), '0,25 %');
  });

  test('compact patterns use signed exact values and rounded plural forms', () {
    const words = NumberInputFormat(compactDisplay: NumberCompactDisplay.long);
    final french = numberFormatter(locale: 'fr', options: words);
    expect(french.format(1000), 'mille');
    expect(french.format(-1000), '-1 millier');
    final italian = numberFormatter(
      locale: 'it',
      options: const NumberInputFormat(
        compactDisplay: NumberCompactDisplay.long,
        maximumFractionDigits: 1,
      ),
    );
    expect(italian.format(1234.5), '1,2 mila');
    expect(french.format(999995), '1 million');
    final wide = numberFormatter(
      locale: 'en',
      options: const NumberInputFormat(
        compactDisplay: NumberCompactDisplay.long,
        minimumFractionDigits: 100,
      ),
    );
    expect(wide.format(1234.5), '1.2345${'0' * 96} thousand');
  });

  test(
    'compact precision preserves decimal ties below the first abbreviation',
    () {
      final cents = numberFormatter(
        locale: 'en',
        options: const NumberInputFormat(
          style: NumberInputStyle.currency,
          currency: 'USD',
          compactDisplay: NumberCompactDisplay.short,
          maximumFractionDigits: 2,
          minimumFractionDigits: 2,
        ),
      );
      expect(cents.format(1.005), r'$1.01');
      final precise = numberFormatter(
        locale: 'en',
        options: const NumberInputFormat(
          compactDisplay: NumberCompactDisplay.long,
          minimumFractionDigits: 100,
        ),
      );
      expect(precise.format(12.5), '12.5${'0' * 99}');
      final compact = numberFormatter(
        locale: 'en',
        options: const NumberInputFormat(
          compactDisplay: NumberCompactDisplay.short,
        ),
      );
      expect(compact.format(999.99), '1K');
      expect(compact.format(.00001234), '0.000012');
    },
  );

  test(
    'compact currency uses its currency pattern for either display width',
    () {
      for (final width in NumberCompactDisplay.values) {
        final euro = numberFormatter(
          locale: 'en',
          options: NumberInputFormat(
            style: NumberInputStyle.currency,
            currency: 'EUR',
            compactDisplay: width,
          ),
        );
        expect(euro.formatToParts(12000), [
          (type: 'currency', value: '€'),
          (type: 'integer', value: '12'),
          (type: 'compact', value: 'K'),
        ]);
        final german = numberFormatter(
          locale: 'de',
          options: NumberInputFormat(
            style: NumberInputStyle.currency,
            currency: 'EUR',
            compactDisplay: width,
          ),
        );
        expect(german.format(12345), '12.345 €');
      }
    },
  );

  test('compact unit labels agree with the rounded full quantity', () {
    const days = NumberInputFormat(
      style: NumberInputStyle.unit,
      unit: 'day',
      unitDisplay: NumberUnitDisplay.long,
      compactDisplay: NumberCompactDisplay.short,
    );
    final english = numberFormatter(locale: 'en', options: days);
    expect(english.format(1000), '1K days');
    final russian = numberFormatter(locale: 'ru', options: days);
    String word(num value) => russian.formatToParts(value).last.value;
    expect(word(1000), 'дней');
    expect(word(1001), 'день');
    expect(word(1001.5), 'дня');
    expect(english.formatRangeToParts(1000, 1000).last, (
      type: 'unit',
      value: 'days',
      source: 'shared',
    ));
  });

  test(
    'large unit values retain the locale’s distinct numeric plural operands',
    () {
      const days = NumberInputFormat(
        style: NumberInputStyle.unit,
        unit: 'day',
        unitDisplay: NumberUnitDisplay.long,
      );
      String word(String locale, num n) => numberFormatter(
        locale: locale,
        options: days,
      ).formatToParts(n).last.value;
      expect(word('fr', 1e18), 'jour');
      expect(word('ar-EG', 1e30), 'يومًا');
      expect(word('ar-EG', 1e100), 'أيام');
    },
  );

  test(
    'fixed precision rounds decimal ties and supports 100 fractional digits',
    () {
      final cents = numberFormatter(
        locale: 'en',
        options: const NumberInputFormat(
          minimumFractionDigits: 2,
          maximumFractionDigits: 2,
        ),
      );
      expect(cents.format(1.005), '1.01');
      expect(cents.format(-999.995), '-1,000.00');
      final precise = numberFormatter(
        locale: 'en',
        options: const NumberInputFormat(minimumFractionDigits: 100),
      );
      expect(precise.formatToParts(1.25).last, (
        type: 'fraction',
        value: '25${'0' * 98}',
      ));
      expect(precise.format(1e-100), '0.${'0' * 99}1');
      expect(precise.format(1e-101), '0.${'0' * 100}');
      final percent = numberFormatter(
        locale: 'en',
        options: const NumberInputFormat(
          style: NumberInputStyle.percent,
          useGrouping: false,
        ),
      );
      expect(percent.format(1e308), '1${'0' * 310}%');
      expect(
        () => numberFormatter(
          options: const NumberInputFormat(maximumFractionDigits: 101),
        ),
        throwsArgumentError,
      );
    },
  );

  test('trailing zeros are stripped only from rounded whole values', () {
    const unit = NumberInputFormat(
      style: NumberInputStyle.unit,
      unit: 'day',
      unitDisplay: NumberUnitDisplay.long,
      minimumFractionDigits: 2,
      maximumFractionDigits: 2,
      trailingZeroDisplay: NumberTrailingZeroDisplay.stripIfInteger,
    );
    final days = numberFormatter(locale: 'en', options: unit);
    expect(days.format(1.001), '1 day');
    expect(days.format(1.2), '1.20 days');
    expect(days.formatRange(1, 1.001), '~1 day');
    final field = NumberInputController(
      locale: 'en-u-nu-hanidec',
      formatOptions: unit,
      initial: 1.2,
    );
    expect(field.text, '一.二〇 days');
    expect(field.parse(field.text), 1.2);
    final thousands = numberFormatter(
      locale: 'fr',
      options: const NumberInputFormat(
        compactDisplay: NumberCompactDisplay.long,
        minimumFractionDigits: 2,
        maximumFractionDigits: 2,
        trailingZeroDisplay: NumberTrailingZeroDisplay.stripIfInteger,
      ),
    );
    expect(thousands.formatToParts(1000), [(type: 'compact', value: 'mille')]);
    expect(
      numberFormatter(
        locale: 'en',
        options: const NumberInputFormat(minimumFractionDigits: 2),
      ).format(1),
      '1.00',
    );
  });

  test(
    'integer padding precedes localized grouping and preserves numeric values',
    () {
      const padded = NumberInputFormat(minimumIntegerDigits: 4);
      final field = NumberInputController(
        locale: 'ar-EG-u-nu-deva',
        formatOptions: padded,
        initial: 1.25,
      );
      expect(field.text, '०,००१.२५');
      expect(field.parse(field.text), 1.25);
      final f = numberFormatter(locale: 'en', options: padded);
      expect(f.formatRange(1, 2), '0,001–0,002');
      expect(f.formatToParts(1), [
        (type: 'integer', value: '0'),
        (type: 'group', value: ','),
        (type: 'integer', value: '001'),
      ]);
      final compact = numberFormatter(
        locale: 'en',
        options: const NumberInputFormat(
          compactDisplay: NumberCompactDisplay.short,
          minimumIntegerDigits: 3,
        ),
      );
      expect(compact.format(1234), '001.2K');
      expect(
        numberFormatter(
          locale: 'en',
          options: const NumberInputFormat(
            minimumIntegerDigits: 21,
            useGrouping: false,
          ),
        ).format(1),
        '000000000000000000001',
      );
      for (final n in [0, 22]) {
        expect(
          () => numberFormatter(
            options: NumberInputFormat(minimumIntegerDigits: n),
          ),
          throwsRangeError,
        );
      }
    },
  );

  test('regional currency separators round-trip through number input', () {
    const usd = NumberInputFormat(
      style: NumberInputStyle.currency,
      currency: 'USD',
    );
    final field = NumberInputController(
      locale: 'en-ES',
      formatOptions: usd,
      initial: 1234.5,
    );
    expect(formatNumber(1234.5, locale: 'en-ES'), '1.234,5');
    expect(field.text, r'US$1,234.50');
    expect(field.parse(field.text), 1234.5);
    expect(
      numberFormatter(locale: 'fr-CH', options: usd).format(234.5),
      r'234.50 $US',
    );
  });

  test('locale fallback discards extensions and retains explicit options', () {
    expect(formatNumber(12, locale: 'zz-u-nu-arab'), '12');
    expect(
      numberFormatter(
        locale: 'zz-u-nu-arab',
        options: const NumberInputFormat(numberingSystem: 'arab'),
      ).format(12),
      '١٢',
    );
    expect(formatNumber(-1.5, locale: 'iw'), formatNumber(-1.5, locale: 'he'));
  });
  test(
    'an explicit numbering system overrides the locale in labels and input',
    () {
      const options = NumberInputFormat(numberingSystem: 'hanidec');
      final f = numberFormatter(locale: 'en-u-nu-arab', options: options);
      expect(f.format(301.5), '三〇一.五');
      expect(f.formatRange(1, 2), '一–二');
      final c = NumberInputController(
        initial: 301.5,
        locale: 'en-u-nu-arab',
        formatOptions: options,
      );
      expect(c.parse(c.text), 301.5);
      expect(c.acceptsDraft('二.一'), isTrue);
      expect(
        numberFormatter(
          locale: 'en-u-nu-arab',
          options: const NumberInputFormat(numberingSystem: 'unknown'),
        ).format(3),
        '٣',
      );
      expect(
        () => numberFormatter(
          options: const NumberInputFormat(numberingSystem: 'nu-arab'),
        ),
        throwsArgumentError,
      );
    },
  );

  test(
    'numbering systems drive displayed digits, range parts and editable text',
    () {
      final arabic = numberFormatter(locale: 'en-u-nu-arab');
      expect(arabic.format(-1234.5), '؜-١٬٢٣٤٫٥');
      final devanagari = numberFormatter(locale: 'en-u-ca-gregory-nu-deva');
      expect(devanagari.formatRange(1234, 2345), '१,२३४–२,३४५');
      final bold = NumberInputController(
        locale: 'en-u-nu-mathbold',
        initial: 1234.5,
      );
      expect(bold.text, '𝟏,𝟐𝟑𝟒.𝟓');
      expect(bold.parse(bold.text), 1234.5);
      final han = numberFormatter(locale: 'en-u-nu-hanidec');
      expect(han.formatToParts(10.2), [
        (type: 'integer', value: '一〇'),
        (type: 'decimal', value: '.'),
        (type: 'fraction', value: '二'),
      ]);
      expect(parseNumber('一〇.二', locale: 'en-u-nu-hanidec'), 10.2);
      expect(formatNumber(-1.5, locale: 'ar-EG-u-nu-latn'), '‎-1.5');
      expect(formatNumber(12, locale: 'en-x-u-nu-arab'), '12');
      expect(formatNumber(12, locale: 'en-u-nu-unknown'), '12');
    },
  );
  test(
    'currency uses the regional symbol, alphabetic spacing and direction marks',
    () {
      LocaleNumberFormatter currency(
        String locale,
        String code, {
        String? symbol,
      }) => numberFormatter(
        locale: locale,
        options: NumberInputFormat(
          style: NumberInputStyle.currency,
          currency: code,
          currencySymbol: symbol,
        ),
      );
      final mexico = currency('es-MX', 'EUR');
      expect(mexico.format(12), 'EUR 12.00');
      expect(mexico.format(double.infinity), 'EUR∞');
      expect(currency('en-CA', 'USD').format(12), r'US$12.00');
      expect(currency('fr', 'USD').format(12), '12,00 \$US');
      expect(currency('en', 'XYZ').format(-12), '-XYZ 12.00');
      expect(
        currency('es-MX', 'EUR', symbol: 'credits').format(12),
        'credits 12.00',
      );
      expect(
        currency('en', 'USD', symbol: 'credits').formatRange(1, 2),
        'credits1.00 – credits2.00',
      );
      expect(
        currency('en', 'CHF', symbol: 'c').formatRange(1, 2),
        'c 1.00–2.00',
      );
      expect(currency('en-u-nu-arab', 'USD').format(-12), '؜-١٢٫٠٠ \$');
      expect(currency('ar-EG-u-nu-latn', 'EUR').format(-12), '‏‎-12.00 €');
      expect(
        currency('en-u-nu-hanidec', 'USD', symbol: 'Cash').format(12),
        'Cash一二.〇〇',
      );
      final parts = currency('ar-EG', 'EGP').formatToParts(-1);
      expect(parts.first, (type: 'literal', value: '؜'));
      expect(parts.last, (type: 'literal', value: '‏'));
      expect(parts.where((p) => p.type == 'currency').single.value, 'ج.م.');
    },
  );
  test('grouping follows locale, rounded magnitude and compact defaults', () {
    String label(
      String locale,
      num value, [
      NumberInputFormat options = const NumberInputFormat(),
    ]) => numberFormatter(locale: locale, options: options).format(value);
    expect(label('es', 1234), '1234');
    expect(label('es', 12345), '12.345');
    expect(label('es-MX', 1234), '1,234');
    expect(
      label('es', 1234, const NumberInputFormat(useGrouping: true)),
      '1.234',
    );
    expect(
      label(
        'hi-IN',
        1234567,
        const NumberInputFormat(grouping: NumberGrouping.min2),
      ),
      '12,34,567',
    );
    expect(
      label(
        'hi-IN',
        1234,
        const NumberInputFormat(grouping: NumberGrouping.min2),
      ),
      '1234',
    );
    expect(
      label('hi-IN', 1234567, const NumberInputFormat(useGrouping: false)),
      '1234567',
    );
    expect(
      label(
        'ja',
        1234,
        const NumberInputFormat(compactDisplay: NumberCompactDisplay.short),
      ),
      '1234',
    );
    expect(
      label(
        'ja',
        1234,
        const NumberInputFormat(
          compactDisplay: NumberCompactDisplay.short,
          useGrouping: true,
        ),
      ),
      '1,234',
    );
    expect(
      label('es', 9999.99, const NumberInputFormat(maximumFractionDigits: 0)),
      '10.000',
    );
    final f = numberFormatter(locale: 'es');
    expect(f.formatToParts(1234), [(type: 'integer', value: '1234')]);
    expect(f.formatRange(1234, 1235), '1234-1235');
  });

  test('a reusable number formatter exposes raw localized formatting', () {
    NumberInputFormat percent() =>
        NumberInputFormat(style: NumberInputStyle.percent);
    final f = numberFormatter(locale: 'en-US', options: percent());
    expect(
      identical(f, numberFormatter(locale: 'en-US', options: percent())),
      isTrue,
    );
    expect(
      identical(f, numberFormatter(locale: 'de', options: percent())),
      isFalse,
    );
    expect(f.formatRange(-.05, -.02), '-5–2%');
    expect(f.formatRangeToParts(-.05, -.02), [
      (type: 'minusSign', value: '-', source: 'shared'),
      (type: 'integer', value: '5', source: 'startRange'),
      (type: 'literal', value: '–', source: 'shared'),
      (type: 'integer', value: '2', source: 'endRange'),
      (type: 'percentSign', value: '%', source: 'shared'),
    ]);
    expect(f.format(double.infinity), '∞%');
    expect(f.formatToParts(double.nan), [
      (type: 'nan', value: 'NaN'),
      (type: 'percentSign', value: '%'),
    ]);
    expect(f.formatRange(double.infinity, double.infinity), '~∞%');
    expect(() => f.formatRange(0, double.nan), throwsArgumentError);
    const days = NumberInputFormat(
      style: NumberInputStyle.unit,
      unit: 'day',
      unitDisplay: NumberUnitDisplay.long,
    );
    final unit = numberFormatter(locale: 'ar-EG', options: days);
    expect(unit.format(-2), unit.format(2));
    expect(
      formatNumber(-2, locale: 'ar-EG', options: days),
      isNot(unit.format(-2)),
    );
    final compact = numberFormatter(
      locale: 'en',
      options: const NumberInputFormat(
        compactDisplay: NumberCompactDisplay.short,
      ),
    );
    expect(compact.format(double.negativeInfinity), '-∞');
    expect(compact.formatToParts(double.infinity), [
      (type: 'infinity', value: '∞'),
    ]);
  });

  test(
    'number labels use locale, step precision and a finite custom value',
    () {
      const percent = NumberInputFormat(style: NumberInputStyle.percent);
      expect(formatNumber(1234.5, locale: 'de-DE'), '1.234,5');
      expect(formatNumber(.12345, locale: 'en', options: percent), '12%');
      expect(
        formatNumber(.12345, locale: 'en', step: .00001, options: percent),
        '12.345%',
      );
      expect(formatNumber(.12345, locale: 'en', options: percent), '12%');
      expect(
        formatNumber(
          1.23456,
          locale: 'en',
          options: const NumberInputFormat(maximumFractionDigits: 2),
          step: .00001,
        ),
        '1.23',
      );
      expect(formatNumber(23, format: (value) => '#$value'), '#23');
      for (final value in [
        null,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          formatNumber(value, format: (_) => fail('unexpected callback')),
          '',
        );
      }
    },
  );

  test(
    'range formatting preserves negative signs and custom endpoint labels',
    () {
      const percent = NumberInputFormat(style: NumberInputStyle.percent);
      expect(
        formatNumberRange(-.05, -.02, locale: 'en', options: percent),
        '-5% – -2%',
      );
      expect(formatNumberRange(0, 0, format: (n) => '#$n'), '#0 – #0');
      expect(formatNumberRange(5, 2, locale: 'en'), '5–2');
      expect(
        formatNumberRange(
          double.infinity,
          1,
          format: (_) => fail('unexpected callback'),
        ),
        '',
      );
      expect(formatNumberRange(0, double.nan), '');
    },
  );

  test('range patterns share units and mark equal endpoints', () {
    const percent = NumberInputFormat(style: NumberInputStyle.percent);
    const currency = NumberInputFormat(
      style: NumberInputStyle.currency,
      currency: 'EUR',
      currencySymbol: 'credits',
    );
    const web = bool.fromEnvironment('dart.library.js_interop');
    expect(
      formatNumberRange(.05, .1, locale: 'de', options: percent),
      '5–10 %',
    );
    expect(formatNumberRange(5, 5, locale: 'ja'), '約5');
    if (web) {
      const locale = 'en-u-nu-arab';
      expect(formatNumber(12, locale: locale), '١٢');
      expect(formatNumberToParts(12, locale: locale), [
        (type: 'integer', value: '١٢'),
      ]);
      final negatives = formatNumberRange(-2, -1, locale: locale);
      expect(
        negatives,
        '${formatNumber(-2, locale: locale)} – ${formatNumber(-1, locale: locale)}',
      );
      final arabicDigits = formatNumberRange(1, 2, locale: 'en-u-nu-arab');
      expect(arabicDigits, allOf(contains('١'), contains('٢')));
    }
    final label = formatNumberRange(2, 4, locale: 'de', options: currency);
    expect(label, '2,00–4,00 credits');
  });

  test(
    'number parts preserve grouped digits, signs and custom currency symbols',
    () {
      const currency = NumberInputFormat(
        style: NumberInputStyle.currency,
        currency: 'USD',
        currencySymbol: '-',
      );
      expect(formatNumberToParts(-1234.5, locale: 'en', options: currency), [
        (type: 'minusSign', value: '-'),
        (type: 'currency', value: '-'),
        (type: 'integer', value: '1'),
        (type: 'group', value: ','),
        (type: 'integer', value: '234'),
        (type: 'decimal', value: '.'),
        (type: 'fraction', value: '50'),
      ]);
      const percent = NumberInputFormat(style: NumberInputStyle.percent);
      for (final locale in ['de', 'ar_EG', 'fa', 'bn', 'hi', 'fr_CA']) {
        final parts = formatNumberToParts(
          -.125,
          locale: locale,
          options: percent,
          step: .001,
        );
        expect(
          parts.map((part) => part.value).join(),
          formatNumber(-.125, locale: locale, options: percent, step: .001),
        );
        expect(
          parts.map((part) => part.type),
          containsAll(['minusSign', 'percentSign', 'integer', 'fraction']),
        );
      }
      expect(formatNumberToParts(1, format: (_) => ''), [
        (type: 'literal', value: ''),
      ]);
      expect(
        formatNumberToParts(
          double.nan,
          format: (_) => fail('unexpected callback'),
        ),
        isEmpty,
      );
    },
  );

  test(
    'compact notation follows locale magnitudes and keeps the compact part',
    () {
      const short = NumberInputFormat(
        compactDisplay: NumberCompactDisplay.short,
      );
      const long = NumberInputFormat(compactDisplay: NumberCompactDisplay.long);
      for (final (locale, amount, magnitude) in [
        ('en-US', '1.2M', 'M'),
        ('de-DE', '1,2 Mio.', 'Mio.'),
        ('ja-JP', '123万', '万'),
        ('zh-CN', '123万', '万'),
        ('ar-EG', '١٫٢ مليون', 'مليون'),
        ('hi-IN', '12 लाख', 'लाख'),
      ]) {
        final label = formatNumber(1234567, locale: locale, options: short);
        final parts = formatNumberToParts(
          1234567,
          locale: locale,
          options: short,
        );
        expect(label, amount, reason: locale);
        expect(parts.singleWhere((p) => p.type == 'compact').value, magnitude);
        expect(parts.map((p) => p.value).join(), label);
      }
      expect(
        formatNumber(-1234567, locale: 'en', options: long),
        '-1.2 million',
      );
      expect(
        formatNumberRange(-1234567, -9800000, locale: 'en', options: short),
        '-1.2M – -9.8M',
      );
      expect(
        formatNumber(
          1234567,
          locale: 'en',
          options: const NumberInputFormat(
            compactDisplay: NumberCompactDisplay.short,
            maximumFractionDigits: 2,
          ),
        ),
        '1.23M',
      );
      expect(formatNumber(1234567, locale: 'en'), '1,234,567');
      final editor = NumberInputController(
        initial: 1200,
        locale: 'en',
        formatOptions: short,
      );
      expect(editor.text, '1.2K');
      expect(editor.formValue, '1200');
      expect(
        SliderController(
          step: .1,
        ).formatValue(1200, locale: 'en', formatOptions: short),
        '1.2K',
      );
    },
  );

  test('unit labels, compound units and word-only plurals round trip', () {
    const speed = NumberInputFormat(
      style: NumberInputStyle.unit,
      unit: 'kilometer-per-hour',
    );
    for (final (locale, label) in [
      ('en-US', '88 km/h'),
      ('de-DE', '88 km/h'),
      ('ja-JP', '88 km/h'),
      ('zh-CN', '88 km/h'),
      ('ar-EG', '٨٨ كم/س'),
      ('hi-IN', '88 कि॰मी॰/घं॰'),
    ]) {
      expect(formatNumber(88, locale: locale, options: speed), label);
      expect(
        formatNumberToParts(
          88,
          locale: locale,
          options: speed,
        ).map((p) => p.value).join(),
        label,
      );
      expect(parseNumber(label, locale: locale, options: speed), 88);
    }
    const days = NumberInputFormat(
      style: NumberInputStyle.unit,
      unit: 'day',
      unitDisplay: NumberUnitDisplay.long,
    );
    final editor = NumberInputController(
      locale: 'ar_EG',
      initial: -2,
      formatOptions: days,
    );
    expect(editor.text, contains('-يومان'));
    expect(formatNumberToParts(-2, locale: 'ar_EG', options: days), [
      (type: 'unit', value: 'يومان'),
    ]);
    expect(editor.acceptsDraft(editor.text), isTrue);
    expect(editor.parse(editor.text), -2);
    expect(editor.parse('يوم'), 1);
    expect(editor.formValue, '-2');
    expect(parseNumber('12 km/h', locale: 'en', options: speed), 12);
    expect(parseNumber('12 unknown', locale: 'en', options: speed), isNull);
    expect(
      formatNumber(
        2,
        locale: 'en',
        options: const NumberInputFormat(
          style: NumberInputStyle.unit,
          unit: 'gram-per-hour',
          unitDisplay: NumberUnitDisplay.long,
        ),
      ),
      '2 grams per hour',
    );
    expect(
      () => formatNumber(
        1,
        options: const NumberInputFormat(
          style: NumberInputStyle.unit,
          unit: 'meter-per-hour-per-mile',
        ),
      ),
      throwsArgumentError,
    );
  });

  test(
    'unit ranges select a range plural and can show digits absent in single labels',
    () {
      const days = NumberInputFormat(
        style: NumberInputStyle.unit,
        unit: 'day',
        unitDisplay: NumberUnitDisplay.long,
      );
      expect(
        formatNumberRange(1, 2, locale: 'ar-EG', options: days),
        '١–٢ يوم',
      );
      expect(formatNumberRange(1, 1, locale: 'ar-EG', options: days), 'يوم');
      expect(
        formatNumberRange(0, 1, locale: 'en-US', options: days),
        '0–1 days',
      );
      expect(formatNumberRange(0, 1, locale: 'fr', options: days), '0–1 jour');
      expect(formatNumberRange(-1, 2, locale: 'ja', options: days), '-1 ～ 2 日');
      expect(
        formatNumberRange(
          .256,
          .5,
          locale: 'hi-IN',
          options: const NumberInputFormat(
            style: NumberInputStyle.unit,
            unit: 'hour',
            unitDisplay: NumberUnitDisplay.long,
          ),
        ),
        '0.256–0.5 घंटा',
      );
      const compact = NumberInputFormat(
        compactDisplay: NumberCompactDisplay.short,
      );
      expect(
        formatNumberRange(1234567, 9800000, locale: 'de', options: compact),
        '1,2–9,8 Mio.',
      );
      expect(
        formatNumberRange(1234567, 9800000, locale: 'en', options: compact),
        '1.2M – 9.8M',
      );
    },
  );

  test('logarithmic and custom scales round trip and clamp positions', () {
    expect(
      fractionOf(10, min: 1, max: 100, scale: NumberScale.log),
      closeTo(.5, 1e-12),
    );
    expect(
      valueAt(.5, min: 1, max: 100, scale: NumberScale.log),
      closeTo(10, 1e-12),
    );
    final squared = NumberScale(to: (v) => v * v, from: math.sqrt);
    expect(fractionOf(2, min: 0, max: 4, scale: squared), .25);
    expect(valueAt(.25, min: 0, max: 4, scale: squared), 2);
    expect(valueAt(2, min: 0, max: 4, scale: squared), 4);
    expect(fractionOf(-2, min: 0, max: 4, scale: squared), 0);
    expect(fractionOf(5, min: 5, max: 5), 0);
    expect(valueAt(.8, min: 5, max: 5), 5);
    expect(fractionOf(double.nan, min: 0, max: 1), 0);
  });

  test(
    'key intent respects the axis, direction, IME and modifier precedence',
    () {
      const range = NumberRange(min: 1, max: 10, step: 2, smallStep: .25);
      expect(stepFromKey('End')!.apply(1, range), 9);
      expect(stepFromKey('PageDown', alt: true)!.apply(9, range), 1);
      expect(stepFromKey('ArrowRight', rtl: true)!.apply(5, range), 3);
      expect(
        stepFromKey('ArrowRight', rtl: true, vertical: true)!.apply(5, range),
        7,
      );
      expect(stepFromKey('ArrowUp', alt: true)!.apply(5, range), 5.25);
      expect(
        stepFromKey('ArrowUp', alt: true, shift: true)!.apply(5, range),
        9,
      );
      expect(stepFromKey('ArrowLeft', arrows: NumberArrows.vertical), isNull);
      expect(stepFromKey('ArrowDown', arrows: NumberArrows.horizontal), isNull);
      expect(stepFromKey('Home', composing: true), isNull);
      expect(stepFromKey('Enter'), isNull);
    },
  );
}
