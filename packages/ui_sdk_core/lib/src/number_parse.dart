import 'package:intl/intl.dart';

final _formatMarks = RegExp(r'[\u061c\u200e\u200f\u202a-\u202e\u2066-\u2069]');
final _minus = RegExp(r'[\u2212\u2012\u2013\ufe63\uff0d]');
final _plus = RegExp(r'[\ufe62\uff0b]');
final _width = RegExp(r'[\uff10-\uff19\uff0c\uff0e]');
final _spaces = RegExp(r'[\s\u00a0\u202f]');
final _complete = RegExp(r'^[+-]?(?:\d+(?:\.\d*)?|\.\d+)$');
final _partial = RegExp(r'^[+-]?\d*(?:\.\d*)?$');

String _symbols(String text) => text
    .replaceAll(_formatMarks, '')
    .replaceAll(_minus, '-')
    .replaceAll(_plus, '+')
    .replaceAllMapped(
      _width,
      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xfee0),
    );

String? _normalize(String raw, NumberFormat format, {required bool partial}) {
  final symbols = format.symbols;
  var text = _symbols(raw).trim();
  final accounting = text.startsWith('(');
  if (accounting) {
    if (text.endsWith(')')) {
      text = text.substring(1, text.length - 1);
    } else if (partial) {
      text = text.substring(1);
    } else {
      return null;
    }
  }
  final zero = symbols.ZERO_DIGIT.runes.first;
  if (zero != 48) {
    text = String.fromCharCodes(
      text.runes.map((r) => r >= zero && r < zero + 10 ? r - zero + 48 : r),
    );
  }
  // Remove affix text but retain the sign on negative prefixes and suffixes.
  final affixes = {
    for (final affix in [
      format.positivePrefix,
      format.positiveSuffix,
      format.negativePrefix,
      format.negativeSuffix,
    ])
      _symbols(affix).replaceAll(RegExp(r'[+()\-]'), '').trim(),
    if (format.multiplier == 100) _symbols(symbols.PERCENT),
  }..remove('');
  final literals = affixes.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final literal in literals) {
    text = text.replaceAll(literal, '');
  }
  final group = symbols.GROUP_SEP, decimal = symbols.DECIMAL_SEP;
  if (group == "'" || group == '’')
    text = text.replaceAll(RegExp("['’]"), group);
  final decimalAt = text.indexOf(decimal);
  if (group.isNotEmpty && group.trim().isNotEmpty) {
    if (decimalAt >= 0 && text.indexOf(group, decimalAt + decimal.length) >= 0)
      return null;
    text = text.replaceAll(group, '');
  }
  text = text.replaceAll(_spaces, '').replaceAll(decimal, '.');
  if (RegExp(r'^\d.*-$').hasMatch(text))
    text = '-${text.substring(0, text.length - 1)}';
  return accounting ? '-$text' : text;
}

/// Reads locale digits, grouping, decimal and sign characters, including those
/// used in the supplied currency, percent or custom affix pattern.
double? parseNumber(String text, {String? locale, NumberFormat? format}) {
  final formatter = format ?? NumberFormat.decimalPattern(locale);
  final digits = _normalize(text, formatter, partial: false);
  if (digits == null || !_complete.hasMatch(digits)) return null;
  final value = switch (formatter.multiplier) {
    100 => double.tryParse('${digits}e-2'),
    1000 => double.tryParse('${digits}e-3'),
    _ => double.tryParse(digits),
  };
  return value != null && value.isFinite ? value : null;
}

/// Whether an editor can accept this text while a number is still being typed.
bool isPartialNumber(
  String text, {
  String? locale,
  NumberFormat? format,
  bool allowNegative = true,
}) {
  final digits = _normalize(
    text,
    format ?? NumberFormat.decimalPattern(locale),
    partial: true,
  );
  return digits != null &&
      (allowNegative || !digits.startsWith('-')) &&
      _partial.hasMatch(digits);
}
