import 'dart:math' as math;

import 'package:intl/intl.dart';

import 'number_format_platform.dart' show numberLanguageTag;

/// Resolves Dart intl's data for a language while retaining the complete
/// locale separately for formatters that can apply its Unicode extensions.
String numberDataLocale(String language) => Intl.verifiedLocale(
  numberLanguageTag(language),
  NumberFormat.localeExists,
  onFailure: (_) => 'en',
)!;

/// The fractional precision of the shortest decimal representation, including
/// exponents. Whole numbers have zero fractional digits.
int decimalsOf(double value) {
  if (!value.isFinite || value == value.truncateToDouble()) return 0;
  final parts = value.toString().split('e');
  final decimal = parts.first.indexOf('.');
  final digits = decimal < 0 ? 0 : parts.first.length - decimal - 1;
  return math.max(0, digits - (parts.length == 1 ? 0 : int.parse(parts.last)));
}

/// Extends a renderer-owned formatter just enough to display its finest step.
/// Keeps locale defaults where they already show sufficient precision.
void showStepPrecision(NumberFormat format, double step) {
  final scaledDigits =
      decimalsOf(step) -
      (format.multiplier == 100
          ? 2
          : format.multiplier == 1000
          ? 3
          : 0);
  if (scaledDigits > format.maximumFractionDigits)
    format.maximumFractionDigits = scaledDigits;
}
