import 'number_format_platform.dart';
import 'numbering_system.dart';
import 'number_unit_data.dart';
import 'number_range_data.dart';
import 'number_range_label.dart';

bool isNumberUnit(String? unit) {
  if (unit == null) return false;
  final parts = unit.split('-per-');
  return parts.length <= 2 && parts.every(unitIds.containsKey);
}

class UnitNumberFormat implements PlatformNumberFormat {
  UnitNumberFormat({
    required this.locale,
    required this.symbols,
    required String unit,
    required int width,
    required this.numberParts,
    this.numberRange,
    this.compactUnitMagnitude,
  }) : row =
           unitWidths[(numberLocaleData(unitLocales, locale) ??
               unitLocales['en']!)[width]],
       units = unitIds.containsKey(unit) ? [unit] : unit.split('-per-');

  final String locale;
  final NativeNumberSymbols symbols;
  final List<NumberFormatPart> Function(num) numberParts;
  final String Function(num)? compactUnitMagnitude;
  final List<NumberRangeFormatPart> Function(num, num)? numberRange;
  final List<int> row;
  final List<String> units;

  List<int> _forms(String id) => unitForms[row[unitIds[id]!]];
  String _pattern(List<int> forms, int plural) =>
      unitPatterns[forms.length > plural && forms[plural] >= 0
          ? forms[plural]
          : forms.first];

  String _unitPattern(int plural) {
    final first = _pattern(_forms(units.first), plural);
    if (units.length == 1) return first;
    final denominator = _forms(units.last);
    if (denominator.length > 6) {
      return unitPatterns[denominator[6]].replaceAll('{0}', first);
    }
    final name = _pattern(denominator, 2).replaceAll('{0}', '').trim();
    return unitPatterns[row.last]
        .replaceAll('{0}', first)
        .replaceAll('{1}', name);
  }

  @override
  String format(num value) => parts(value).map((part) => part.value).join();

  @override
  String range(num start, num end) =>
      rangeParts(start, end).map((part) => part.value).join();

  @override
  List<NumberRangeFormatPart> rangeParts(num start, num end) {
    final first = numberParts(start), last = numberParts(end);
    final from = _plural(first, start), to = _plural(last, end);
    final same =
        first.map((p) => p.value).join() == last.map((p) => p.value).join();
    final ranges = numberLocaleData(numberRangePlurals, locale);
    final plural = same ? from : ranges?[from * 6 + to] ?? 0;
    final pattern = _unitPattern(plural);
    final index = pattern.indexOf('{0}');
    if (index < 0) return [(type: 'unit', value: pattern, source: 'shared')];
    final range =
        numberRange?.call(start, end) ?? numberRangeParts(first, last, symbols);
    // ICU adds a shared unit between the shared numeric prefix and the first
    // endpoint. Equal endpoints keep the scalar unit placement.
    final split = same
        ? 0
        : range.takeWhile((p) => p.source == 'shared').length;
    return [
      ...range.take(split),
      for (final part in numberAffixParts(pattern.substring(0, index), 'unit'))
        numberRangePart(part, 'shared'),
      ...range.skip(split),
      for (final part in numberAffixParts(pattern.substring(index + 3), 'unit'))
        numberRangePart(part, 'shared'),
    ];
  }

  int _plural(List<NumberFormatPart> number, num value) {
    if (!value.isFinite) return 0;
    String whole, tail;
    if (compactUnitMagnitude case final magnitude?) {
      // The unit name agrees with the full quantity before compact scaling.
      final digits = magnitude(value).split('.');
      whole = digits.first;
      tail = digits.length == 1 ? '' : digits.last;
    } else {
      final integer = StringBuffer(), fraction = StringBuffer();
      for (final part in number) {
        if (part.type != 'integer' && part.type != 'fraction') continue;
        final buffer = part.type == 'integer' ? integer : fraction;
        buffer.write(symbols.ascii(part.value));
      }
      whole = integer.toString();
      tail = fraction.toString();
    }
    return numberPluralForm(locale, whole, tail);
  }

  @override
  List<NumberFormatPart> parts(num value) {
    final number = numberParts(value);
    final pattern = _unitPattern(_plural(number, value));
    final index = pattern.indexOf('{0}');
    if (index < 0) return [(type: 'unit', value: pattern)];
    return [
      ...numberAffixParts(pattern.substring(0, index), 'unit'),
      ...number,
      ...numberAffixParts(pattern.substring(index + 3), 'unit'),
    ];
  }
}

int numberPluralForm(String locale, String whole, String tail) {
  return numberCardinalForm(
    numberLocaleData(numberCardinalRules, locale),
    double.parse(tail.isEmpty ? whole : '$whole.$tail'),
    double.parse(
      whole.length > 18 ? whole.substring(whole.length - 18) : whole,
    ),
    tail.length,
    _fractionOperand(tail),
    _fractionOperand(tail, trim: true),
    0,
  );
}

// ICU reads at most 18 integer positions and accumulates fraction digits until
// their unsigned value exceeds 10^18. Plural predicates use double operands.
final _fractionLimit = BigInt.from(10).pow(18);

double _fractionOperand(String digits, {bool trim = false}) {
  if (trim) digits = digits.replaceFirst(RegExp(r'0+$'), '');
  if (digits.isEmpty) return 0;
  if (digits.length <= 18) return double.parse(digits);
  var value = BigInt.zero;
  for (final digit in digits.codeUnits) {
    if (value > _fractionLimit) break;
    value = value * BigInt.from(10) + BigInt.from(digit - 48);
  }
  if (trim && value != BigInt.zero) {
    final ten = BigInt.from(10);
    while (value % ten == BigInt.zero) {
      value = value ~/ ten;
    }
  }
  return value.toDouble();
}
