import 'package:intl/intl.dart';

import 'number_format_platform.dart';
import 'number_unit_data.dart';

bool isNumberUnit(String? unit) {
  if (unit == null) return false;
  final parts = unit.split('-per-');
  return parts.length <= 2 && parts.every(unitIds.containsKey);
}

List<int> _widths(String locale) {
  var tag = locale.replaceAll('_', '-').split(RegExp('-[a-zA-Z0-9]-')).first;
  final fields = tag.split('-');
  fields[0] = fields.first.toLowerCase();
  for (var i = 1; i < fields.length; i++) {
    final field = fields[i];
    fields[i] = field.length == 2
        ? field.toUpperCase()
        : field.length == 4
        ? field[0].toUpperCase() + field.substring(1).toLowerCase()
        : field;
  }
  tag = fields.join('-');
  if (tag == 'zh-TW' || tag == 'zh-HK' || tag == 'zh-MO')
    tag = 'zh-Hant-${fields.last}';
  while (!unitLocales.containsKey(tag)) {
    final dash = tag.lastIndexOf('-');
    if (dash < 0) return unitLocales['en']!;
    tag = tag.substring(0, dash);
  }
  return unitLocales[tag]!;
}

class UnitNumberFormat implements PlatformNumberFormat {
  UnitNumberFormat({
    required String locale,
    required this.digits,
    required String unit,
    required int width,
    required this.numberParts,
  }) : row = unitWidths[_widths(locale)[width]],
       units = unitIds.containsKey(unit) ? [unit] : unit.split('-per-');

  final NumberFormat digits;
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
  String? range(num start, num end) => null;

  @override
  List<NumberFormatPart> parts(num value) {
    final number = numberParts(value);
    final ascii = StringBuffer();
    var precision = 0;
    for (final part in number) {
      if (part.type != 'integer' && part.type != 'fraction') continue;
      if (part.type == 'fraction') {
        ascii.write('.');
        precision = part.value.length;
      }
      for (final code in part.value.runes) {
        ascii.writeCharCode(48 + code - digits.localeZero);
      }
    }
    final rounded = num.tryParse(ascii.toString()) ?? value.abs();
    final plural = Intl.pluralLogic(
      rounded,
      locale: digits.locale,
      precision: precision,
      useExplicitNumberCases: false,
      other: 0,
      zero: 1,
      one: 2,
      two: 3,
      few: 4,
      many: 5,
    );
    final pattern = _unitPattern(plural);
    final index = pattern.indexOf('{0}');
    if (index < 0) return [(type: 'unit', value: pattern)];
    return [
      ...numberAffixParts(pattern.substring(0, index), 'unit'),
      ...number,
      ...numberAffixParts(pattern.substring(index + 3), 'unit'),
    ];
  }
}
