import 'number_format_platform.dart';
import 'numbering_system_data.dart';

/// Digits, signs, separators and grouping for a locale's Unicode nu key.
class NativeNumberSymbols {
  NativeNumberSymbols._(this._profile, this.system, this.locale)
    : _digits = numberingDigits[system]!.runes.toList();

  static final _cache = <(String, String?), NativeNumberSymbols>{};
  static NativeNumberSymbols of(String locale, [String? option]) =>
      _cache[(locale, option)] ??= _resolve(locale, option);

  static NativeNumberSymbols _resolve(String locale, String? option) {
    final (fallback, common, variants) =
        numberLocaleData(numberingLocales, locale) ?? numberingLocales['en']!;
    final language = numberLanguageTag(locale).split('-').first;
    final requested = numberingDigits.containsKey(option)
        ? option
        : numberingLanguages.contains(language)
        ? _system(locale)
        : null;
    final system = numberingDigits.containsKey(requested)
        ? requested!
        : fallback;
    if (_cache.length >= 64) _cache.remove(_cache.keys.first);
    return NativeNumberSymbols._(
      numberingVariants[variants][system] ?? common,
      system,
      numberLocaleData(numberingLocaleOverrides, locale) ??
          (numberingLanguages.contains(language)
              ? numberLanguageTag(locale)
              : 'en'),
    );
  }

  static String? _system(String locale) {
    final parts = locale.toLowerCase().replaceAll('_', '-').split('-');
    final unicode = parts.indexOf('u');
    if (unicode < 0 || parts.take(unicode).contains('x')) return null;
    for (var i = unicode + 1; i < parts.length && parts[i].length > 1; i++) {
      if (parts[i] != 'nu') continue;
      final types = parts.skip(i + 1).takeWhile((s) => s.length > 2);
      return types.join('-');
    }
    return null;
  }

  final String system;
  final String locale;
  final int _profile;
  final List<int> _digits;
  late final _data = numberingProfiles[_profile];
  ({String group, String decimal, (int, int, int) groups}) digitsFor({
    required bool percent,
    String? currency,
  }) {
    if (currency != null) {
      final locales = currencyDigitLocales[currency.toUpperCase()];
      final overrides = locales == null
          ? null
          : numberLocaleData(locales, locale);
      final id = overrides?[system] ?? overrides?['*'];
      if (id != null) return currencyDigitProfiles[id];
      return (
        group: _data.currencyGroup,
        decimal: _data.currencyDecimal,
        groups: _data.currencyGroups,
      );
    }
    return (
      group: _data.group,
      decimal: _data.decimal,
      groups: percent ? _data.percentGroups : _data.decimalGroups,
    );
  }

  (String, String) get range => _data.range;

  String localize(String digits, int zero) =>
      String.fromCharCodes(digits.runes.map((r) => _digits[r - zero]));

  String ascii(String digits) =>
      String.fromCharCodes(digits.runes.map((r) => 48 + _digits.indexOf(r)));

  NumberFormatPart special(num value) {
    final (type, text) = value.isNaN ? _data.nan : _data.infinity;
    return (type: type, value: text);
  }

  List<NumberFormatPart> template({
    required bool negative,
    bool percent = false,
  }) {
    final index = percent
        ? (negative ? _data.percentNegative : _data.percentPositive)
        : (negative ? _data.negative : _data.positive);
    return numberingTemplates[index];
  }
}
