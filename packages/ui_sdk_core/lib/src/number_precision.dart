import 'dart:math' as math;
import 'dart:typed_data';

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
  if (scaledDigits > format.maximumFractionDigits) {
    format.maximumFractionDigits = scaledDigits;
  }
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

enum NumberRoundingPriority { auto, morePrecision, lessPrecision }

/// Decimal exponent of an unsigned, ungrouped magnitude, or zero for zero.
int decimalMagnitude(String digits) {
  final point = digits.indexOf('.');
  final first = digits.indexOf(_nonzeroDigit);
  if (first < 0) return 0;
  if (point < 0) return digits.length - 1 - first;
  return first < point ? point - 1 - first : point - first;
}

String significantNumberMagnitude(
  num value,
  int scale, {
  required int minSignificant,
  required int maxSignificant,
  required int minFraction,
  required int maxFraction,
  required NumberRoundingPriority priority,
  required NumberRoundingMode mode,
  required bool stripIfInteger,
}) {
  final before = value == 0
      ? 0
      : int.parse(value.toStringAsExponential().split('e').last) + scale;
  final significantPlace = before - maxSignificant + 1;
  final fractionPlace = -maxFraction;
  final place = switch (priority) {
    NumberRoundingPriority.auto => significantPlace,
    NumberRoundingPriority.morePrecision => math.min(
      significantPlace,
      fractionPlace,
    ),
    NumberRoundingPriority.lessPrecision => math.max(
      significantPlace,
      fractionPlace,
    ),
  };
  final integerPlaces = math.max(0, place);
  var digits = fixedNumberMagnitude(
    value,
    scale - integerPlaces,
    0,
    math.max(0, -place),
    roundingMode: mode,
  );
  if (integerPlaces > 0 && digits != '0') digits += '0' * integerPlaces;
  final after = decimalMagnitude(digits);
  // A carry breaks a tie between the two rounding positions for the
  // purpose of choosing the minimum displayed precision.
  final sigWinsTie =
      significantPlace < fractionPlace ||
      significantPlace == fractionPlace && (before == after || digits == '0');
  final useSignificant = switch (priority) {
    NumberRoundingPriority.auto => true,
    NumberRoundingPriority.morePrecision => sigWinsTie,
    NumberRoundingPriority.lessPrecision => !sigWinsTie,
  };
  final minimum = useSignificant ? minSignificant - after - 1 : minFraction;
  if (minimum <= 0) return digits;
  final point = digits.indexOf('.');
  if (point < 0) return stripIfInteger ? digits : '$digits.${'0' * minimum}';
  return digits.padRight(point + 1 + minimum, '0');
}

bool _roundUp(NumberRoundingMode mode, bool negative, bool odd, int halfway) =>
    switch (mode) {
      NumberRoundingMode.ceil => !negative,
      NumberRoundingMode.floor => negative,
      NumberRoundingMode.expand => true,
      NumberRoundingMode.trunc => false,
      NumberRoundingMode.halfCeil => halfway > 0 || halfway == 0 && !negative,
      NumberRoundingMode.halfFloor => halfway > 0 || halfway == 0 && negative,
      NumberRoundingMode.halfExpand => halfway >= 0,
      NumberRoundingMode.halfTrunc => halfway > 0,
      NumberRoundingMode.halfEven => halfway > 0 || halfway == 0 && odd,
    };

final _nonzeroDigit = RegExp('[1-9]');

// ICU's general increment operation consumes the initial binary64 quantity.
// Range endpoints and increments of 1 or 5 use the exact decimal input.
String _incrementMagnitude(num value) {
  var n = value.toDouble().abs();
  final bits = ByteData(8)..setFloat64(0, n);
  final exponent = ((bits.getUint32(0) >> 20) & 0x7ff) - 1023;
  if (exponent == -1023 || exponent <= 52 && n == n.truncateToDouble()) {
    return value.abs().toString();
  }
  final places = ((52 - exponent) / 3.321928094887362).truncate();
  var remaining = places.abs();
  while (remaining >= 22) {
    n = places >= 0 ? n * 1e22 : n / 1e22;
    remaining -= 22;
  }
  final power = math.pow(10.0, remaining).toDouble();
  n = places >= 0 ? n * power : n / power;
  return '${(n + .5).floor()}e${-places}';
}

/// Formats an unsigned magnitude from the shortest decimal representation.
/// Applying scaling and rounding directly to decimal digits avoids both
/// binary rounding errors and overflow at Intl's 100-fraction-digit limit.
String fixedNumberMagnitude(
  num value,
  int scale,
  int minimum,
  int maximum, {
  bool stripIfInteger = false,
  bool binaryIncrement = false,
  int roundingIncrement = 1,
  NumberRoundingMode roundingMode = NumberRoundingMode.halfExpand,
}) {
  final scientific =
      (binaryIncrement
              ? _incrementMagnitude(value)
              : value.isNegative
              ? value.toString().substring(1)
              : value.toString())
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
  BigInt? rounded;
  if (roundingIncrement != 1) {
    final precision = math.max(maximum, fraction.length);
    final units = BigInt.parse(integer + fraction.padRight(precision, '0'));
    final increment = BigInt.from(roundingIncrement);
    final divisor = increment * BigInt.from(10).pow(precision - maximum);
    final lower = units ~/ divisor;
    final remainder = units.remainder(divisor);
    final up =
        remainder != BigInt.zero &&
        _roundUp(
          roundingMode,
          value.isNegative,
          lower.isOdd,
          (remainder << 1).compareTo(divisor),
        );
    rounded = (up ? lower + BigInt.one : lower) * increment;
  } else if (fraction.length > maximum) {
    final discarded = fraction.substring(maximum);
    fraction = fraction.substring(0, maximum);
    final last = fraction.isEmpty ? integer : fraction;
    final first = discarded.codeUnitAt(0);
    final halfway =
        first == 0x35 && discarded.substring(1).contains(_nonzeroDigit)
        ? 1
        : first - 0x35;
    if (discarded.contains(_nonzeroDigit) &&
        _roundUp(
          roundingMode,
          value.isNegative,
          last.codeUnitAt(last.length - 1).isOdd,
          halfway,
        )) {
      rounded = BigInt.parse(integer + fraction) + BigInt.one;
    }
  }
  if (rounded != null) {
    final digits = rounded.toString().padLeft(maximum + 1, '0');
    final at = digits.length - maximum;
    integer = digits.substring(0, at);
    fraction = digits.substring(at);
  }
  integer = integer.replaceFirst(RegExp(r'^0+(?=[0-9])'), '');
  fraction = fraction.replaceFirst(RegExp(r'0+$'), '');
  if (fraction.isNotEmpty || !stripIfInteger) {
    fraction = fraction.padRight(minimum, '0');
  }
  return fraction.isEmpty ? integer : '$integer.$fraction';
}
