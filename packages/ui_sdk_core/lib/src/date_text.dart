import 'package:characters/characters.dart';
import 'package:intl/intl.dart';
import 'package:intl/locale.dart' as intl;

import 'calendar.dart'
    show CalendarNameFormat, CalendarWeekdayFormat, isoDay, parseCivilDate;

part 'date_locale_data.dart';

/// The date grammar used by the picker text field. All dates are civil dates.
class DateTextFormat {
  factory DateTextFormat([String? locale]) {
    final tag = (locale ?? Intl.getCurrentLocale()).toLowerCase().replaceAll(
      '_',
      '-',
    );
    final extension = tag.split('-u-');
    var base = extension.first;
    while (!_dateLocaleIndexes.containsKey(base) && base.contains('-')) {
      base = base.substring(0, base.lastIndexOf('-'));
    }
    final calendars = _dateLocaleIndexes[base] ?? _dateLocaleIndexes['en']!;
    final options = extension.length > 1
        ? extension[1].split('-')
        : const <String>[];
    String? option(String key) {
      final i = options.indexOf(key);
      return i >= 0 && i + 1 < options.length ? options[i + 1] : null;
    }

    final calendar = switch (option('ca')) {
      null => 0,
      'japanese' => 2,
      'buddhist' => 3,
      'roc' => 4,
      _ => 1,
    };
    final rules = _dateFormats[calendars[calendar]];
    final zero = _dateZeroDigits[option('nu')] ?? rules.zero.runes.first;
    return DateTextFormat._(
      rules,
      zero,
      const {'tr', 'az'}.contains(base.split('-').first),
      calendar == 4 && _cutRocYears.contains(base),
    );
  }

  DateTextFormat._(this._rules, this._zero, this._turkic, this._cutsEraYears);
  final bool _turkic;

  /// Whether short dates cut the era's year to two digits, so a typed "14"
  /// could be year 14 or 114.
  final bool _cutsEraYears;
  final _DateRules _rules;
  final int _zero;
  String get placeholder => _rules.placeholder;
  static final _lexicons = <int, _Lexicon>{};
  _Lexicon get _lexicon => _lexicons.putIfAbsent(
    _rules.lexicon,
    () => _Lexicon(_dateLexicons[_rules.lexicon]),
  );
  List<_Era> get _eras => _dateEras[_rules.eras];

  String _digits(String value) => String.fromCharCodes(
    value.runes.map((r) {
      if (r >= _zero && r < _zero + 10) return r - _zero + 48;
      if (r >= 0xff10 && r <= 0xff19) return r - 0xff10 + 48;
      return r;
    }),
  );

  /// Numeric text for an editor. Form submission still uses the ISO civil date.
  String format(DateTime date) {
    final era = _eraAt(date);
    if (era == null) return isoDay(date);
    return _rules.pattern.replaceAllMapped(RegExp('[YMDG]'), (match) {
      final field = match[0]!;
      if (field == 'G') return era.label;
      final n = switch (field) {
        'Y' => date.year - era.offset,
        'M' => date.month,
        _ => date.day,
      };
      final text = n.toString().padLeft(field == 'Y' ? 1 : 2, '0');
      return String.fromCharCodes(text.codeUnits.map((v) => _zero + v - 48));
    });
  }

  _LongDateRules get _longRules => _dateLongFormats[_rules.longFormat];
  String _name(int group, int index) {
    final names = _dateLongNames[group];
    return names.length == 1 ? names.single : names[index];
  }

  String _localizedDigits(String value, int fromZero) => String.fromCharCodes(
    value.runes.map(
      (r) => r >= fromZero && r < fromZero + 10 ? r - fromZero + _zero : r,
    ),
  );

  String _formatNumber(String ascii) {
    final affix = _dateNumberAffixes[_longRules.affixes][_zero];
    final digits = _localizedDigits(ascii, 48);
    return affix == null ? digits : '${affix.$1}$digits${affix.$2}';
  }

  /// The seven weekday headings, beginning on Sunday.
  List<String> weekdayNames(CalendarWeekdayFormat width) {
    final names =
        _dateLongNames[switch (width) {
          CalendarNameFormat.narrow => _longRules.narrowWeekdays,
          CalendarNameFormat.long => _longRules.longWeekdays,
          _ => _longRules.shortWeekdays,
        }];
    if (width != CalendarWeekdayFormat.twoLetter) return names;
    final abbreviated = [
      for (final name in names)
        (name.endsWith('.') ? name.substring(0, name.length - 1) : name)
            .characters
            .take(2)
            .toString(),
    ];
    return abbreviated.toSet().length == names.length
        ? List.unmodifiable(abbreviated)
        : names;
  }

  /// Standalone month names used by the month selector, starting in January.
  List<String> monthNames(CalendarNameFormat width) {
    final names =
        _dateLongNames[switch (width) {
          CalendarNameFormat.narrow => _longRules.narrowMonths,
          CalendarNameFormat.short => _longRules.shortMonths,
          CalendarNameFormat.long => _longRules.longMonths,
        }];
    return List.unmodifiable([
      for (final (index, label) in names.indexed)
        label.replaceAllMapped(
          _longToken,
          (match) => _formatNumber(
            (index + 1).toString().padLeft(match[1] == 'mm' ? 2 : 1, '0'),
          ),
        ),
    ]);
  }

  /// A year selector names the era and year in effect on January 1.
  String formatYear(int year) {
    RangeError.checkValueInInterval(year, 1, 9999, 'year');
    final format = _dateYearFormats[_longRules.years];
    final bands = _dateYearBands[format.bands];
    // Find the last band whose first year is at or before this year.
    var lo = 0, hi = bands.length;
    while (lo + 1 < hi) {
      final mid = (lo + hi) ~/ 2;
      if (bands[mid].start <= year) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final band = bands[lo];
    final value = band.first + (year - band.start) * band.step;
    String label(int table) {
      final ids = _dateYearIndexes[table];
      return _dateYearStrings[ids.length == 1 ? ids.single : ids[lo]];
    }

    return label(format.patterns)
        .replaceFirst('{g}', label(format.eras))
        .replaceFirst('{y}', _formatNumber('$value'));
  }

  _HeadingMonth? _headingMonth(
    DateTime date,
    CalendarNameFormat width, {
    bool interval = false,
  }) {
    final group = _headingGroups[_longRules.headings];
    final format = _headingFormats[group[width.index + 1]];
    final eras = _headingEras[group.first];
    final key = date.year * 100 + date.month;
    final index = eras.lastIndexWhere((era) => era.start <= key);
    if (index < 0) return null;
    final era = eras[index];
    final previousYear =
        !interval &&
        date.month == 1 &&
        (format.priorJanuary & (1 << (DateTime.utc(date.year).weekday % 7))) !=
            0;
    final year = !interval && format.civilYear
        ? date.year - (previousYear ? 1 : 0)
        : date.year * era.step + era.offset;
    final captions = _dateYearIndexes[format.captions];
    final caption =
        _dateYearStrings[captions.length == 1
            ? captions.single
            : captions[index]];
    final yearText = year.abs() == 1 && format.firstYear.isNotEmpty
        ? format.firstYear
        : year < 0
        ? format.negative.replaceFirst('{v}', _formatNumber('${-year}'))
        : _formatNumber('$year');
    return _HeadingMonth(format, date.month, index, caption, yearText);
  }

  /// The heading for a calendar month, using the era on its first day.
  String formatMonth(DateTime month, CalendarNameFormat width) {
    final heading = _headingMonth(month, width);
    if (heading == null) return isoDay(month);
    final format = heading.format;
    return _name(format.patterns, month.month - 1).replaceAllMapped(
      _longToken,
      (match) {
        switch (match[1]) {
          case 'g':
            return heading.eraLabel;
          case 'y':
            return heading.yearLabel;
          case 'n':
            return _name(format.names, month.month - 1);
          default:
            return _monthNumber(month.month, match[1]!);
        }
      },
    );
  }

  String _monthNumber(int month, String field) =>
      _formatNumber(month.toString().padLeft(field == 'mm' ? 2 : 1, '0'));

  /// The localized interval heading for the displayed months, in date order.
  String formatMonthRange(
    DateTime start,
    DateTime end,
    CalendarNameFormat width,
  ) {
    final startKey = start.year * 100 + start.month,
        endKey = end.year * 100 + end.month;
    if (startKey > endKey) throw RangeError('End month precedes start month');
    if (startKey == endKey) return formatMonth(start, width);
    final a = _headingMonth(start, width, interval: true),
        b = _headingMonth(end, width, interval: true);
    if (a == null || b == null) {
      return '${formatMonth(start, width)} – ${formatMonth(end, width)}';
    }
    final format = a.format;
    final interval =
        _intervals[a.era != b.era
            ? format.acrossEra
            : start.year == end.year
            ? format.sameYear
            : format.acrossYear];
    String part(int matrix) => _intervalMatrices[matrix].at(a.month, b.month);
    return part(interval.pattern)
        .replaceAllMapped(_intervalToken, (match) {
          final last = match[1] == 'b';
          final month = last ? b : a;
          switch (match[2]) {
            case 'g':
              final captions = _dateYearIndexes[interval.captions];
              return _dateYearStrings[captions.length == 1
                  ? captions.single
                  : captions[month.era]];
            case 'v':
              return _formatNumber('${last ? end.year : start.year}');
            case 'y':
              return month.yearLabel;
            default:
              final name = part(
                last ? interval.lastMonth : interval.firstMonth,
              );
              if (name == '{m}' || name == '{mm}') {
                return _monthNumber(month.month, name == '{mm}' ? 'mm' : 'm');
              }
              return name;
          }
        })
        .replaceAll(_thinSpaces, ' ');
  }

  /// The standalone day label shown inside a calendar cell. Chinese, Japanese
  /// and Korean write a unit after the number, "16日", which would repeat in
  /// every cell, so a cell keeps only the number.
  String formatDayNumber(int day) {
    RangeError.checkValueInInterval(day, 1, 31, 'day');
    final padded = _name(_longRules.dayPatterns, day - 1).contains('{dd}');
    return _formatNumber(day.toString().padLeft(padded ? 2 : 1, '0'));
  }

  /// The full date used in calendar day and picker button accessible names.
  String formatLong(DateTime date) {
    final era = _eraAt(date);
    if (era == null) return isoDay(date);
    final rules = _longRules;
    final eraIndex = _eras.indexOf(era);
    final year = date.year - (rules.yearOffset ?? (era.start ~/ 10000 - 1));
    return _name(rules.patterns, date.month - 1).replaceAllMapped(_longToken, (
      match,
    ) {
      switch (match[1]) {
        case 'd':
          return _formatNumber('${date.day}');
        case 'dd':
          return _formatNumber(date.day.toString().padLeft(2, '0'));
        case 'w':
          return _name(rules.weekdays, date.weekday - 1);
        case 'm':
          return _name(rules.months, date.month - 1);
        case 'n':
          return _formatNumber('${date.month}');
        case 'mm':
          return _formatNumber(date.month.toString().padLeft(2, '0'));
        case 'g':
          return _name(rules.eras, eraIndex);
        default:
          final first = _name(rules.firstYears, eraIndex);
          if (year == 1 && first.isNotEmpty) {
            return _localizedDigits(first, _rules.zero.runes.first);
          }
          return _formatNumber('$year');
      }
    });
  }

  _Era? _eraAt(DateTime date) {
    final day = date.year * 10000 + date.month * 100 + date.day;
    return _eras.reversed.where((era) => day >= era.start).firstOrNull;
  }

  /// The months as a full date writes them, which some languages mark only
  /// beside a year, like Persian "ژانویهٔ".
  late final _datedMonths = {
    for (var i = 0; i < 12; i++)
      _trimName(_lowerCase(_name(_longRules.months, i))): i + 1,
  };

  DateTime? parse(String text, {DateTime? referenceDate}) {
    var normalized = _digits(text.replaceAll(_directionMarks, '').trim());
    if (_turkic) {
      normalized = normalized.replaceAll('I', 'ı').replaceAll('İ', 'i');
    }
    var words = _lowerCase(normalized);
    if (words.isEmpty || words.length > _maxDateLength) return null;
    if (_rules.numericOrder != 'YDM' || _rules.separator != '-') {
      final iso = parseCivilDate(words);
      if (iso != null) return iso;
    }
    _Era? era;
    for (final candidate in _eras) {
      for (final alias
          in candidate.names.split('|').where((s) => s.isNotEmpty)) {
        for (final first
            in candidate.firstYears.split('|').where((s) => s.isNotEmpty)) {
          words = words.replaceAll(alias + first, '${alias}1');
        }
        final match = _wholeName(words, alias, beforeNumber: true);
        if (match == null) continue;
        words = words.replaceRange(match, match + alias.length, ' ');
        era = candidate;
        break;
      }
      if (era != null) break;
    }

    int? month;
    final lexicon = _lexicon;
    for (final entry in lexicon.compoundMonths) {
      final at = _wholeName(words, entry.key);
      if (at == null) continue;
      month = entry.value;
      words = words.replaceRange(at, at + entry.key.length, ' ');
      break;
    }
    final numbers = <String>[];
    for (final match in _tokens.allMatches(words)) {
      final token = match[0]!;
      if (_number.hasMatch(token)) {
        numbers.add(token);
      } else {
        final named = lexicon.month(token) ?? _datedMonths[token];
        if (month == null && named != null) {
          month = named;
        } else if (!lexicon.wordsOnly(token)) {
          return null;
        }
      }
    }
    final reference = referenceDate?.year ?? DateTime.now().year;
    DateTime? dateOf(String order) {
      final fields = Map.fromIterables(order.split(''), numbers);
      final m = month ?? int.tryParse(fields['M']!);
      final d = int.tryParse(fields['D'] ?? '');
      if (d == null || m == null || m < 1 || m > 12 || d < 1 || d > 31) {
        return null;
      }
      final yearText = fields['Y'];
      int y = reference;
      if (yearText != null) {
        final year = int.tryParse(yearText);
        if (year == null) return null;
        if (era != null && yearText.length <= 2 && _cutsEraYears) return null;
        if (era != null && (yearText.length > 2 || !era.marksCalendar)) {
          y = year + era.offset;
        } else {
          final offset = _rules.yearOffset;
          final end = reference - offset + 20;
          y = yearText.length > 2 ? year : end - (end - year) % 100;
          y += offset;
        }
      } else if (era != null) {
        return null;
      }
      if (y < 1 || y > 9999) return null;
      final date = DateTime.utc(y, m, d);
      if (date.day != d || era != null && _eraAt(date) != era) return null;
      return date;
    }

    if (month != null) {
      if (numbers.length == 1) return dateOf('D');
      if (numbers.length != 2) return null;
      return dateOf(_rules.namedOrder.replaceAll('M', '')) ??
          dateOf(_rules.numericOrder.replaceAll('M', ''));
    }
    var order = _rules.numericOrder;
    if (numbers.length == 1) {
      final digits = numbers.single;
      if (digits.length != 6 && digits.length != 8) return null;
      numbers.clear();
      var offset = 0;
      for (final field in order.split('')) {
        final end = offset + (field == 'Y' ? digits.length - 4 : 2);
        numbers.add(digits.substring(offset, end));
        offset = end;
      }
    } else {
      if (numbers.length != 2 && numbers.length != 3) return null;
      // A date typed with neither separator reads in the short order first.
      final separator = _separator.firstMatch(words)?.group(1)?.trim();
      final both = numbers.length == 3;
      String fields(String order) => both ? order : order.replaceAll('Y', '');
      if (separator != _rules.separator &&
          _rules.shortSeparator != _rules.separator) {
        final date = dateOf(fields(_rules.shortOrder));
        if (date != null || separator == _rules.shortSeparator) return date;
      }
      order = fields(order);
    }
    return dateOf(order);
  }
}

const _weekdayCodes = ['sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat'];
final _firstDayExtension = RegExp(r'-u(?:-[a-z0-9]{2,8})*?-fw-([a-z]{3})\b');

/// The locale's first weekday, counting Sunday as zero. A Unicode fw
/// extension overrides the region's CLDR settings.
int firstDayOfWeek([String? locale]) {
  final tag = intl.Locale.tryParse(
    (locale ?? Intl.getCurrentLocale()).replaceAll('_', '-'),
  );
  if (tag == null) return 1;
  final override = _firstDayExtension.firstMatch(tag.toLanguageTag())?.group(1);
  if (override != null && _weekdayCodes.contains(override)) {
    return _weekdayCodes.indexOf(override);
  }
  final region = tag.countryCode;
  if (region != null) return _regionWeekStarts[region] ?? 1;
  return _localeWeekStarts['${tag.languageCode}-${tag.scriptCode}'] ??
      _localeWeekStarts[tag.languageCode] ??
      1;
}

/// Reads a date someone typed into a local date field.
DateTime? parseDate(String text, {String? locale, DateTime? referenceDate}) =>
    DateTextFormat(locale).parse(text, referenceDate: referenceDate);

// The longest date any locale writes has 68 characters.
const _maxDateLength = 256;
final _intervalToken = RegExp(r'\{([ab])([mygv])\}');
final _thinSpaces = RegExp('[\u2009\u202f]');
final _longToken = RegExp(r'\{(d|dd|m|mm|n|w|y|g)\}');
final _directionMarks = RegExp('[\u200e\u200f\u061c]');
final _tokens = RegExp(r'\p{N}+|[\p{L}\p{M}]+', unicode: true);
final _unicodeNumber = RegExp(r'\p{N}', unicode: true);
final _letter = RegExp(r'[\p{L}\p{M}]', unicode: true);
final _number = RegExp(r'^[0-9]+$');
final _separator = RegExp(r'[0-9]([^0-9]+)[0-9]');

int? _wholeName(String text, String name, {bool beforeNumber = false}) {
  for (var at = text.indexOf(name); at >= 0; at = text.indexOf(name, at + 1)) {
    final end = at + name.length;
    final after = end == text.length ? '' : text[end];
    if ((at == 0 || !_letter.hasMatch(text[at - 1])) &&
        !_letter.hasMatch(after) &&
        (beforeNumber || !_unicodeNumber.hasMatch(after))) {
      return at;
    }
  }
  return null;
}

// Locales whose short dates cut a Republic of China year to two digits, read
// from ICU 78's `dateStyle: "short"` for 1925 and 2025.
const _cutRocYears = {
  'ak', 'ast', 'bg', 'brx', 'cs', 'de', 'de-at', 'de-it', 'de-latn-at', //
  'de-latn-it', 'dsb', 'en-hk', 'en-sg', 'es-co', 'es-gt', 'es-pa', 'es-pe',
  'es-pr', 'fr-ca', 'fur', 'fy', 'gsw', 'ha', 'haw', 'hsb', 'it', 'it-ch',
  'it-latn-ch', 'lb', 'nl', 'nl-be', 'nl-latn-be', 'nnh', 'os', 'rw', 'sah',
  'sl', 'to', 'uk', 'zh-hans-hk', 'zh-hans-mo', 'zh-hans-sg', 'zh-sg',
};

final _nameEnd = RegExp(r'[^\p{L}\p{M}\p{N}]+$', unicode: true);
final _spacelessScript = RegExp(
  r'^[\p{sc=Han}\p{sc=Hiragana}\p{sc=Katakana}\p{sc=Hangul}]+$',
  unicode: true,
);

/// A name as typed text is matched: without a closing mark, like the period
/// of "Okt." or the geresh of Hebrew "אוק׳".
String _trimName(String name) => name.replaceFirst(_nameEnd, '');

// Dart VM and browser Unicode case tables can differ for newer scripts.
String _lowerCase(String text) {
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    buffer.write(ch.toLowerCase() == ch ? _dateLowerCase[rune] ?? ch : ch);
  }
  return buffer.toString().toLowerCase();
}

class _Lexicon {
  _Lexicon(List<String> data)
    : literals = {
        for (final literal in data.last.split('|')) ...{
          literal,
          // Each word of a name, like Portuguese "sexta-feira".
          for (final word in _tokens.allMatches(literal)) word[0]!,
        },
      } {
    for (var i = 0; i < 12; i++) {
      for (final name in data[i].split('|').where((s) => s.isNotEmpty)) {
        months[name] = i + 1;
        months[_trimName(name)] = i + 1;
      }
    }
  }

  /// Whether [token] is words a date is written with, or several written
  /// together, as scripts without spaces do, like Japanese "日金曜日" for the
  /// day's mark and the weekday.
  bool wordsOnly(String token) {
    if (literals.contains(token)) return true;
    if (!_spacelessScript.hasMatch(token)) return false;
    final ends = {0};
    for (var end = 1; end <= token.length; end++) {
      if (ends.any((start) => literals.contains(token.substring(start, end)))) {
        ends.add(end);
      }
    }
    return ends.contains(token.length);
  }

  final Set<String> literals;
  final months = <String, int>{};
  late final compoundMonths =
      months.entries
          .where((e) => RegExp(r'[^\p{L}\p{M}]', unicode: true).hasMatch(e.key))
          .toList()
        ..sort((a, b) => b.key.length.compareTo(a.key.length));

  int? month(String token) {
    final exact = months[token];
    if (exact != null) return exact;
    for (var i = 1; i < token.length - 2; i++) {
      final value = months[token.substring(i)];
      if (value != null && literals.contains(token.substring(0, i))) {
        return value;
      }
    }
    if (token.length < 3) return null;
    final matches = months.entries
        .where((e) => e.key.startsWith(token))
        .map((e) => e.value)
        .toSet();
    return matches.length == 1 ? matches.first : null;
  }
}

class _Era {
  const _Era(this.start, this.offset, this.label, this.names, this.firstYears);
  final int start, offset;
  final String label, names, firstYears;

  /// An era whose years never drop below 100, like Buddhist "BE", only marks
  /// the calendar, so two typed digits are a cut year.
  bool get marksCalendar => start ~/ 10000 - offset >= 100;
}

class _HeadingMonth {
  const _HeadingMonth(
    this.format,
    this.month,
    this.era,
    this.eraLabel,
    this.yearLabel,
  );
  final _HeadingFormat format;
  final int month, era;
  final String eraLabel, yearLabel;
}

class _MonthMatrix {
  const _MonthMatrix(this.axis, this.indexes);
  final int axis, indexes;
  String at(int first, int last) {
    final index = switch (axis) {
      0 => 0,
      1 => first - 1,
      2 => last - 1,
      _ => (first - 1) * 12 + last - 1,
    };
    return _dateYearStrings[_dateYearIndexes[indexes][index]];
  }
}

class _MonthInterval {
  const _MonthInterval(
    this.pattern,
    this.firstMonth,
    this.lastMonth,
    this.captions,
  );
  final int pattern, firstMonth, lastMonth, captions;
}

class _MonthEra {
  const _MonthEra(this.start, this.offset, this.step);
  final int start, offset, step;
}

class _HeadingFormat {
  const _HeadingFormat(
    this.patterns,
    this.names,
    this.captions,
    this.firstYear,
    this.civilYear,
    this.negative,
    this.priorJanuary,
    this.sameYear,
    this.acrossYear,
    this.acrossEra,
  );
  final int sameYear, acrossYear, acrossEra;
  final String negative;
  final int patterns, names, captions, priorJanuary;
  final String firstYear;
  final bool civilYear;
}

class _YearFormat {
  const _YearFormat(this.bands, this.patterns, this.eras);
  final int bands, patterns, eras;
}

class _YearBand {
  const _YearBand(this.start, this.first, this.step);
  final int start, first, step;
}

class _LongDateRules {
  const _LongDateRules(
    this.patterns,
    this.months,
    this.weekdays,
    this.eras,
    this.firstYears,
    this.narrowWeekdays,
    this.shortWeekdays,
    this.longWeekdays,
    this.dayPatterns,
    this.narrowMonths,
    this.shortMonths,
    this.longMonths,
    this.years,
    this.headings,
    this.affixes,
    this.yearOffset,
  );
  final int narrowMonths, shortMonths, longMonths, years, headings;
  final int? yearOffset;
  final int patterns, months, weekdays, eras, firstYears, affixes;
  final int narrowWeekdays, shortWeekdays, longWeekdays, dayPatterns;
}

class _DateRules {
  const _DateRules(
    this.pattern,
    this.placeholder,
    this.numericOrder,
    this.separator,
    this.shortOrder,
    this.shortSeparator,
    this.namedOrder,
    this.zero,
    this.lexicon,
    this.eras,
    this.yearOffset,
    this.longFormat,
  );
  final String pattern,
      placeholder,
      numericOrder,
      separator,
      shortOrder,
      shortSeparator,
      namedOrder,
      zero;
  final int lexicon, eras, yearOffset, longFormat;
}
