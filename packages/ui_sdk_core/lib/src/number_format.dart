import 'dart:math' as math;

import 'package:intl/intl.dart';

import 'number_precision.dart';
import 'number_range_label.dart';
import 'number_format_platform.dart';
import 'number_units.dart';
import 'number_format_stub.dart'
    if (dart.library.js_interop) 'number_format_web.dart'
    as platform;

export 'number_format_platform.dart' show NumberFormatPart;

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
  final display = _displayFormatter(formatter, locale, options, step);
  if (display == null) return formatter.format(value);
  final text = display.format(value);
  if (value < 0 &&
      options.style == NumberInputStyle.unit &&
      !display.parts(value).any((part) => part.type == 'integer')) {
    final exemplar = display.parts(-3);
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
  final formatter = _formatter(locale, options, step);
  final native = _displayFormatter(formatter, locale, options, step);
  final bothNegative = start < 0 && end < 0;
  if (!bothNegative) {
    final range = native?.range(start, end);
    if (range != null) return range;
    if (!const bool.fromEnvironment('dart.library.js_interop') &&
        options.runtimeType == NumberInputFormat) {
      final parts =
          native?.parts ??
          (num value) => _standardParts(value, locale, options, formatter);
      return numberRangeLabel(
        parts(start),
        parts(end),
        locale ?? formatter.locale,
      );
    }
  }
  final label = native?.format ?? formatter.format;
  final separator = bothNegative ? ' – ' : '–';
  return '${label(start)}$separator${label(end)}';
}

final _displays = Expando<PlatformNumberFormat>();

PlatformNumberFormat? _displayFormatter(
  NumberFormat formatter,
  String? locale,
  NumberInputFormat options,
  double? step,
) {
  if (options.runtimeType != NumberInputFormat) return null;
  final cached = _displays[formatter];
  if (cached != null) return cached;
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
  if (native != null) return _displays[formatter] = native;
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
      return _displays[formatter] = _AffixedFormat(
        magnitude,
        template(1),
        template(-1),
      );
    }
    return _displays[formatter] = UnitNumberFormat(
      locale: locale == null || locale.isEmpty
          ? Intl.getCurrentLocale()
          : locale,
      digits: formatter,
      unit: options.unit!,
      width: options.unitDisplay.index,
      numberParts: magnitude,
    );
  }
  return _displays[formatter] = compactFormat;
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
    (value) =>
        _compactParts(digits.format(value * formatter.multiplier), digits),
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
  final formatter = _formatter(locale, options, step);
  final native = _displayFormatter(formatter, locale, options, step);
  if (native != null) return native.parts(value);
  return _standardParts(value, locale, options, formatter);
}

List<NumberFormatPart> _standardParts(
  num value,
  String? locale,
  NumberInputFormat options,
  NumberFormat formatter,
) {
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
  parts.addAll(_digitParts(body, formatter));
  affix(negative ? pattern.negativeSuffix : pattern.positiveSuffix);
  return parts;
}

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
    formatter = options.createFormatter(resolved);
    if (precisionStep != null) showStepPrecision(formatter, precisionStep);
    if (cacheable) {
      if (_formatters.length >= 64) _formatters.remove(_formatters.keys.first);
      _formatters[key] = formatter;
    }
  }
  return formatter;
}
