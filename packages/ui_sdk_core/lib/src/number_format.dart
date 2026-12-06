import 'dart:math' as math;

import 'package:intl/intl.dart';

import 'number_precision.dart';
import 'number_currency.dart';
import 'number_compact.dart';
import 'numbering_system.dart';
import 'number_range_label.dart';
import 'number_range_data.dart' show numberGroupSizes;
import 'number_format_platform.dart';
import 'number_units.dart';
import 'number_format_stub.dart'
    if (dart.library.js_interop) 'number_format_web.dart'
    as platform;

export 'number_precision.dart' show NumberRoundingMode, NumberRoundingPriority;
export 'number_format_platform.dart'
    show NumberFormatPart, NumberRangeFormatPart;

enum NumberCompactDisplay { short, long }

/// Digit grouping modes from Intl.NumberFormat. The default for compact
/// notation is min2, while standard notation uses the locale's convention.
enum NumberGrouping { auto, always, min2, never }

enum NumberTrailingZeroDisplay { auto, stripIfInteger }

enum NumberUnitDisplay { short, long, narrow }

enum NumberInputStyle { decimal, percent, currency, unit }

/// Locale-dependent options for numeric controls. Without an explicit maximum,
/// the display includes enough decimal places to show a fine step.
class NumberInputFormat {
  const NumberInputFormat({
    this.style = NumberInputStyle.decimal,
    this.currency,
    this.currencySymbol,
    this.numberingSystem,
    this.compactDisplay,
    this.unit,
    this.unitDisplay = NumberUnitDisplay.short,
    this.minimumIntegerDigits = 1,
    this.roundingIncrement = 1,
    this.minimumSignificantDigits,
    this.maximumSignificantDigits,
    this.roundingPriority = NumberRoundingPriority.auto,
    this.roundingMode = NumberRoundingMode.halfExpand,
    this.trailingZeroDisplay = NumberTrailingZeroDisplay.auto,
    this.minimumFractionDigits,
    this.maximumFractionDigits,
    bool? useGrouping,
    NumberGrouping? grouping,
  }) : grouping =
           grouping ??
           (useGrouping == false
               ? NumberGrouping.never
               : useGrouping == true
               ? NumberGrouping.always
               : compactDisplay == null
               ? NumberGrouping.auto
               : NumberGrouping.min2);

  final NumberInputStyle style;
  final NumberCompactDisplay? compactDisplay;
  final String? unit;
  final NumberUnitDisplay unitDisplay;
  final String? currency, currencySymbol;

  /// Unicode numbering system identifier, such as latn, arab or hanidec.
  final String? numberingSystem;
  final int minimumIntegerDigits;

  /// Increment in units of the least significant displayed fraction digit.
  /// For example, 5 with two fraction digits rounds to multiples of 0.05.
  final int roundingIncrement;
  final int? minimumSignificantDigits, maximumSignificantDigits;
  final NumberRoundingPriority roundingPriority;
  bool get _hasSignificantDigits =>
      minimumSignificantDigits != null || maximumSignificantDigits != null;
  bool get _significantOnly =>
      _hasSignificantDigits && roundingPriority == NumberRoundingPriority.auto;
  final NumberRoundingMode roundingMode;
  final NumberTrailingZeroDisplay trailingZeroDisplay;
  final int? minimumFractionDigits, maximumFractionDigits;
  final NumberGrouping grouping;
  bool get useGrouping => grouping != NumberGrouping.never;

  /// Creates a formatter that the control can adjust to its step precision.
  NumberFormat createFormatter(String locale) {
    if (numberingSystem case final system?) {
      if (!_unicodeType.hasMatch(system)) {
        throw ArgumentError.value(
          system,
          'numberingSystem',
          'Expected a Unicode locale type.',
        );
      }
    }
    RangeError.checkValueInInterval(
      minimumIntegerDigits,
      1,
      21,
      'minimumIntegerDigits',
    );
    final min = _significantOnly ? null : minimumFractionDigits,
        max = _significantOnly ? null : maximumFractionDigits;
    RangeError.checkValueInInterval(
      minimumSignificantDigits ?? 1,
      1,
      21,
      'minimumSignificantDigits',
    );
    RangeError.checkValueInInterval(
      maximumSignificantDigits ?? 21,
      minimumSignificantDigits ?? 1,
      21,
      'maximumSignificantDigits',
    );
    if (roundingIncrement != 1 &&
        (_hasSignificantDigits ||
            roundingPriority != NumberRoundingPriority.auto)) {
      throw ArgumentError(
        'Rounding increments require fraction digit rounding.',
      );
    }
    if (min != null && (min < 0 || min > 100 || max != null && min > max) ||
        max != null && (max < 0 || max > 100)) {
      throw ArgumentError('Invalid fraction digit range.');
    }
    if (style == NumberInputStyle.currency &&
        (currency == null || !RegExp(r'^[A-Za-z]{3}$').hasMatch(currency!))) {
      throw ArgumentError.value(
        currency,
        'currency',
        'Expected a three-letter currency code.',
      );
    }
    if (style == NumberInputStyle.unit && !isNumberUnit(unit)) {
      throw ArgumentError.value(
        unit,
        'unit',
        'Expected a supported measurement unit.',
      );
    }
    final format = switch (style) {
      NumberInputStyle.decimal ||
      NumberInputStyle.unit => NumberFormat.decimalPattern(locale),
      NumberInputStyle.percent => NumberFormat.percentPattern(locale),
      NumberInputStyle.currency =>
        currencySymbol == null
            ? NumberFormat.simpleCurrency(
                locale: locale,
                name: currency!.toUpperCase(),
              )
            : NumberFormat.currency(
                locale: locale,
                name: currency!.toUpperCase(),
                symbol: currencySymbol,
              ),
    };
    if (!_roundingIncrements.contains(roundingIncrement)) {
      throw ArgumentError.value(roundingIncrement, 'roundingIncrement');
    }
    if (compactDisplay != null && !_significantOnly) {
      final defaultCompact =
          min == null &&
          max == null &&
          roundingPriority == NumberRoundingPriority.auto;
      if (roundingIncrement != 1 && defaultCompact) {
        throw ArgumentError(
          'Compact rounding increments require fraction digits.',
        );
      }
      format.minimumFractionDigits = 0;
      format.maximumFractionDigits =
          defaultCompact || style == NumberInputStyle.percent ? 0 : 3;
    }
    format.minimumIntegerDigits = minimumIntegerDigits;
    if (min != null) format.minimumFractionDigits = min;
    if (max != null) format.maximumFractionDigits = max;
    if (_significantOnly) {
      format.minimumSignificantDigits = minimumSignificantDigits ?? 1;
      format.maximumSignificantDigits = maximumSignificantDigits ?? 21;
    }
    _checkIncrementPrecision(format);
    if (!useGrouping) format.turnOffGrouping();
    return format;
  }

  void _checkIncrementPrecision(NumberFormat format) {
    if (roundingIncrement != 1 &&
        format.minimumFractionDigits != format.maximumFractionDigits) {
      throw ArgumentError(
        'Rounding increments require equal minimum and maximum fraction digits.',
      );
    }
  }
}

const _roundingIncrements = {
  1,
  2,
  5,
  10,
  20,
  25,
  50,
  100,
  200,
  250,
  500,
  1000,
  2000,
  2500,
  5000,
};

final _unicodeType = RegExp(r'^[a-zA-Z0-9]{3,8}(?:-[a-zA-Z0-9]{3,8})*$');

// Each formatter stays private because NumberFormat exposes mutable digit limits.
typedef _FormatKey = (
  String,
  NumberInputStyle,
  NumberCompactDisplay?,
  String?,
  NumberUnitDisplay,
  String?,
  String?,
  String?,
  int,
  int,
  int?,
  int?,
  NumberRoundingPriority,
  NumberRoundingMode,
  NumberTrailingZeroDisplay,
  int?,
  int?,
  NumberGrouping,
  double?,
);

final _formatters = <_FormatKey, LocaleNumberFormatter>{};

/// A reusable locale formatter for custom numeric components. The raw methods
/// follow Intl, including word-only quantities and shared signs in ranges.
final class LocaleNumberFormatter {
  LocaleNumberFormatter._(
    this._digits,
    this._locale,
    this._options,
    this._step,
  );

  final NumberFormat _digits;
  final String _locale;
  final NumberInputFormat _options;
  final double? _step;
  bool get _binaryIncrement =>
      !const bool.fromEnvironment('dart.library.js_interop') &&
      _options.roundingIncrement != 1 &&
      _options.roundingIncrement != 5;

  late final PlatformNumberFormat? _rangeDisplay = _binaryIncrement
      ? _displayFormatter(_digits, _locale, _options, _step)
      : _display;
  late final PlatformNumberFormat? _display = _displayFormatter(
    _digits,
    _locale,
    _options,
    _step,
    binaryIncrement: _binaryIncrement,
  );

  late final bool _usesDigitGrouping = () {
    final rules = _digitLayout(_locale, _options);
    return rules.minimum <= 1 &&
        rules == _digitLayout(_digits.locale, _options);
  }();

  String format(num value) {
    if (_display case final display?) return display.format(value);
    if (_options.runtimeType != NumberInputFormat ||
        value.isFinite &&
            _usesDigitGrouping &&
            _options.trailingZeroDisplay == NumberTrailingZeroDisplay.auto) {
      return _digits.format(value);
    }
    return formatToParts(value).map((part) => part.value).join();
  }

  List<NumberFormatPart> formatToParts(num value) =>
      _display?.parts(value) ??
      _standardParts(value, _locale, _options, _digits);

  String formatRange(num start, num end) {
    if (start.isNaN || end.isNaN) {
      throw ArgumentError('A number range cannot contain NaN.');
    }
    final native = _rangeDisplay?.range(start, end);
    if (native != null) return native;
    return _rangeParts(start, end).map((part) => part.value).join();
  }

  /// Attributes each part of the range to an endpoint or to both endpoints.
  List<NumberRangeFormatPart> formatRangeToParts(num start, num end) {
    if (start.isNaN || end.isNaN) {
      throw ArgumentError('A number range cannot contain NaN.');
    }
    return _rangeDisplay?.rangeParts(start, end) ?? _rangeParts(start, end);
  }

  List<NumberRangeFormatPart> _rangeParts(num start, num end) {
    final display = _rangeDisplay;
    final a = display?.parts(start) ?? formatToParts(start),
        b = display?.parts(end) ?? formatToParts(end);
    if (!const bool.fromEnvironment('dart.library.js_interop') &&
        _options.runtimeType == NumberInputFormat) {
      return numberRangeParts(
        a,
        b,
        NativeNumberSymbols.of(_locale, _options.numberingSystem),
      );
    }
    return [
      for (final part in a) numberRangePart(part, 'startRange'),
      (type: 'literal', value: '–', source: 'shared'),
      for (final part in b) numberRangePart(part, 'endRange'),
    ];
  }
}

/// Formats a finite value using the requested options or a custom callback.
/// A step increases display precision unless the caller supplied a maximum.
String formatNumber(
  num? value, {
  String? locale,
  NumberInputFormat options = const NumberInputFormat(),
  String Function(num)? format,
  double? step,
}) {
  if (value == null || !value.isFinite) return '';
  if (format != null) return format(value);
  final formatter = numberFormatter(
    locale: locale,
    options: options,
    step: step,
  );
  final text = formatter.format(value);
  if (value < 0 &&
      options.style == NumberInputStyle.unit &&
      !formatter.formatToParts(value).any((part) => part.type == 'integer')) {
    final exemplar = formatter.formatToParts(-3);
    final sign = exemplar.indexWhere((part) => part.type == 'minusSign');
    return exemplar.take(sign + 1).map((part) => part.value).join() + text;
  }
  return text;
}

/// Formats two endpoints in the locale's range pattern when available.
/// A custom formatter or two negative endpoints retain both complete labels.
/// Without a platform range formatter, joins the two localized values with a dash.
String formatNumberRange(
  num start,
  num end, {
  String? locale,
  NumberInputFormat options = const NumberInputFormat(),
  String Function(num)? format,
  double? step,
}) {
  if (!start.isFinite || !end.isFinite) return '';
  if (format != null) return '${format(start)} – ${format(end)}';
  final formatter = numberFormatter(
    locale: locale,
    options: options,
    step: step,
  );
  if (start < 0 && end < 0) {
    return '${formatter.format(start)} – ${formatter.format(end)}';
  }
  return formatter.formatRange(start, end);
}

PlatformNumberFormat? _displayFormatter(
  NumberFormat formatter,
  String? locale,
  NumberInputFormat options,
  double? step, {
  bool binaryIncrement = false,
}) {
  if (options.runtimeType != NumberInputFormat) return null;
  final compact = options.compactDisplay;
  final implicitCompact =
      compact != null &&
      step == null &&
      options.roundingPriority == NumberRoundingPriority.auto &&
      options.minimumFractionDigits == null &&
      options.maximumFractionDigits == null;
  final max = implicitCompact ? null : formatter.maximumFractionDigits;
  final native = platform.platformFormatter(
    locale == null || locale.isEmpty ? Intl.getCurrentLocale() : locale,
    {
      'style': options.style.name,
      'minimumIntegerDigits': options.minimumIntegerDigits,
      'roundingIncrement': options.roundingIncrement,
      'roundingPriority': options.roundingPriority.name,
      if (options.minimumSignificantDigits != null)
        'minimumSignificantDigits': options.minimumSignificantDigits!,
      if (options.maximumSignificantDigits != null)
        'maximumSignificantDigits': options.maximumSignificantDigits!,
      'roundingMode': options.roundingMode.name,
      'trailingZeroDisplay': options.trailingZeroDisplay.name,
      if (options.numberingSystem != null)
        'numberingSystem': options.numberingSystem!,
      if (options.style == NumberInputStyle.unit) ...{
        'unit': options.unit!,
        'unitDisplay': options.unitDisplay.name,
      },
      if (options.style == NumberInputStyle.currency)
        'currency': formatter.currencyName!,
      if (compact != null) 'notation': 'compact',
      if (compact != null) 'compactDisplay': compact.name,
      if (compact == null || options.minimumFractionDigits != null)
        'minimumFractionDigits':
            options.minimumFractionDigits ?? formatter.minimumFractionDigits,
      if (max != null) 'maximumFractionDigits': max,
      'useGrouping': options.grouping == NumberGrouping.never
          ? false
          : options.grouping.name,
    },
    options.currencySymbol,
  );
  if (native != null) return native;
  final language = locale ?? formatter.locale;
  final symbols = const bool.fromEnvironment('dart.library.js_interop')
      ? null
      : NativeNumberSymbols.of(language, options.numberingSystem);
  if (symbols == null) {
    return compact == null
        ? null
        : _compactFormatter(compact, formatter, locale, options, max);
  }

  final grouping = _digitLayout(language, options, symbols);
  final percent = options.style == NumberInputStyle.percent;
  final currency = options.style == NumberInputStyle.currency
      ? CurrencyNumberSymbols(
          language,
          symbols.system,
          options.currency!.toUpperCase(),
        )
      : null;
  final minimum = compact == null
      ? formatter.minimumFractionDigits
      : options.minimumFractionDigits ?? 0;
  String round(num value, int scale) {
    final strip =
        options.trailingZeroDisplay == NumberTrailingZeroDisplay.stripIfInteger;
    if (options._hasSignificantDigits ||
        options.roundingPriority != NumberRoundingPriority.auto) {
      return significantNumberMagnitude(
        value,
        scale,
        minSignificant: options.minimumSignificantDigits ?? 1,
        maxSignificant: options.maximumSignificantDigits ?? 21,
        minFraction: minimum,
        maxFraction: max ?? formatter.maximumFractionDigits,
        priority: options.roundingPriority,
        mode: options.roundingMode,
        stripIfInteger: strip,
      );
    }
    var maximum = max;
    if (maximum == null) {
      // Compact notation defaults to two significant digits or all integer digits.
      final exponent = int.parse(value.toStringAsExponential().split('e').last);
      maximum = math.max(0, 1 - exponent - scale);
    }
    return fixedNumberMagnitude(
      value,
      scale,
      minimum,
      maximum,
      roundingMode: options.roundingMode,
      roundingIncrement: options.roundingIncrement,
      binaryIncrement: binaryIncrement,
      stripIfInteger: strip,
    );
  }

  final compactFormat = compact == null
      ? null
      : CompactNumberFormat(
          symbols: symbols,
          long: compact == NumberCompactDisplay.long,
          percentScale: percent ? 2 : 0,
          currency: currency,
          currencySymbol: options.currencySymbol,
          round: round,
          digitParts: (digits) =>
              _digitParts(digits, null, grouping, symbols).toList(),
        );
  List<NumberFormatPart> magnitude(num value) {
    if (!value.isFinite) return [symbols.special(value)];
    final digits = round(value, percent ? 2 : 0);
    return _digitParts(digits, null, grouping, symbols).toList();
  }

  if (currency != null) {
    if (compactFormat != null) return compactFormat;
    return _CurrencyFormat(
      symbols,
      options.currencySymbol,
      magnitude,
      currency,
    );
  }
  final signed =
      compactFormat ??
      _AffixedFormat(
        magnitude,
        symbols.template(negative: false, percent: percent),
        symbols.template(negative: true, percent: percent),
      );
  if (options.style != NumberInputStyle.unit && !(percent && compact != null)) {
    return signed;
  }
  if (compact == null &&
      options.unit == 'percent' &&
      options.unitDisplay != NumberUnitDisplay.long) {
    List<NumberFormatPart> template(bool negative) => [
      for (final part in symbols.template(negative: negative, percent: true))
        part.type == 'percentSign' ? (type: 'unit', value: part.value) : part,
    ];
    return _AffixedFormat(magnitude, template(false), template(true));
  }
  return UnitNumberFormat(
    locale: symbols.locale,
    symbols: symbols,
    unit: percent ? 'percent' : options.unit!,
    width: percent ? NumberUnitDisplay.short.index : options.unitDisplay.index,
    numberParts: signed.parts,
    numberRange: compactFormat?.rangeParts,
    compactUnitMagnitude: compact == null
        ? null
        : (value) => round(value, percent ? 2 : 0),
  );
}

_AffixedFormat _compactFormatter(
  NumberCompactDisplay compact,
  NumberFormat formatter,
  String? locale,
  NumberInputFormat options,
  int? max,
) {
  // ICU uses the locale’s compact currency patterns for either display width.
  final long =
      compact == NumberCompactDisplay.long &&
      options.style != NumberInputStyle.currency;
  NumberFormat newCompact() => long
      ? NumberFormat.compactLong(locale: formatter.locale)
      : NumberFormat.compact(locale: formatter.locale);
  final digits = newCompact();
  digits.minimumSignificantDigits = 2;
  digits.minimumSignificantDigitsStrict = false;
  if (options.minimumFractionDigits case final min?) {
    digits.minimumFractionDigits = min;
  }
  if (max != null) digits.maximumFractionDigits = max;
  final layout = _digitLayout(locale ?? formatter.locale, options);
  return _AffixedFormat(
    (value) => value.isFinite
        ? _compactParts(
            digits.format(value.abs() * formatter.multiplier),
            digits,
            layout,
          )
        : [_specialPart(value, digits)],
    _standardParts(1, locale, options, formatter),
    _standardParts(-1, locale, options, formatter),
  );
}

class _AffixedFormat implements PlatformNumberFormat {
  _AffixedFormat(
    this.magnitude,
    this.positive,
    this.negative, {
    this.specialTemplate,
  });
  final List<NumberFormatPart> Function(num)? specialTemplate;
  final List<NumberFormatPart> Function(num) magnitude;
  final List<NumberFormatPart> positive, negative;

  @override
  String format(num value) => parts(value).map((part) => part.value).join();

  @override
  String? range(num start, num end) => null;

  @override
  List<NumberRangeFormatPart>? rangeParts(num start, num end) => null;

  @override
  List<NumberFormatPart> parts(num value) {
    final template = !value.isFinite && specialTemplate != null
        ? specialTemplate!(value)
        : value.isNegative
        ? negative
        : positive;
    return partsWithTemplate(value, template);
  }

  List<NumberFormatPart> partsWithTemplate(
    num value,
    List<NumberFormatPart> template,
  ) {
    final start = template.indexWhere((p) => p.type == 'integer');
    final end = template.lastIndexWhere(
      (p) => p.type == 'integer' || p.type == 'fraction',
    );
    return [
      ...template.take(start),
      ...magnitude(value),
      ...template.skip(end + 1),
    ];
  }
}

// A caller's currency symbol replaces each currency part after the locale
// decides whether a range repeats the original symbol or shares it.
class _CurrencyFormat extends _AffixedFormat {
  _CurrencyFormat(
    this.symbols,
    this.symbol,
    List<NumberFormatPart> Function(num) magnitude,
    this.currency,
  ) : super(
        magnitude,
        currency.template(1),
        currency.template(-1),
        specialTemplate: currency.template,
      );
  final CurrencyNumberSymbols currency;
  final NativeNumberSymbols symbols;
  final String? symbol;

  @override
  List<NumberFormatPart> parts(num value) {
    final raw = super.parts(value);
    if (symbol == null) return raw;
    return [
      for (final part in raw)
        part.type == 'currency' ? (type: part.type, value: symbol!) : part,
    ];
  }

  @override
  List<NumberRangeFormatPart> rangeParts(num start, num end) {
    final a = super.parts(start), b = super.parts(end);
    final same =
        start.isNegative == end.isNegative &&
        a.map((p) => p.value).join() == b.map((p) => p.value).join();
    final raw = same
        ? [
            for (final p in partsWithTemplate(
              start,
              currency.template(start, approximate: true),
            ))
              numberRangePart(p, 'shared'),
          ]
        : numberRangeParts(
            a,
            b,
            symbols,
            firstCurrencySpace: currency.hasAutomaticPrefixSpace(start),
            lastCurrencySpace: currency.hasAutomaticPrefixSpace(end),
          );
    if (symbol == null) return raw;
    return [
      for (final part in raw)
        part.type == 'currency'
            ? (type: part.type, value: symbol!, source: part.source)
            : part,
    ];
  }

  @override
  String range(num start, num end) =>
      rangeParts(start, end).map((part) => part.value).join();
}

List<NumberFormatPart> _compactParts(
  String text,
  NumberFormat digits,
  _DigitLayout grouping,
) {
  final parts = <NumberFormatPart>[];
  // Dart intl numbers use a contiguous block of ten BMP digits.
  final zero = digits.localeZero;
  var first = -1, last = -1;
  for (var i = 0; i < text.length; i++) {
    final code = text.codeUnitAt(i);
    if (code < zero || code > zero + 9) continue;
    if (first < 0) first = i;
    last = i;
  }
  if (first < 0) {
    parts.addAll(numberAffixParts(text, 'compact'));
  } else {
    parts.addAll(numberAffixParts(text.substring(0, first), 'compact'));
    parts.addAll(
      _digitParts(text.substring(first, last + 1), digits, grouping),
    );
    parts.addAll(numberAffixParts(text.substring(last + 1), 'compact'));
  }
  return parts;
}

/// Splits the number's displayed text into digits, separators, signs and units.
/// A custom label is a single literal, including when that label is empty.
List<NumberFormatPart> formatNumberToParts(
  num? value, {
  String? locale,
  NumberInputFormat options = const NumberInputFormat(),
  String Function(num)? format,
  double? step,
}) {
  if (value == null || !value.isFinite) return [];
  if (format != null) return [(type: 'literal', value: format(value))];
  return numberFormatter(
    locale: locale,
    options: options,
    step: step,
  ).formatToParts(value);
}

List<NumberFormatPart> _standardParts(
  num value,
  String? locale,
  NumberInputFormat options,
  NumberFormat formatter,
) {
  if (options.runtimeType != NumberInputFormat) {
    return [(type: 'literal', value: formatter.format(value))];
  }
  // Mark the currency position in the affixes even when its symbol is a digit
  // or matches the locale's minus sign.
  const currencyMark = '\uFFFC';
  final pattern = options.style == NumberInputStyle.currency
      ? numberFormatter(
          locale: locale,
          options: NumberInputFormat(
            style: options.style,
            currency: options.currency,
            currencySymbol: currencyMark,
          ),
        )._digits
      : formatter;
  final parts = <NumberFormatPart>[];
  final symbols = formatter.symbols;
  final affixTokens = {
    currencyMark: 'currency',
    '-': 'minusSign',
    '+': 'plusSign',
    symbols.MINUS_SIGN.replaceAll(_directionMarks, ''): 'minusSign',
    symbols.PLUS_SIGN.replaceAll(_directionMarks, ''): 'plusSign',
    symbols.PERCENT.replaceAll(_directionMarks, ''): 'percentSign',
  }..remove('');
  void affix(String pattern) {
    var literal = 0, index = 0;
    while (index < pattern.length) {
      final token = affixTokens.keys
          .where((key) => pattern.startsWith(key, index))
          .firstOrNull;
      if (token == null) {
        index++;
        continue;
      }
      if (index > literal) {
        parts.add((type: 'literal', value: pattern.substring(literal, index)));
      }
      final label = token == currencyMark ? formatter.currencySymbol : token;
      if (label.isNotEmpty) {
        parts.add((type: affixTokens[token]!, value: label));
      }
      index += token.length;
      literal = index;
    }
    if (literal < pattern.length) {
      parts.add((type: 'literal', value: pattern.substring(literal)));
    }
  }

  final negative = value.isNegative;
  affix(negative ? pattern.negativePrefix : pattern.positivePrefix);
  final prefix = negative ? formatter.negativePrefix : formatter.positivePrefix;
  final suffix = negative ? formatter.negativeSuffix : formatter.positiveSuffix;
  if (value.isFinite) {
    final text = formatter.format(value);
    final body = text.substring(prefix.length, text.length - suffix.length);
    parts.addAll(
      _digitParts(
        body,
        formatter,
        _digitLayout(locale ?? formatter.locale, options),
      ),
    );
  } else {
    parts.add(_specialPart(value, formatter));
  }
  affix(negative ? pattern.negativeSuffix : pattern.positiveSuffix);
  return parts;
}

NumberFormatPart _specialPart(num value, NumberFormat digits) => value.isNaN
    ? (type: 'nan', value: digits.symbols.NAN)
    : (type: 'infinity', value: digits.symbols.INFINITY);

typedef _DigitLayout = ({
  int minimum,
  int primary,
  int secondary,
  int integerWidth,
  String? group,
  String? decimal,
  bool stripIfInteger,
});

_DigitLayout _digitLayout(
  String locale,
  NumberInputFormat options, [
  NativeNumberSymbols? symbols,
]) {
  final digits = symbols?.digitsFor(
    percent:
        options.compactDisplay == null &&
        options.style == NumberInputStyle.percent,
    currency: options.style == NumberInputStyle.currency
        ? options.currency
        : null,
  );
  final (minimum, primary, secondary) =
      digits?.groups ?? numberLocaleData(numberGroupSizes, locale) ?? (1, 3, 3);
  return (
    minimum: switch (options.grouping) {
      NumberGrouping.auto =>
        options.compactDisplay == null ? minimum : math.max(2, minimum),
      NumberGrouping.min2 => math.max(2, minimum),
      NumberGrouping.always => 1,
      NumberGrouping.never => 0,
    },
    integerWidth: options.minimumIntegerDigits,
    group: digits?.group,
    decimal: digits?.decimal,
    stripIfInteger:
        options.trailingZeroDisplay == NumberTrailingZeroDisplay.stripIfInteger,
    primary: primary,
    secondary: secondary,
  );
}

Iterable<NumberFormatPart> _digitParts(
  String body,
  NumberFormat? formatter,
  _DigitLayout grouping, [
  NativeNumberSymbols? target,
]) sync* {
  final zero = formatter?.localeZero ?? 48;
  final sourceDecimal = formatter?.symbols.DECIMAL_SEP ?? '.';
  final sourceGroup = formatter?.symbols.GROUP_SEP ?? ',';
  String localize(String digits) => target?.localize(digits, zero) ?? digits;
  final decimal = body.indexOf(sourceDecimal);
  final integer = (decimal < 0 ? body : body.substring(0, decimal))
      .replaceAll(sourceGroup, '')
      .padLeft(grouping.integerWidth, String.fromCharCode(zero));
  final leading = integer.length - grouping.primary;
  if (grouping.minimum == 0 || leading < grouping.minimum) {
    if (integer.isNotEmpty) yield (type: 'integer', value: localize(integer));
  } else {
    var start = 0;
    for (
      var end = (leading - 1) % grouping.secondary + 1;
      end <= leading;
      end += grouping.secondary
    ) {
      yield (type: 'integer', value: localize(integer.substring(start, end)));
      yield (type: 'group', value: grouping.group ?? sourceGroup);
      start = end;
    }
    yield (type: 'integer', value: localize(integer.substring(start)));
  }
  if (decimal >= 0) {
    final fraction = body.substring(decimal + sourceDecimal.length);
    if (grouping.stripIfInteger && fraction.codeUnits.every((c) => c == zero)) {
      return;
    }
    yield (type: 'decimal', value: grouping.decimal ?? sourceDecimal);
    if (fraction.isNotEmpty) {
      yield (type: 'fraction', value: localize(fraction));
    }
  }
}

final _directionMarks = RegExp(r'[\u061c\u200e\u200f]');

/// Retrieves a formatter shared by equivalent locale, options and step values.
/// Subclasses that supply a custom formatter are constructed per request.
LocaleNumberFormatter numberFormatter({
  String? locale,
  NumberInputFormat options = const NumberInputFormat(),
  double? step,
}) {
  final language = locale == null || locale.isEmpty
      ? Intl.getCurrentLocale()
      : locale;
  final precisionStep =
      options.maximumFractionDigits == null &&
          options.maximumSignificantDigits == null &&
          !options._significantOnly
      ? step
      : null;
  final key = (
    language,
    options.style,
    options.compactDisplay,
    options.unit,
    options.unitDisplay,
    options.currency,
    options.currencySymbol,
    options.numberingSystem,
    options.minimumIntegerDigits,
    options.roundingIncrement,
    options.minimumSignificantDigits,
    options.maximumSignificantDigits,
    options.roundingPriority,
    options.roundingMode,
    options.trailingZeroDisplay,
    options.minimumFractionDigits,
    options.maximumFractionDigits,
    options.grouping,
    precisionStep,
  );
  // A subclass can supply its own formatter independently of these options.
  final cacheable = options.runtimeType == NumberInputFormat;
  var formatter = cacheable ? _formatters[key] : null;
  if (formatter == null) {
    final digits = options.createFormatter(numberDataLocale(language));
    if (precisionStep != null) {
      showStepPrecision(digits, precisionStep);
      options._checkIncrementPrecision(digits);
    }
    formatter = LocaleNumberFormatter._(
      digits,
      language,
      options,
      precisionStep,
    );
    if (cacheable) {
      if (_formatters.length >= 64) _formatters.remove(_formatters.keys.first);
      _formatters[key] = formatter;
    }
  }
  return formatter;
}
