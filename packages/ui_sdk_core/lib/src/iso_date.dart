// Date arithmetic on ISO date strings, `YYYY-MM-DD`, like upstream's
// foundation/date helpers. Every date is civil, with no time or zone, so no
// result moves with daylight saving or the device's time zone.

final _isoShape = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

const _first = (year: 1, month: 1, day: 1);
const _last = (year: 9999, month: 12, day: 31);

/// The year, month and day of an ISO date.
typedef IsoDateParts = ({int year, int month, int day});

/// The days of [month] in [year], with February 29 in leap years only.
int daysInMonth(int year, int month) => DateTime.utc(year, month + 1, 0).day;

/// Whether [value] is a real ISO date, `YYYY-MM-DD`, from year 1 to 9999.
bool isIsoDate(Object? value) {
  if (value is! String) return false;
  final match = _isoShape.firstMatch(value);
  if (match == null) return false;
  final year = int.parse(match[1]!),
      month = int.parse(match[2]!),
      day = int.parse(match[3]!);
  return year >= 1 &&
      month >= 1 &&
      month <= 12 &&
      day >= 1 &&
      day <= daysInMonth(year, month);
}

/// The parts of an ISO date. Throws a [RangeError] for one that isn't real,
/// so a bad value fails loudly.
IsoDateParts dateParts(String date) {
  if (!isIsoDate(date)) {
    throw RangeError('"$date" is not an ISO date (YYYY-MM-DD)');
  }
  final match = _isoShape.firstMatch(date)!;
  return (
    year: int.parse(match[1]!),
    month: int.parse(match[2]!),
    day: int.parse(match[3]!),
  );
}

/// The ISO date of [year], [month] and [day], or null when there's no such
/// day.
String? isoDate(int year, int month, int day) {
  final text =
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';
  return isIsoDate(text) ? text : null;
}

DateTime _utc(String date) {
  final p = dateParts(date);
  return DateTime.utc(p.year, p.month, p.day);
}

final _min = DateTime.utc(_first.year, _first.month, _first.day);
final _max = DateTime.utc(_last.year, _last.month, _last.day);

String _iso(DateTime value) {
  final clamped = value.isBefore(_min)
      ? _min
      : value.isAfter(_max)
      ? _max
      : value;
  return isoDate(clamped.year, clamped.month, clamped.day)!;
}

/// [date] moved by [days], across months and years, and kept within the
/// years an ISO date can hold.
String addDays(String date, int days) =>
    _iso(_utc(date).add(Duration(days: days)));

/// [date] moved by [months], keeping its day where the month has it and
/// taking the month's last day where it doesn't.
String addMonths(String date, int months) {
  final p = dateParts(date);
  final index = p.year * 12 + p.month - 1 + months;
  final year = index ~/ 12, month = index % 12 + 1;
  if (year < _first.year) return _iso(_min);
  if (year > _last.year) return _iso(_max);
  final day = p.day.clamp(1, daysInMonth(year, month));
  return _iso(DateTime.utc(year, month, day));
}

/// [date] moved by [years]. February 29 becomes February 28 in a common year.
String addYears(String date, int years) => addMonths(date, years * 12);

/// The whole days from [from] to [to], negative when [to] comes first.
int daysBetween(String from, String to) =>
    _utc(to).difference(_utc(from)).inDays;

/// The day of the week, from 0 for Sunday to 6 for Saturday, like JavaScript's
/// `Date#getDay`.
int weekday(String date) => _utc(date).weekday % 7;

/// The first day of [date]'s week, for weeks that start on [weekStartsOn],
/// 0 for Sunday.
String startOfWeek(String date, [int weekStartsOn = 0]) =>
    addDays(date, -((weekday(date) - weekStartsOn + 7) % 7));

/// The last day of [date]'s week.
String endOfWeek(String date, [int weekStartsOn = 0]) =>
    addDays(startOfWeek(date, weekStartsOn), 6);

/// The first day of [date]'s month.
String startOfMonth(String date) {
  final p = dateParts(date);
  return isoDate(p.year, p.month, 1)!;
}

/// The last day of [date]'s month.
String endOfMonth(String date) {
  final p = dateParts(date);
  return isoDate(p.year, p.month, daysInMonth(p.year, p.month))!;
}

/// [date] kept between [min] and [max], either of which may be null.
String clampDate(String date, [String? min, String? max]) {
  dateParts(date);
  if (min != null && date.compareTo(min) < 0) return min;
  if (max != null && date.compareTo(max) > 0) return max;
  return date;
}

/// The weeks a month grid shows for [date]'s month, each of seven ISO
/// dates, starting on [weekStartsOn]. With [fixedWeeks] there are always six,
/// filled in from the months around it; without, only the weeks the month
/// touches.
List<List<String>> monthGrid(
  String date, {
  int weekStartsOn = 0,
  bool fixedWeeks = true,
}) {
  final first = startOfMonth(date);
  final last = endOfMonth(date);
  var day = startOfWeek(first, weekStartsOn);
  final weeks = <List<String>>[];
  // The last week of year 9999 is cut short, so this looks for the month's last
  // day in the weeks so far instead of stepping past it.
  while (fixedWeeks
      ? weeks.length < 6
      : weeks.isEmpty || weeks.last.last.compareTo(last) < 0) {
    weeks.add([for (var i = 0; i < 7; i++) addDays(day, i)]);
    day = addDays(day, 7);
  }
  return weeks;
}
