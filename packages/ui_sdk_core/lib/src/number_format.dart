import 'package:intl/intl.dart';

import 'number_precision.dart';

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
  return formatter.format(value);
}
