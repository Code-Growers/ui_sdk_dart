import 'calendar.dart';
import 'change_request.dart';
import 'date_text.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'controller.dart';

enum DatePart { year, month, day, hour, minute, second, dayPeriod }

enum HourCycle { h12, h24 }

enum DatePrecision { day, hour, minute, second }

enum DateInputReason { edit, step, paste, reset, imperative }

class DateInputController with ControllerNotifications {
  DateInputController({
    this.timeOnly = false,
    this.controlled = false,
    HourCycle? hourCycle,
    String? amLabel,
    String? pmLabel,
    this.locale,
    this.precision = DatePrecision.day,
    List<DatePart>? dateOrder,
    String? initial,
    this.min,
    this.max,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.unavailable,
    this.onChange,
  }) : _initial = initial {
    var periodFirst = false;
    if (locale != null) {
      initializeDateFormatting();
      final resolved = Intl.verifiedLocale(
        locale,
        DateFormat.localeExists,
        onFailure: (_) => 'en',
      );
      final date = DateFormat.yMd(resolved), time = DateFormat.jm(resolved);
      final tokens = RegExp('y+|M+|L+|d+').allMatches(date.pattern!).toList();
      if (dateOrder == null && tokens.length == 3) {
        dateOrder = [
          for (final m in tokens)
            switch (m.group(0)![0]) {
              'y' => DatePart.year,
              'd' => DatePart.day,
              _ => DatePart.month,
            },
        ];
        for (var i = 0; i < 2; i++) {
          _dateSeparators[dateOrder[i]] = date.pattern!
              .substring(tokens[i].end, tokens[i + 1].start)
              .replaceAll("'", '');
        }
      }
      final clockPattern = time.pattern!;
      hourCycle ??= clockPattern.contains('h') ? HourCycle.h12 : HourCycle.h24;
      periodFirst = clockPattern.trimLeft().startsWith('a');
      final joined = date.dateSymbols.DATETIMEFORMATS[3];
      final at = joined.indexOf('{1}'), to = joined.indexOf('{0}');
      if (at >= 0 && to > at) {
        _dateTimeSeparator = joined.substring(at + 3, to).replaceAll("'", '');
      }
      amLabel ??= date.dateSymbols.AMPMS[0];
      pmLabel ??= date.dateSymbols.AMPMS[1];
      _zero = date.dateSymbols.ZERODIGIT?.runes.firstOrNull ?? 48;
    }
    this.hourCycle = hourCycle ?? HourCycle.h24;
    this.amLabel = amLabel ?? 'AM';
    this.pmLabel = pmLabel ?? 'PM';
    dateOrder ??= const [DatePart.month, DatePart.day, DatePart.year];
    final period =
        this.hourCycle == HourCycle.h12 &&
        (timeOnly || precision != DatePrecision.day);
    if (dateOrder.length != 3 ||
        !dateOrder.toSet().containsAll([
          DatePart.year,
          DatePart.month,
          DatePart.day,
        ])) {
      throw ArgumentError.value(dateOrder);
    }
    parts = List.unmodifiable([
      if (!timeOnly) ...dateOrder,
      if (period && periodFirst) DatePart.dayPeriod,
      if (timeOnly || precision != DatePrecision.day) DatePart.hour,
      if (timeOnly && precision == DatePrecision.day ||
          precision.index >= DatePrecision.minute.index)
        DatePart.minute,
      if (precision == DatePrecision.second) DatePart.second,
      if (period && !periodFirst) DatePart.dayPeriod,
    ]);
    if (initial != null) {
      final fields = _parse(initial);
      if (fields == null) throw ArgumentError.value(initial, 'initial');
      _fields = fields;
    }
  }
  final DatePrecision precision;
  final String? locale;
  final _dateSeparators = <DatePart, String>{};
  String _dateTimeSeparator = ' ';
  int _zero = 48;
  late final HourCycle hourCycle;
  late final String amLabel, pmLabel;
  String _displayDigits(String ascii) => _zero == 48
      ? ascii
      : String.fromCharCodes(ascii.runes.map((n) => n - 48 + _zero));
  String _asciiDigits(String localized) => _zero == 48
      ? localized
      : String.fromCharCodes(
          localized.runes.map(
            (n) => n >= _zero && n < _zero + 10 ? n - _zero + 48 : n,
          ),
        );
  final bool timeOnly, disabled, readOnly, required, controlled;
  final String? min, max, _initial;
  final bool Function(DateTime)? unavailable;
  final void Function(ValueChange<String?, DateInputReason>)? onChange;
  late final List<DatePart> parts;
  Map<DatePart, String> _fields = {};
  late final _latest = LatestValue<Map<DatePart, String>>(() => _fields);
  String text(DatePart part) => part == DatePart.dayPeriod
      ? switch (_fields[part]) {
          '0' => amLabel,
          '1' => pmLabel,
          _ => '',
        }
      : _displayDigits(_fields[part] ?? '');
  int? number(DatePart part) => int.tryParse(_fields[part] ?? '');
  int width(DatePart part) => part == DatePart.dayPeriod
      ? (amLabel.length > pmLabel.length ? amLabel.length : pmLabel.length)
      : part == DatePart.year
      ? 4
      : 2;
  (int, int) bounds(DatePart part) => _bounds(part, _fields);
  (int, int) _bounds(DatePart part, Map<DatePart, String> fields) =>
      switch (part) {
        DatePart.year => (1, 9999),
        DatePart.month => (1, 12),
        DatePart.day => (1, _daysIn(fields)),
        DatePart.hour => hourCycle == HourCycle.h12 ? (1, 12) : (0, 23),
        DatePart.dayPeriod => (0, 1),
        _ => (0, 59),
      };
  int _daysIn(Map<DatePart, String> fields) => DateTime.utc(
    int.tryParse(fields[DatePart.year] ?? '') ?? 2000,
    (int.tryParse(fields[DatePart.month] ?? '') ?? 1) + 1,
    0,
  ).day;
  String? _iso(Map<DatePart, String> fields) {
    final values = {for (final p in parts) p: int.tryParse(fields[p] ?? '')};
    if (values.values.contains(null)) return null;
    if (!timeOnly &&
        (values[DatePart.year]! < 1 ||
            values[DatePart.month]! < 1 ||
            values[DatePart.day]! < 1 ||
            values[DatePart.day]! > _daysIn(fields))) {
      return null;
    }
    String pad(DatePart p, int width) =>
        (values[p] ?? 0).toString().padLeft(width, '0');
    final date = timeOnly
        ? ''
        : '${pad(DatePart.year, 4)}-${pad(DatePart.month, 2)}-${pad(DatePart.day, 2)}';
    if (!parts.contains(DatePart.hour)) return date;
    final displayHour = values[DatePart.hour]!;
    if (hourCycle == HourCycle.h12 && displayHour < 1) return null;
    final hour = hourCycle == HourCycle.h12
        ? displayHour % 12 + 12 * values[DatePart.dayPeriod]!
        : displayHour;
    final clock =
        '${hour.toString().padLeft(2, '0')}:${pad(DatePart.minute, 2)}${parts.contains(DatePart.second) ? ':${pad(DatePart.second, 2)}' : ''}';
    return timeOnly ? clock : '${date}T$clock';
  }

  // A segment that may still take another digit holds the value back, so
  // typing a year reports 2026 once, not 2, 20 and 202 on the way. [finish]
  // settles it, as Enter, a separator and leaving the segment do.
  DatePart? _waiting;
  String? _held;

  /// The segment still waiting for another digit, if any.
  DatePart? get waiting => _waiting;

  String? get value => _waiting != null ? _held : _iso(_fields);
  bool get invalid {
    final v = value;
    if (v == null) return required || _fields.values.any((v) => v.isNotEmpty);
    int compare(String bound) => _compareTo(v, bound);
    return min != null && compare(min!) < 0 ||
        max != null && compare(max!) > 0 ||
        !timeOnly &&
            unavailable?.call(
                  DateTime.parse('${v.substring(0, 10)}T00:00:00Z'),
                ) ==
                true;
  }

  /// Reads an ISO date, time or date-time into the shown fields. A date-only
  /// value fills a date-time at midnight, a date-time fills a date input with
  /// its day, and a time input takes the time of a date-time.
  Map<DatePart, String>? _parse(String v) {
    final parsed = _isoParts(v);
    if (parsed == null) return null;
    final (date, time) = parsed;
    final fields = <DatePart, String>{};
    if (!timeOnly) {
      if (date == null) return null;
      fields.addAll({
        DatePart.year: date.$1,
        DatePart.month: date.$2,
        DatePart.day: date.$3,
      });
    }
    if (parts.contains(DatePart.hour)) {
      if (time == null && timeOnly) return null;
      final (h, m, sec) = time ?? ('00', '00', '00');
      final hour = int.parse(h);
      if (hourCycle == HourCycle.h12) {
        fields[DatePart.hour] = ((hour + 11) % 12 + 1).toString().padLeft(
          2,
          '0',
        );
        fields[DatePart.dayPeriod] = hour < 12 ? '0' : '1';
      } else {
        fields[DatePart.hour] = h;
      }
      if (parts.contains(DatePart.minute)) fields[DatePart.minute] = m;
      if (parts.contains(DatePart.second)) fields[DatePart.second] = sec;
    }
    return fields;
  }

  bool _apply(
    Map<DatePart, String> next,
    DateInputReason reason, {
    DatePart? wait,
  }) {
    final latest = _latest.value, asked = _latest.pending;
    final same = parts.every((p) => (latest[p] ?? '') == (next[p] ?? ''));
    if (same && _waiting == wait) return false;
    if (wait != null) {
      if (_waiting == null) _held = value;
      _latest.clear();
      _waiting = wait;
      _fields = next;
      notifyListeners();
      return true;
    }
    final held = _waiting != null;
    final before = asked ? _iso(latest) : value;
    final nextValue = _iso(next);
    if (nextValue != before) {
      final change = ValueChange(nextValue, reason);
      final revision = _latest.revision;
      onChange?.call(change);
      if (change.cancelled || controlled) {
        if (held) {
          // The digits typed over the value give way to the value kept.
          _waiting = null;
          _fields = before == null ? {} : (_parse(before) ?? {});
          notifyListeners();
        }
        // An owner that already answered decided the value.
        if (!change.cancelled && _latest.revision == revision) {
          _latest.ask(next);
        }
        return !change.cancelled;
      }
    } else if (asked) {
      _latest.ask(next);
      return true;
    }
    _waiting = null;
    _fields = next;
    notifyListeners();
    return true;
  }

  /// Settles a segment still waiting for another digit, so its digits make
  /// the value. Returns whether one was waiting.
  bool finish() {
    if (_waiting == null) return false;
    _apply({..._fields}, DateInputReason.edit);
    return true;
  }

  /// A time as a person writes it, like `7:05 PM` or `下午7:05`, as ISO.
  String? _writtenTime(String text) {
    String plain(String value) =>
        value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
    var rest = plain(text), found = '';
    int? period;
    // The longest name that fits, so Scottish Gaelic's "m" doesn't take the
    // end of "pm".
    for (final (i, name) in [amLabel, pmLabel, 'AM', 'PM'].indexed) {
      final word = plain(name);
      if (word.length > found.length &&
          (rest.startsWith(word) || rest.endsWith(word))) {
        found = word;
        period = i % 2;
      }
    }
    if (period != null) {
      rest = rest.startsWith(found)
          ? rest.substring(found.length)
          : rest.substring(0, rest.length - found.length);
    }
    final match = RegExp(
      r'^ ?(\d{1,2}):(\d{2})(?::(\d{2}))? ?$',
    ).firstMatch(rest);
    if (match == null) return null;
    var hour = int.parse(match[1]!);
    if (period != null) {
      if (hour < 1 || hour > 12) return null;
      hour = hour % 12 + period * 12;
    }
    final seconds = match[3] == null ? '' : ':${match[3]}';
    return '${'$hour'.padLeft(2, '0')}:${match[2]}$seconds';
  }

  bool setValue(
    String? value, {
    DateInputReason reason = DateInputReason.imperative,
  }) {
    var next = value == null ? <DatePart, String>{} : _parse(value);
    // A pasted date may be written in the locale's own order and words.
    if (next == null && reason == DateInputReason.paste && !timeOnly) {
      final date = DateTextFormat(locale).parse(value!.trim());
      if (date != null) next = _parse(isoDay(date));
    }
    if (next == null && reason == DateInputReason.paste && timeOnly) {
      if (_writtenTime(value!) case final time?) next = _parse(time);
    }
    return next != null && _apply(next, reason);
  }

  void syncValue(String? value) {
    final fields = value == null ? <DatePart, String>{} : _parse(value);
    if (fields == null) throw ArgumentError.value(value, 'value');
    _latest.clear();
    if (_waiting != null) {
      _waiting = null;
      _fields = fields;
      notifyListeners();
      return;
    }
    if (parts.every((p) => (_fields[p] ?? '') == (fields[p] ?? ''))) return;
    _fields = fields;
    notifyListeners();
  }

  bool reset() => setValue(_initial, reason: DateInputReason.reset);
  bool edit(
    DatePart part,
    String digits, {
    DateInputReason reason = DateInputReason.edit,
  }) {
    if (part == DatePart.dayPeriod) {
      if (disabled || readOnly || !parts.contains(part)) return false;
      final typed = digits.trim().toLowerCase();
      final names = [amLabel.toLowerCase(), pmLabel.toLowerCase()];
      // Where both names start with it, like Malay's PG and PTG, English decides.
      final shared = names.every((name) => name.startsWith(typed));
      final index = typed.isEmpty
          ? -1
          : [0, 1].firstWhere(
              (i) =>
                  !shared && names[i].startsWith(typed) ||
                  (i == 0 ? 'am' : 'pm').startsWith(typed),
              orElse: () => -1,
            );
      if (typed.isNotEmpty && index < 0) return false;
      return _apply({
        ..._latest.value,
        part: typed.isEmpty ? '' : '$index',
      }, reason);
    }
    digits = _asciiDigits(digits);
    if (disabled ||
        readOnly ||
        !parts.contains(part) ||
        !RegExp(r'^\d*$').hasMatch(digits) ||
        digits.length > (part == DatePart.year ? 4 : 2)) {
      return false;
    }
    final fields = _latest.value;
    final (lo, hi) = _bounds(part, fields);
    final current = fields[part] ?? '';
    // A digit typed after the segment's text that doesn't fit starts it over.
    if (digits.length > 1 &&
        current.isNotEmpty &&
        digits.startsWith(current) &&
        (int.tryParse(digits) ?? 0) > hi) {
      digits = digits.substring(current.length);
    }
    final n = int.tryParse(digits);
    if (n != null &&
        (n > hi ||
            n < lo && digits.length == (part == DatePart.year ? 4 : 2))) {
      return false;
    }
    final next = {...fields, part: digits};
    if ((part == DatePart.month ||
            part == DatePart.year && digits.length == 4) &&
        digits.isNotEmpty) {
      final last = _daysIn(next);
      if ((int.tryParse(next[DatePart.day] ?? '') ?? 0) > last) {
        next[DatePart.day] = '$last';
      }
    }
    // A digit another could follow, like 1 in a month, waits for it.
    final waits =
        reason == DateInputReason.edit &&
        n != null &&
        digits.length < width(part) &&
        n * 10 <= hi;
    return _apply(next, reason, wait: waits ? part : null);
  }

  static final _separatorTyped = RegExp(r'[\s/.,:\-–]$');

  /// Whether [text], a segment's text as typed, ends with a separator, like
  /// the `/` in `1/`. The digits before it are kept, and a segment with a
  /// digit in it then moves on: the result says whether it does. A separator
  /// typed into an empty segment does nothing.
  bool separatorTyped(DatePart part, String text) {
    if (part == DatePart.dayPeriod || !_separatorTyped.hasMatch(text)) {
      return false;
    }
    final digits = text.substring(0, text.length - 1);
    if (digits.isNotEmpty && digits != (_fields[part] ?? '')) {
      edit(part, digits);
    }
    finish();
    return (_fields[part] ?? '').isNotEmpty;
  }

  bool step(DatePart part, int delta, {bool boundary = false}) {
    final fields = _latest.value;
    final (lo, hi) = _bounds(part, fields);
    final old = int.tryParse(fields[part] ?? '');
    final n = boundary
        ? (delta < 0 ? lo : hi)
        : old == null
        ? (delta < 0 ? hi : lo)
        : lo + (old - lo + delta) % (hi - lo + 1);
    return edit(
      part,
      part == DatePart.dayPeriod
          ? (n == 0 ? amLabel : pmLabel)
          : n.toString().padLeft(part == DatePart.year ? 4 : 2, '0'),
      reason: DateInputReason.step,
    );
  }

  String separatorAfter(int index) {
    if (index + 1 == parts.length) return '';
    const date = {DatePart.year, DatePart.month, DatePart.day};
    if (date.contains(parts[index]) && !date.contains(parts[index + 1])) {
      return _dateTimeSeparator;
    }
    if (parts[index] == DatePart.dayPeriod ||
        parts[index + 1] == DatePart.hour ||
        parts[index + 1] == DatePart.dayPeriod) {
      return ' ';
    }
    return parts[index].index >= DatePart.hour.index
        ? ':'
        : _dateSeparators[parts[index]] ?? '/';
  }
}

/// A standalone segmented time editor using the same civil-time model as Date Input.
class TimeInputController extends DateInputController {
  TimeInputController({
    super.initial,
    super.controlled,
    super.locale,
    super.hourCycle,
    super.amLabel,
    super.pmLabel,
    super.precision = DatePrecision.minute,
    super.min,
    super.max,
    super.disabled,
    super.readOnly,
    super.required,
    super.onChange,
  }) : super(timeOnly: true);
}

final _isoDate = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
final _isoTime = RegExp(r'^(\d{2}):(\d{2})(?::(\d{2}))?$');

/// The date and time an ISO value holds, or null when either isn't real.
((String, String, String)?, (String, String, String)?)? _isoParts(String v) {
  final split = v.split('T');
  if (split.length > 2) return null;
  final datePart = split.length == 2
      ? split.first
      : _isoTime.hasMatch(v)
      ? ''
      : v;
  final timePart = split.length == 2 ? split.last : (datePart.isEmpty ? v : '');
  (String, String, String)? date, time;
  if (datePart.isNotEmpty) {
    final m = _isoDate.firstMatch(datePart);
    if (m == null) return null;
    final d = DateTime.utc(
      int.parse(m[1]!),
      int.parse(m[2]!),
      int.parse(m[3]!),
    );
    if (d.year < 1 || isoDay(d) != datePart) return null;
    date = (m[1]!, m[2]!, m[3]!);
  }
  if (timePart.isNotEmpty) {
    final m = _isoTime.firstMatch(timePart);
    if (m == null ||
        int.parse(m[1]!) > 23 ||
        int.parse(m[2]!) > 59 ||
        int.parse(m[3] ?? '0') > 59) {
      return null;
    }
    time = (m[1]!, m[2]!, m[3] ?? '00');
  }
  if (date == null && time == null) return null;
  return (date, time);
}

/// How [value] compares with [bound]. A bound with a date alone compares
/// dates, so a maximum of `2026-12-31` takes any time that day.
int _compareTo(String value, String bound) {
  final a = _isoParts(value), b = _isoParts(bound);
  if (a == null || b == null) return 0;
  String key((String, String, String)? d, (String, String, String)? t) {
    final time = t == null ? '' : '${t.$1}:${t.$2}:${t.$3}';
    if (d == null) return time;
    return '${d.$1}-${d.$2}-${d.$3}${time.isEmpty ? '' : 'T$time'}';
  }

  var left = key(a.$1, a.$2), right = key(b.$1, b.$2);
  if (a.$1 != null && b.$1 != null && (a.$2 == null || b.$2 == null)) {
    left = left.substring(0, 10);
    right = right.substring(0, 10);
  }
  return left.compareTo(right).sign;
}
