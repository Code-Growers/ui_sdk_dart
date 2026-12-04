import 'dart:math' as math;

import 'number_compact_data.dart';
import 'number_currency.dart';
import 'number_format_platform.dart';
import 'number_range_label.dart';
import 'number_units.dart' show numberPluralForm;
import 'numbering_system.dart';

/// Native compact notation, including the currency pattern for each magnitude.
class CompactNumberFormat implements PlatformNumberFormat {
  CompactNumberFormat({
    required this.symbols,
    required this.long,
    required this.percentScale,
    required this.round,
    required this.digitParts,
    this.currency,
    this.currencySymbol,
  });

  final NativeNumberSymbols symbols;
  final bool long;
  final int percentScale;
  final String Function(num, int) round;
  final List<NumberFormatPart> Function(String) digitParts;
  final CurrencyNumberSymbols? currency;
  final String? currencySymbol;

  late final _rows = () {
    final variants = compactNumberingVariants[symbols.system];
    final widths =
        (variants == null
            ? null
            : numberLocaleData(variants, symbols.locale)) ??
        numberLocaleData(compactLocales, symbols.locale) ??
        compactLocales['en']!;
    return compactWidths[currency != null
        ? widths.$3
        : long
        ? widths.$2
        : widths.$1];
  }();

  (int, List<int>) _row(int exponent) => exponent < 3
      ? compactMagnitudes.first
      : compactMagnitudes[_rows[math.min(exponent - 3, _rows.length - 1)]];

  (String, String) _quantity(num value) {
    final exponent =
        int.parse(value.toStringAsExponential().split('e').last) + percentScale;
    var divisor = _row(exponent).$1;
    var digits = round(value, percentScale - divisor);
    var fields = digits.split('.');
    int magnitude() {
      if (fields.first != '0') return fields.first.length - 1;
      final nonzero = fields.length == 1 ? -1 : fields.last.indexOf(_nonzero);
      return nonzero < 0 ? 0 : -1 - nonzero;
    }

    // ICU rescales the already-rounded quantity when a carry changes the
    // divisor, then selects the pattern using the final displayed magnitude.
    if (magnitude() + divisor != exponent && digits.contains(_nonzero)) {
      final next = _row(exponent + 1).$1;
      if (next != divisor) {
        final rounded = num.parse(digits);
        digits = round(value.isNegative ? -rounded : rounded, divisor - next);
        fields = digits.split('.');
        divisor = next;
      }
    }
    final forms = _row(magnitude() + divisor).$2;
    var id = forms.first;
    if (forms.length > 1) {
      final whole = fields.first, tail = fields.length == 1 ? '' : fields.last;
      final exactOne =
          !value.isNegative && whole == '1' && !tail.contains(RegExp('[1-9]'));
      final form = exactOne && forms.length > 6 && forms[6] >= 0
          ? 6
          : numberPluralForm(symbols.locale, whole, tail);
      if (form < forms.length && forms[form] >= 0) id = forms[form];
    }
    return (digits, compactPatterns[id]);
  }

  List<NumberFormatPart> _ordinary(
    num value,
    List<NumberFormatPart> number,
    bool approximate,
  ) {
    final template =
        currency?.template(value, approximate: approximate) ??
        symbols.template(negative: value.isNegative);
    return [
      if (approximate && currency == null)
        (type: 'approximatelySign', value: symbols.range.$2),
      for (final p in template)
        if (p.type == 'integer') ...number else p,
    ];
  }

  late final _minus = symbols
      .template(negative: true)
      .where(
        (p) =>
            p.type == 'minusSign' ||
            p.type == 'literal' && _directionOnly.hasMatch(p.value),
      )
      .toList();

  ({List<NumberFormatPart> parts, bool prefixSpace}) _render(
    num value, {
    bool approximate = false,
  }) {
    if (!value.isFinite)
      return (
        parts: _ordinary(value, [symbols.special(value)], approximate),
        prefixSpace: false,
      );
    final (digits, pattern) = _quantity(value);
    final number = digitParts(digits);
    if (pattern == '{0}')
      return (
        parts: _ordinary(value, number, approximate),
        prefixSpace: currency?.hasAutomaticPrefixSpace(value) ?? false,
      );
    final variants = pattern.split(';');
    final template = value.isNegative || approximate
        ? (variants.length == 1 ? '-${variants.first}' : variants.last)
        : variants.first;
    final result = <NumberFormatPart>[];
    void add(NumberFormatPart p) {
      if (p.type == 'literal' &&
          result.isNotEmpty &&
          result.last.type == 'literal') {
        result.last = (type: 'literal', value: result.last.value + p.value);
      } else {
        result.add(p);
      }
    }

    var prefixSpace = false;
    int start = 0;
    void affix(String raw) => numberAffixParts(raw, 'compact').forEach(add);
    for (final token in _tokens.allMatches(template)) {
      affix(template.substring(start, token.start));
      switch (token[0]) {
        case '{0}':
          number.forEach(add);
        case '¤':
          final symbol = currency!.symbol;
          final before = template.substring(0, token.start).endsWith('{0}');
          final after = template.startsWith('{0}', token.end);
          if (before && _currencySpace(number.last.value, symbol, before: true))
            add((type: 'literal', value: ' '));
          add((type: 'currency', value: symbol));
          if (after &&
              _currencySpace(number.first.value, symbol, before: false)) {
            add((type: 'literal', value: ' '));
            prefixSpace = true;
          }
        case '-':
          if (approximate)
            add((type: 'approximatelySign', value: symbols.range.$2));
          if (!approximate || value.isNegative) _minus.forEach(add);
        default:
          add((type: 'literal', value: token[0]!));
      }
      start = token.end;
    }
    affix(template.substring(start));
    return (parts: result, prefixSpace: prefixSpace);
  }

  @override
  List<NumberFormatPart> parts(num value) => [
    for (final p in _render(value).parts)
      if (p.type == 'currency' && currencySymbol != null)
        (type: p.type, value: currencySymbol!)
      else
        p,
  ];

  @override
  String format(num value) => parts(value).map((p) => p.value).join();

  @override
  List<NumberRangeFormatPart> rangeParts(num start, num end) {
    final first = _render(start), last = _render(end);
    final equal =
        start.isNegative == end.isNegative &&
        first.parts.map((p) => p.value).join() ==
            last.parts.map((p) => p.value).join();
    final raw = equal
        ? [
            for (final p in _render(start, approximate: true).parts)
              numberRangePart(p, 'shared'),
          ]
        : numberRangeParts(
            first.parts,
            last.parts,
            symbols,
            firstCurrencySpace: first.prefixSpace,
            lastCurrencySpace: last.prefixSpace,
          );
    if (currencySymbol == null) return raw;
    return [
      for (final p in raw)
        if (p.type == 'currency')
          (type: p.type, value: currencySymbol!, source: p.source)
        else
          p,
    ];
  }

  @override
  String range(num start, num end) =>
      rangeParts(start, end).map((p) => p.value).join();
}

final _nonzero = RegExp('[1-9]');
final _tokens = RegExp(r'\{0\}|[-¤\u061c\u200e\u200f]');
final _directionOnly = RegExp(r'^[\u061c\u200e\u200f]+$');
final _digit = RegExp(r'^\p{Nd}$', unicode: true);
final _currencyBoundary = RegExp(r'^[^\p{S}\p{Z}]$', unicode: true);
bool _currencySpace(String number, String symbol, {required bool before}) {
  final digit = before ? number.runes.last : number.runes.first;
  final boundary = before ? symbol.runes.first : symbol.runes.last;
  return _digit.hasMatch(String.fromCharCode(digit)) &&
      _currencyBoundary.hasMatch(String.fromCharCode(boundary));
}
