import 'number_currency_data.dart';
import 'number_format_platform.dart';

/// Currency labels and their surrounding sign, spacing and direction marks.
class CurrencyNumberSymbols {
  CurrencyNumberSymbols(String locale, String code) {
    final (row, fallback, special) =
        numberLocaleData(currencyLocales, locale) ?? currencyLocales['en']!;
    final (label, style) = localizedCurrencies[row][code] ?? ('', fallback);
    symbol = label.isEmpty ? code : label;
    patterns = currencyStyles[style];
    final (nanType, nanText, infinityType, infinityText) =
        currencySpecialValues[special];
    nan = (type: nanType, value: nanText);
    infinity = (type: infinityType, value: infinityText);
  }

  late final String symbol;
  late final List<int> patterns;
  late final NumberFormatPart nan, infinity;

  List<NumberFormatPart> template(num value) {
    final index = value.isNaN
        ? 4
        : value.isInfinite
        ? (value.isNegative ? 3 : 2)
        : (value.isNegative ? 1 : 0);
    return [
      for (final part in currencyTemplates[patterns[index]])
        part.type == 'currency' ? (type: 'currency', value: symbol) : part,
    ];
  }
}
