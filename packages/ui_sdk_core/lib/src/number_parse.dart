import 'package:intl/intl.dart';

import 'number_format.dart';
import 'number_precision.dart';

final _formatMarks = RegExp(r'[\u061c\u200e\u200f\u202a-\u202e\u2066-\u2069]');
final _minus = RegExp(r'[\u2212\u2012\u2013\ufe63\uff0d]');
final _plus = RegExp(r'[\ufe62\uff0b]');
final _width = RegExp(r'[\uff10-\uff19\uff0c\uff0e]');
final _spaces = RegExp(r'[\s\u00a0\u202f]');
final _spaceRuns = RegExp(r'(\d?)[\s\u00a0\u202f]+(?=(\d?))');
final _digitRuns = RegExp(r'\p{Nd}+', unicode: true);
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

/// Digits in the last group and in each one before it, 3 and 2 in en-IN.
typedef _GroupSizes = ({int primary, int secondary});

_GroupSizes? _groupSizesOf(Iterable<String> groups) {
  final sizes = [for (final group in groups) group.runes.length];
  return sizes.length > 2
      ? (primary: sizes.last, secondary: sizes[sizes.length - 2])
      : null;
}

final _formatGroupSizes = Expando<_GroupSizes>();

_GroupSizes _formatSizes(NumberFormat format) => _formatGroupSizes[format] ??=
    _groupSizesOf(
      _digitRuns
          .allMatches(
            format.format(1234567890).split(format.symbols.DECIMAL_SEP)[0],
          )
          .map((match) => match[0]!),
    ) ??
    (primary: 3, secondary: 3);

bool _isDigit(int unit) => unit >= 48 && unit <= 57;

/// Whether the separators in [integer] are where the locale writes them. While
/// typing, the last group can still be short, like "1,00" before "1,000".
bool _groupedAsLocale(
  String integer,
  String separator,
  _GroupSizes sizes, {
  required bool lastGroupOpen,
}) {
  final groups = integer.split(separator);
  if (groups.length == 1) return true;
  // Counted from the end: a pattern would retry at every digit before it.
  final first = groups.first;
  var leading = 0;
  while (leading < first.length &&
      _isDigit(first.codeUnitAt(first.length - 1 - leading))) {
    leading++;
  }
  final last = RegExp(r'^\d*').firstMatch(groups.last)![0]!.length;
  return leading >= 1 &&
      leading <= sizes.secondary &&
      groups
          .sublist(1, groups.length - 1)
          .every(
            (group) =>
                group.length == sizes.secondary &&
                !group.contains(RegExp(r'\D')),
          ) &&
      (lastGroupOpen ? last <= sizes.primary : last == sizes.primary);
}

class _OptionSymbols {
  _OptionSymbols(String? locale, NumberInputFormat options) {
    final parts = <NumberFormatPart>[];
    for (final sample in [
      -12345.6,
      12345.6,
      0,
      1,
      2,
      3,
      5,
      11,
      21,
      22,
      1.5,
      .1,
    ]) {
      final tokens = formatNumberToParts(
        sample,
        locale: locale,
        options: options,
      );
      parts.addAll(tokens);
      if (sample > 0 &&
          sample == sample.truncate() &&
          !tokens.any((p) => p.type == 'integer')) {
        final word = _symbols(
          tokens.map((p) => p.value).join(),
        ).replaceAll(_spaces, '');
        words.putIfAbsent(word, () => sample.truncate().toString());
      }
    }
    strip =
        {
            for (final p in parts)
              if (const {
                'currency',
                'percentSign',
                'unit',
                'literal',
                'plusSign',
              }.contains(p.type))
                _symbols(p.value).trim(),
          }.where((s) => s.isNotEmpty).toList()
          ..sort((a, b) => b.length.compareTo(a.length));
    final decimalOptions = NumberInputFormat(
      numberingSystem: options.numberingSystem,
    );
    final separators = formatNumberToParts(
      12345.6,
      locale: locale,
      options: decimalOptions,
    );
    String separator(String type, String fallback) =>
        [
          ...parts,
          ...separators,
        ].where((p) => p.type == type).firstOrNull?.value ??
        fallback;
    // Group sizes can change with the style, like percents in bn.
    groupSizes =
        [options, decimalOptions]
            .map(
              (format) => _groupSizesOf(
                formatNumberToParts(1234567890, locale: locale, options: format)
                    .where((part) => part.type == 'integer')
                    .map((part) => part.value),
              ),
            )
            .nonNulls
            .firstOrNull ??
        (primary: 3, secondary: 3);
    group = separator('group', ',');
    decimal = separator('decimal', '.');
    for (var i = 0; i < 10; i++) {
      digits[formatNumber(i, locale: locale, options: decimalOptions)] = i
          .toString();
    }
  }
  final words = <String, String>{}, digits = <String, String>{};
  late final List<String> strip;
  late final String group, decimal;
  late final _GroupSizes groupSizes;
}

final _optionSymbols = <(String, NumberInputFormat), _OptionSymbols>{};

_OptionSymbols? _readOptions(NumberInputFormat? options, String? locale) {
  if (options == null || options.runtimeType != NumberInputFormat) return null;
  final key = (locale ?? Intl.getCurrentLocale(), options);
  final cached = _optionSymbols[key];
  if (cached != null) return cached;
  final symbols = _OptionSymbols(key.$1, options);
  if (_optionSymbols.length >= 64) {
    _optionSymbols.remove(_optionSymbols.keys.first);
  }
  return _optionSymbols[key] = symbols;
}

String? _normalize(
  String raw,
  NumberFormat format,
  _OptionSymbols? options, {
  required bool partial,
}) {
  final symbols = format.symbols;
  var text = _symbols(raw).trim();
  if (options != null) {
    final key = text.replaceAll(_spaces, '');
    final negative = key.startsWith('-');
    final word = options.words[negative ? key.substring(1) : key];
    if (word != null) return negative ? '-$word' : word;
    text = text.runes.map((r) {
      final c = String.fromCharCode(r);
      return options.digits[c] ?? c;
    }).join();
  }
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
  final literals = {...affixes, ...?options?.strip}.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final literal in literals) {
    text = text.replaceAll(literal, '');
  }
  final group = options?.group ?? symbols.GROUP_SEP,
      decimal = options?.decimal ?? symbols.DECIMAL_SEP;
  if (group == "'" || group == '’') {
    text = text.replaceAll(RegExp("['’]"), group);
  }
  // Only a space between digits can group; others sit around currency signs.
  text = group.isNotEmpty && group.trim().isEmpty
      ? text.replaceAllMapped(
          _spaceRuns,
          (m) => m[1]!.isNotEmpty && m[2]!.isNotEmpty ? m[1]! + group : m[1]!,
        )
      : text.replaceAll(_spaces, '');
  if (group.isNotEmpty) {
    final decimalAt = text.indexOf(decimal);
    if (decimalAt >= 0 &&
        text.indexOf(group, decimalAt + decimal.length) >= 0) {
      return null;
    }
    if (!_groupedAsLocale(
      decimalAt < 0 ? text : text.substring(0, decimalAt),
      group,
      options?.groupSizes ?? _formatSizes(format),
      lastGroupOpen: partial && decimalAt < 0,
    )) {
      return null;
    }
    text = text.replaceAll(group, '');
  }
  text = text.replaceAll(decimal, '.');
  if (RegExp(r'^\d.*-$').hasMatch(text)) {
    text = '-${text.substring(0, text.length - 1)}';
  }
  return accounting ? '-$text' : text;
}

NumberFormat _parseFormatter(String? locale, NumberInputFormat? options) =>
    (options ?? const NumberInputFormat()).createFormatter(
      numberDataLocale(locale ?? Intl.getCurrentLocale()),
    );

/// Reads locale digits, grouping, decimal and sign characters, including those
/// used in the supplied currency, percent or custom affix pattern.
double? parseNumber(
  String text, {
  String? locale,
  NumberFormat? format,
  NumberInputFormat? options,
}) {
  final formatter = format ?? _parseFormatter(locale, options);
  final digits = _normalize(
    text,
    formatter,
    _readOptions(
      options ?? (format == null ? const NumberInputFormat() : null),
      locale ?? formatter.locale,
    ),
    partial: false,
  );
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
  NumberInputFormat? options,
  bool allowNegative = true,
}) {
  final formatter = format ?? _parseFormatter(locale, options);
  final digits = _normalize(
    text,
    formatter,
    _readOptions(
      options ?? (format == null ? const NumberInputFormat() : null),
      locale ?? formatter.locale,
    ),
    partial: true,
  );
  return digits != null &&
      (allowNegative || !digits.startsWith('-')) &&
      _partial.hasMatch(digits);
}

/// The numbers in a `"start/end"` string, or null when any part isn't one.
List<double>? parseRange(String value) {
  final parts = [
    for (final part in value.split('/'))
      part.trim().isEmpty ? null : double.tryParse(part.trim()),
  ];
  return parts.every((n) => n != null && n.isFinite)
      ? parts.cast<double>()
      : null;
}
