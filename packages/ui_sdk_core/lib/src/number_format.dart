import 'dart:math' as math;

import 'package:intl/intl.dart';

import 'number_precision.dart';
import 'number_range_label.dart';
import 'number_format_platform.dart';
import 'number_units.dart';
import 'number_format_stub.dart'
    if (dart.library.js_interop) 'number_format_web.dart'
    as platform;

export 'number_format_platform.dart'
    show NumberFormatPart, NumberRangeFormatPart;

enum NumberCompactDisplay { short, long }

enum NumberUnitDisplay { short, long, narrow }

enum NumberInputStyle { decimal, percent, currency, unit }

/// Locale-dependent options for numeric controls. Without an explicit maximum,
/// the display includes enough decimal places to show a fine step.
class NumberInputFormat {
  const NumberInputFormat({
    this.style = NumberInputStyle.decimal,
    this.currency,
    this.currencySymbol,
    this.compactDisplay,
    this.unit,
    this.unitDisplay = NumberUnitDisplay.short,
    this.minimumFractionDigits,
    this.maximumFractionDigits,
    this.useGrouping = true,
  });

  final NumberInputStyle style;
  final NumberCompactDisplay? compactDisplay;
  final String? unit;
  final NumberUnitDisplay unitDisplay;
  final String? currency, currencySymbol;
  final int? minimumFractionDigits, maximumFractionDigits;
  final bool useGrouping;

  /// Creates a formatter that the control can adjust to its step precision.
  NumberFormat createFormatter(String locale) {
    final min = minimumFractionDigits, max = maximumFractionDigits;
    if (min != null && (min < 0 || max != null && min > max) ||
        max != null && max < 0) {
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
    if (min != null) format.minimumFractionDigits = min;
    if (max != null) format.maximumFractionDigits = max;
    if (!useGrouping) format.turnOffGrouping();
    return format;
  }
}

// Each formatter stays private because NumberFormat exposes mutable digit limits.
typedef _FormatKey = (
  String,
  NumberInputStyle,
  NumberCompactDisplay?,
  String?,
  NumberUnitDisplay,
  String?,
  String?,
  int?,
  int?,
  bool,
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
  late final PlatformNumberFormat? _display = _displayFormatter(
    _digits,
    _locale,
    _options,
    _step,
  );

  String format(num value) {
    if (_display case final display?) return display.format(value);
    if (value.isFinite || _options.runtimeType != NumberInputFormat)
      return _digits.format(value);
    return formatToParts(value).map((part) => part.value).join();
  }

  List<NumberFormatPart> formatToParts(num value) =>
      _display?.parts(value) ??
      _standardParts(value, _locale, _options, _digits);

  String formatRange(num start, num end) {
    if (start.isNaN || end.isNaN)
      throw ArgumentError('A number range cannot contain NaN.');
    final native = _display?.range(start, end);
    if (native != null) return native;
    return _rangeParts(start, end).map((part) => part.value).join();
  }

  /// Attributes each part of the range to an endpoint or to both endpoints.
  List<NumberRangeFormatPart> formatRangeToParts(num start, num end) {
    if (start.isNaN || end.isNaN)
      throw ArgumentError('A number range cannot contain NaN.');
    return _display?.rangeParts(start, end) ?? _rangeParts(start, end);
  }

  List<NumberRangeFormatPart> _rangeParts(num start, num end) {
    final a = formatToParts(start), b = formatToParts(end);
    if (!const bool.fromEnvironment('dart.library.js_interop') &&
        _options.runtimeType == NumberInputFormat)
      return numberRangeParts(a, b, _locale);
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
  if (start < 0 && end < 0)
    return '${formatter.format(start)} – ${formatter.format(end)}';
  return formatter.formatRange(start, end);
}

PlatformNumberFormat? _displayFormatter(
  NumberFormat formatter,
  String? locale,
  NumberInputFormat options,
  double? step,
) {
  if (options.runtimeType != NumberInputFormat) return null;
  final compact = options.compactDisplay;
  final max = compact == null
      ? formatter.maximumFractionDigits
      : options.maximumFractionDigits ??
            (step == null
                ? null
                : math.max(
                    options.minimumFractionDigits ?? 0,
                    decimalsOf(step) - (formatter.multiplier == 100 ? 2 : 0),
                  ));
  final native = platform.platformFormatter(
    locale == null || locale.isEmpty ? Intl.getCurrentLocale() : locale,
    {
      'style': options.style.name,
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
      if (compact == null || !options.useGrouping)
        'useGrouping': options.useGrouping,
    },
    options.currencySymbol,
  );
  if (native != null) return native;
  final compactFormat = compact == null
      ? null
      : _compactFormatter(compact, formatter, locale, options, max);
  // Browsers supply their own unit data, so only native builds need the CLDR tables.
  if (!const bool.fromEnvironment('dart.library.js_interop') &&
      options.style == NumberInputStyle.unit) {
    final magnitude =
        compactFormat?.parts ??
        (num value) => _standardParts(value, locale, options, formatter);
    if (options.unit == 'percent' &&
        options.unitDisplay != NumberUnitDisplay.long) {
      final percent = NumberFormat.percentPattern(formatter.locale);
      List<NumberFormatPart> template(int value) => [
        for (final part in _standardParts(value, locale, options, percent))
          part.type == 'percentSign' ? (type: 'unit', value: part.value) : part,
      ];
      return _AffixedFormat(magnitude, template(1), template(-1));
    }
    return UnitNumberFormat(
      locale: locale == null || locale.isEmpty
          ? Intl.getCurrentLocale()
          : locale,
      digits: formatter,
      unit: options.unit!,
      width: options.unitDisplay.index,
      numberParts: magnitude,
    );
  }
  return compactFormat;
}

_AffixedFormat _compactFormatter(
  NumberCompactDisplay compact,
  NumberFormat formatter,
  String? locale,
  NumberInputFormat options,
  int? max,
) {
  final digits = compact == NumberCompactDisplay.long
      ? NumberFormat.compactLong(locale: formatter.locale)
      : NumberFormat.compact(locale: formatter.locale);
  digits.minimumSignificantDigits = 2;
  digits.minimumSignificantDigitsStrict = false;
  if (options.minimumFractionDigits case final min?)
    digits.minimumFractionDigits = min;
  if (max != null) digits.maximumFractionDigits = max;
  return _AffixedFormat(
    (value) => value.isFinite
        ? _compactParts(digits.format(value * formatter.multiplier), digits)
        : [_specialPart(value, digits)],
    _standardParts(1, locale, options, formatter),
    _standardParts(-1, locale, options, formatter),
  );
}

class _AffixedFormat implements PlatformNumberFormat {
  _AffixedFormat(this.magnitude, this.positive, this.negative);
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
    final template = value.isNegative ? negative : positive;
    final start = template.indexWhere((p) => p.type == 'integer');
    final end = template.lastIndexWhere(
      (p) => p.type == 'integer' || p.type == 'fraction',
    );
    return [
      ...template.take(start),
      ...magnitude(value.abs()),
      ...template.skip(end + 1),
    ];
  }
}

List<NumberFormatPart> _compactParts(String text, NumberFormat digits) {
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
    parts.addAll(_digitParts(text.substring(first, last + 1), digits));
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
      if (index > literal)
        parts.add((type: 'literal', value: pattern.substring(literal, index)));
      final label = token == currencyMark ? formatter.currencySymbol : token;
      if (label.isNotEmpty)
        parts.add((type: affixTokens[token]!, value: label));
      index += token.length;
      literal = index;
    }
    if (literal < pattern.length)
      parts.add((type: 'literal', value: pattern.substring(literal)));
  }

  final negative = value.isNegative;
  affix(negative ? pattern.negativePrefix : pattern.positivePrefix);
  final prefix = negative ? formatter.negativePrefix : formatter.positivePrefix;
  final suffix = negative ? formatter.negativeSuffix : formatter.positiveSuffix;
  if (value.isFinite) {
    final text = formatter.format(value);
    final body = text.substring(prefix.length, text.length - suffix.length);
    parts.addAll(_digitParts(body, formatter));
  } else {
    parts.add(_specialPart(value, formatter));
  }
  affix(negative ? pattern.negativeSuffix : pattern.positiveSuffix);
  return parts;
}

NumberFormatPart _specialPart(num value, NumberFormat digits) => value.isNaN
    ? (type: 'nan', value: digits.symbols.NAN)
    : (type: 'infinity', value: digits.symbols.INFINITY);

Iterable<NumberFormatPart> _digitParts(
  String body,
  NumberFormat formatter,
) sync* {
  final symbols = formatter.symbols;
  final decimal = body.indexOf(symbols.DECIMAL_SEP);
  final integer = decimal < 0 ? body : body.substring(0, decimal);
  for (final group in integer.split(symbols.GROUP_SEP).indexed) {
    if (group.$1 > 0) yield (type: 'group', value: symbols.GROUP_SEP);
    if (group.$2.isNotEmpty) yield (type: 'integer', value: group.$2);
  }
  if (decimal >= 0) {
    yield (type: 'decimal', value: symbols.DECIMAL_SEP);
    final fraction = body.substring(decimal + symbols.DECIMAL_SEP.length);
    if (fraction.isNotEmpty) yield (type: 'fraction', value: fraction);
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
  final precisionStep = options.maximumFractionDigits == null ? step : null;
  final key = (
    language,
    options.style,
    options.compactDisplay,
    options.unit,
    options.unitDisplay,
    options.currency,
    options.currencySymbol,
    options.minimumFractionDigits,
    options.maximumFractionDigits,
    options.useGrouping,
    precisionStep,
  );
  // A subclass can supply its own formatter independently of these options.
  final cacheable = options.runtimeType == NumberInputFormat;
  var formatter = cacheable ? _formatters[key] : null;
  if (formatter == null) {
    final resolved = Intl.verifiedLocale(
      language,
      NumberFormat.localeExists,
      onFailure: (_) => 'en',
    )!;
    final digits = options.createFormatter(resolved);
    if (precisionStep != null) showStepPrecision(digits, precisionStep);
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
