import 'package:intl/intl.dart';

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
  }) : row =
           unitWidths[(numberLocaleData(unitLocales, locale) ??
               unitLocales['en']!)[width]],
       units = unitIds.containsKey(unit) ? [unit] : unit.split('-per-');

  final String locale;
  final NativeNumberSymbols symbols;
  final List<NumberFormatPart> Function(num) numberParts;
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
    return [
      for (final part in numberAffixParts(pattern.substring(0, index), 'unit'))
        numberRangePart(part, 'shared'),
      ...numberRangeParts(first, last, symbols),
      for (final part in numberAffixParts(pattern.substring(index + 3), 'unit'))
        numberRangePart(part, 'shared'),
    ];
  }

  int _plural(List<NumberFormatPart> number, num value) {
    if (!value.isFinite) return 0;
    final integer = StringBuffer(), fraction = StringBuffer();
    var compact = false;
    for (final part in number) {
      if (part.type == 'compact') compact = true;
      if (part.type != 'integer' && part.type != 'fraction') continue;
      final buffer = part.type == 'integer' ? integer : fraction;
      buffer.write(symbols.ascii(part.value));
    }
    final tail = fraction.toString();
    final whole = integer.isEmpty ? '1' : integer.toString();
    // In a compact label, the omitted power of ten is CLDR operand e.
    final exponent = compact
        ? (NumberFormat.numberOfIntegerDigits(value.abs()) -
                  whole.replaceFirst(RegExp(r'^0+(?=[0-9])'), '').length)
              .clamp(0, 309)
        : 0;
    return numberCardinalForm(
      numberLocaleData(numberCardinalRules, locale),
      _operand(whole),
      tail.length,
      _operand(tail),
      _operand(tail.replaceFirst(RegExp(r'0+$'), '')),
      exponent,
    );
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

// CLDR only compares these operands to small integers, or takes a modulus
// of at most one million. Keep the low digits exact on every Dart platform.
int _operand(String digits) {
  final significant = digits.replaceFirst(RegExp(r'^0+'), '');
  if (significant.length > 12)
    return 1000000 + int.parse(significant.substring(significant.length - 6));
  return significant.isEmpty ? 0 : int.parse(significant);
}
