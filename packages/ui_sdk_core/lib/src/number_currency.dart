import 'number_currency_data.dart';
import 'number_format_platform.dart';

/// Currency labels and their surrounding sign, spacing and direction marks.
class CurrencyNumberSymbols {
  CurrencyNumberSymbols(String locale, String system, String code) {
    final (common, variants) =
        numberLocaleData(currencyLocales, locale) ?? currencyLocales['en']!;
    final id = currencyVariants[variants][system] ?? common;
    final (labels, layouts, fallback) = currencyConfigurations[id];
    symbol = localizedCurrencies[labels][code] ?? code;
    patterns =
        currencyStyles[currencyLayoutOverrides[layouts][code] ?? fallback];
  }

  late final String symbol;
  late final List<int> patterns;

  // Currency spacing is conditional on the adjacent character being a digit.
  // ICU excludes that inserted space when it records a range's prefix length.
  bool hasAutomaticPrefixSpace(num value) {
    if (!value.isFinite) return false;
    String prefix(int index) => currencyTemplates[patterns[index]]
        .takeWhile((p) => p.type != 'integer')
        .map((p) => p.value)
        .join();
    final index = value.isNegative ? 1 : 0;
    return prefix(index) == '${prefix(index + 2)} ';
  }

  List<NumberFormatPart> template(num value, {bool approximate = false}) {
    final index = value.isNaN
        ? 4
        : value.isInfinite
        ? (value.isNegative ? 3 : 2)
        : (value.isNegative ? 1 : 0);
    return [
      for (final part
          in currencyTemplates[patterns[index + (approximate ? 5 : 0)]])
        part.type == 'currency' ? (type: 'currency', value: symbol) : part,
    ];
  }
}
