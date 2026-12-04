import 'package:intl/intl.dart';

import 'number_precision.dart';
import 'number_format_platform.dart';
import 'number_format_stub.dart'
    if (dart.library.js_interop) 'number_format_web.dart'
    as platform;

export 'number_format_platform.dart' show NumberFormatPart;

enum NumberInputStyle { decimal, percent, currency }

/// Locale-dependent options for numeric controls. Without an explicit maximum,
/// the display includes enough decimal places to show a fine step.
class NumberInputFormat {
  const NumberInputFormat({
    this.style = NumberInputStyle.decimal,
    this.currency,
    this.currencySymbol,
    this.minimumFractionDigits,
    this.maximumFractionDigits,
    this.useGrouping = true,
  });

  final NumberInputStyle style;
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
    final format = switch (style) {
      NumberInputStyle.decimal => NumberFormat.decimalPattern(locale),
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
  String?,
  String?,
  int?,
  int?,
  bool,
  double?,
);

final _formatters = <_FormatKey, NumberFormat>{};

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
  final formatter = _formatter(locale, options, step);
  return _platformFormatter(formatter, locale, options)?.format(value) ??
      formatter.format(value);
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
  final formatter = _formatter(locale, options, step);
  final native = _platformFormatter(formatter, locale, options);
  final bothNegative = start < 0 && end < 0;
  if (!bothNegative) {
    final range = native?.range(start, end);
    if (range != null) return range;
  }
  final label = native?.format ?? formatter.format;
  final separator = bothNegative ? ' – ' : '–';
  return '${label(start)}$separator${label(end)}';
}

PlatformNumberFormat? _platformFormatter(
  NumberFormat formatter,
  String? locale,
  NumberInputFormat options,
) => options.runtimeType == NumberInputFormat
    ? platform.platformFormatter(
        formatter,
        locale == null || locale.isEmpty ? Intl.getCurrentLocale() : locale,
        options.style.name,
        options.useGrouping,
        options.currencySymbol,
      )
    : null;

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
  final formatter = _formatter(locale, options, step);
  final native = _platformFormatter(formatter, locale, options);
  if (native != null) return native.parts(value);
  final text = formatter.format(value);
  if (options.runtimeType != NumberInputFormat) {
    return [(type: 'literal', value: text)];
  }
  // Mark the currency position in the affixes even when its symbol is a digit
  // or matches the locale's minus sign.
  const currencyMark = '\uFFFC';
  final pattern = options.style == NumberInputStyle.currency
      ? _formatter(
          locale,
          NumberInputFormat(
            style: options.style,
            currency: options.currency,
            currencySymbol: currencyMark,
          ),
          null,
        )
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
  final body = text.substring(prefix.length, text.length - suffix.length);
  final decimal = body.indexOf(symbols.DECIMAL_SEP);
  final integer = decimal < 0 ? body : body.substring(0, decimal);
  for (final group in integer.split(symbols.GROUP_SEP).indexed) {
    if (group.$1 > 0) parts.add((type: 'group', value: symbols.GROUP_SEP));
    if (group.$2.isNotEmpty) parts.add((type: 'integer', value: group.$2));
  }
  if (decimal >= 0) {
    parts.add((type: 'decimal', value: symbols.DECIMAL_SEP));
    final fraction = body.substring(decimal + symbols.DECIMAL_SEP.length);
    if (fraction.isNotEmpty) parts.add((type: 'fraction', value: fraction));
  }
  affix(negative ? pattern.negativeSuffix : pattern.positiveSuffix);
  return parts;
}

final _directionMarks = RegExp(r'[\u061c\u200e\u200f]');

NumberFormat _formatter(
  String? locale,
  NumberInputFormat options,
  double? step,
) {
  final language = locale == null || locale.isEmpty
      ? Intl.getCurrentLocale()
      : locale;
  final precisionStep = options.maximumFractionDigits == null ? step : null;
  final key = (
    language,
    options.style,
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
    formatter = options.createFormatter(resolved);
    if (precisionStep != null) showStepPrecision(formatter, precisionStep);
    if (cacheable) {
      if (_formatters.length >= 64) _formatters.remove(_formatters.keys.first);
      _formatters[key] = formatter;
    }
  }
  return formatter;
}
