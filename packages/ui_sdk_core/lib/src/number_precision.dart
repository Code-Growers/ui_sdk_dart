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

/// The directional and nearest-value rounding modes of Intl.NumberFormat.
enum NumberRoundingMode {
  ceil,
  floor,
  expand,
  trunc,
  halfCeil,
  halfFloor,
  halfExpand,
  halfTrunc,
  halfEven,
}

bool _roundMagnitudeUp(
  String discarded,
  int retainedDigit,
  bool negative,
  NumberRoundingMode mode,
) {
  final first = discarded.codeUnitAt(0);
  switch (mode) {
    case NumberRoundingMode.ceil:
      return !negative && discarded.contains(_nonzeroDigit);
    case NumberRoundingMode.floor:
      return negative && discarded.contains(_nonzeroDigit);
    case NumberRoundingMode.expand:
      return discarded.contains(_nonzeroDigit);
    case NumberRoundingMode.trunc:
      return false;
    case NumberRoundingMode.halfExpand:
      return first >= 0x35;
    default:
      if (first != 0x35) return first > 0x35;
      if (discarded.substring(1).contains(_nonzeroDigit)) return true;
      return switch (mode) {
        NumberRoundingMode.halfEven => retainedDigit.isOdd,
        NumberRoundingMode.halfCeil => !negative,
        NumberRoundingMode.halfFloor => negative,
        _ => false,
      };
  }
}

final _nonzeroDigit = RegExp('[1-9]');

/// Formats an unsigned magnitude from the shortest decimal representation.
/// Applying scaling and rounding directly to decimal digits avoids both
/// binary rounding errors and overflow at Intl's 100-fraction-digit limit.
String fixedNumberMagnitude(
  num value,
  int scale,
  int minimum,
  int maximum, {
  bool stripIfInteger = false,
  NumberRoundingMode roundingMode = NumberRoundingMode.halfExpand,
}) {
  final scientific =
      (value.isNegative ? value.toString().substring(1) : value.toString())
          .split('e');
  final mantissa = scientific.first;
  final point = mantissa.indexOf('.');
  final digits = mantissa.replaceAll('.', '');
  final decimal =
      (point < 0 ? digits.length : point) +
      scale +
      (scientific.length == 1 ? 0 : int.parse(scientific[1]));
  var integer = decimal <= 0
      ? '0'
      : digits.padRight(decimal, '0').substring(0, decimal);
  var fraction = decimal < 0
      ? '0' * -decimal + digits
      : decimal < digits.length
      ? digits.substring(decimal)
      : '';
  if (fraction.length > maximum) {
    final roundUp = _roundMagnitudeUp(
      fraction.substring(maximum),
      maximum == 0
          ? integer.codeUnitAt(integer.length - 1)
          : fraction.codeUnitAt(maximum - 1),
      value.isNegative,
      roundingMode,
    );
    fraction = fraction.substring(0, maximum);
    if (roundUp) {
      final rounded = (BigInt.parse(integer + fraction) + BigInt.one)
          .toString()
          .padLeft(maximum + 1, '0');
      final at = rounded.length - maximum;
      integer = rounded.substring(0, at);
      fraction = rounded.substring(at);
    }
  }
  integer = integer.replaceFirst(RegExp(r'^0+(?=[0-9])'), '');
  fraction = fraction.replaceFirst(RegExp(r'0+$'), '');
  if (fraction.isNotEmpty || !stripIfInteger)
    fraction = fraction.padRight(minimum, '0');
  return fraction.isEmpty ? integer : '$integer.$fraction';
}
