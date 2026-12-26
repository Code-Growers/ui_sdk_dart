import 'change_request.dart';
import 'controller.dart';
import 'date_text.dart';
export 'date_text.dart' show firstDayOfWeek;
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'calendar_zone_native.dart'
    if (dart.library.js_interop) 'calendar_zone_web.dart';
import 'select.dart' show SelectOption;
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';

part 'calendar_primitive.dart';

enum CalendarPageBy { month, page }

enum CalendarChoice { month, year }

/// Weekday headings also accept the standard month and weekday name widths.
final class CalendarWeekdayFormat {
  const CalendarWeekdayFormat._();

  static const narrow = CalendarNameFormat.narrow;
  static const short = CalendarNameFormat.short;
  static const long = CalendarNameFormat.long;

  /// Use two grapheme clusters, keeping short names if any headings would repeat.
  static const twoLetter = CalendarWeekdayFormat._();
}

enum CalendarNameFormat implements CalendarWeekdayFormat { narrow, short, long }

enum CalendarMode { single, multiple, range }

enum CalendarReason { itemPress, imperative }

enum CalendarNavigationReason {
  monthSelect,
  yearSelect,
  previousPress,
  nextPress,
  listNavigation,
  itemPress,
  focusIn,
  imperative,
}

enum CalendarAnchorReason { itemPress, escapeKey, imperative }

enum CalendarKey { left, right, up, down, home, end, pageUp, pageDown }

/// Dates use UTC midnight as a civil-date representation, independent of DST.
DateTime civilDate(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

/// The civil date at an instant, in an IANA zone or the local device zone.
DateTime calendarToday({String? timeZone, DateTime? instant}) {
  final now = instant ?? DateTime.now();
  return civilDate(
    timeZone == null ? now.toLocal() : inCalendarZone(now, timeZone),
  );
}

String isoDay(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
DateTime? parseCivilDate(String text) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) return null;
  final d = DateTime.tryParse('${text}T00:00:00Z');
  return d != null && d.year > 0 && isoDay(d) == text ? d : null;
}

bool sameCalendarSelection(List<DateTime> left, List<DateTime> right) =>
    left.length == right.length &&
    left.indexed.every((entry) => entry.$2 == right[entry.$1]);

DateTime shiftCalendarMonth(DateTime value, int delta) {
  final last = DateTime.utc(value.year, value.month + delta + 1, 0);
  return DateTime.utc(last.year, last.month, value.day.clamp(1, last.day));
}

/// A rule naming dates, like the dates a calendar shouldn't let anyone pick.
/// Pass several to [matchesDate], or [dateMatchers] as `unavailable`.
final class DateMatcher {
  DateMatcher._(this._matches);

  /// One date.
  factory DateMatcher.date(DateTime date) {
    final day = civilDate(date);
    return DateMatcher._((d) => d == day);
  }

  /// The dates from [from] to [to], inclusive.
  factory DateMatcher.range(DateTime from, DateTime to) {
    final start = civilDate(from), end = civilDate(to);
    return DateMatcher._((d) => !d.isBefore(start) && !d.isAfter(end));
  }

  /// The dates on these weekdays, where 0 is Sunday and 6 is Saturday.
  factory DateMatcher.weekdays(Iterable<int> weekdays) {
    final days = weekdays.toSet();
    return DateMatcher._((d) => days.contains(d.weekday % 7));
  }

  /// The dates before [date].
  factory DateMatcher.before(DateTime date) {
    final day = civilDate(date);
    return DateMatcher._((d) => d.isBefore(day));
  }

  /// The dates after [date].
  factory DateMatcher.after(DateTime date) {
    final day = civilDate(date);
    return DateMatcher._((d) => d.isAfter(day));
  }

  /// The dates [test] accepts.
  factory DateMatcher.where(bool Function(DateTime date) test) = DateMatcher._;

  final bool Function(DateTime) _matches;
  bool matches(DateTime date) => _matches(civilDate(date));
}

/// Whether [date] is one of the dates [matchers] name.
bool matchesDate(DateTime date, Iterable<DateMatcher>? matchers) =>
    matchers?.any((matcher) => matcher.matches(date)) ?? false;

/// A predicate for `unavailable` from [matchers].
bool Function(DateTime) dateMatchers(Iterable<DateMatcher> matchers) {
  final list = List.of(matchers);
  return (date) => matchesDate(date, list);
}

class CalendarController with ControllerNotifications {
  CalendarController({
    this.mode = CalendarMode.single,
    DateTime? today,
    String? timeZone,
    DateTime? initialMonth,
    Iterable<DateTime> initial = const [],
    DateTime? min,
    DateTime? max,
    this.unavailable,
    this.disabled = false,
    this.readOnly = false,
    this.deselectable = false,
    int? weekStartsOn,
    int months = 1,
    this.pageBy = CalendarPageBy.month,
    this.locale,
    this.monthFormat = CalendarNameFormat.long,
    this.weekdayFormat = CalendarNameFormat.short,
    this.fixedWeeks = false,
    this.showOutsideDays = true,
    this.minDays = 1,
    this.maxDays,
    this.allowUnavailable = false,
    this.controlled = false,
    this.controlledMonth = false,
    this.onFocusedChange,
    this.onMonthChange,
    this.onAnchorChange,
    this.onChange,
  }) : months = months < 1 ? 1 : months,
       todayFromClock = today == null,
       today = today == null
           ? calendarToday(timeZone: timeZone)
           : civilDate(today),
       min = min == null ? null : civilDate(min),
       max = max == null ? null : civilDate(max) {
    _configuredWeekStart = weekStartsOn;
    _updateLocale();
    if (this.min != null && this.max != null && this.min!.isAfter(this.max!) ||
        this.weekStartsOn < 0 ||
        this.weekStartsOn > 6 ||
        minDays < 1 ||
        maxDays != null && maxDays! < minDays) {
      throw ArgumentError('Invalid calendar bounds.');
    }
    _value = _normalize(initial);
    final preferred = _bound(_value.firstOrNull ?? this.today);
    _focused = _bound(
      initialMonth == null || sameMonth(initialMonth, preferred)
          ? preferred
          : DateTime.utc(initialMonth.year, initialMonth.month),
    );
  }
  final CalendarMode mode;
  final bool controlled, controlledMonth;
  final void Function(
    ValueChange<DateTime, CalendarNavigationReason>,
  )? onFocusedChange,
      onMonthChange;
  final void Function(ValueChange<DateTime?, CalendarAnchorReason>)?
  onAnchorChange;
  final int months;
  final String? locale;
  final CalendarNameFormat monthFormat;
  final CalendarWeekdayFormat weekdayFormat;
  final CalendarPageBy pageBy;
  final DateTime today;

  /// Whether [today] came from this machine's clock rather than the caller.
  /// A server's clock may be on another day than the page's, so server
  /// markup leaves such a today for the client to mark.
  final bool todayFromClock;
  final DateTime? min, max;
  late final int? _configuredWeekStart;
  String? _inheritedLocale;
  String? get effectiveLocale => locale ?? _inheritedLocale;
  late int _weekStartsOn;
  int get weekStartsOn => _weekStartsOn;

  /// Supplies the language around a mounted calendar or date picker.
  void setInheritedLocale(String? language) {
    if (locale != null || _inheritedLocale == language) return;
    _inheritedLocale = language;
    _updateLocale();
    notifyListeners();
  }

  void _updateLocale() {
    _labels = null;
    _weekStartsOn =
        _configuredWeekStart ?? firstDayOfWeek(effectiveLocale ?? 'en-US');
  }

  final int minDays;
  final int? maxDays;
  final bool disabled,
      readOnly,
      deselectable,
      fixedWeeks,
      showOutsideDays,
      allowUnavailable;
  final bool Function(DateTime)? unavailable;
  final void Function(ValueChange<List<DateTime>, CalendarReason>)? onChange;
  late List<DateTime> _value;
  late DateTime _focused;
  late DateTime _month = _boundMonth(_focused);
  DateTime _boundMonth(DateTime candidate) {
    var first = DateTime.utc(candidate.year, candidate.month);
    if (max case final last?) {
      final latest = DateTime.utc(last.year, last.month - months + 1);
      if (first.isAfter(latest)) first = latest;
    }
    if (min case final earliest?) {
      final start = DateTime.utc(earliest.year, earliest.month);
      if (first.isBefore(start)) first = start;
    }
    return first;
  }

  DateTime? _anchor, _previewEnd;
  DateTime? get anchor => _anchor;
  DateTime get focused => _focused;
  DateTime get month => _month;
  DateTime monthAt(int index) => _monthFrom(month, index);
  static DateTime _monthFrom(DateTime month, int index) =>
      DateTime.utc(month.year, month.month + index);
  bool showsMonth(DateTime date) =>
      !date.isBefore(month) && date.isBefore(monthAt(months));

  /// The day that receives initial focus in the displayed months.
  DateTime get preferredDay => _preferredDay(withToday: true);

  /// The tab stop server markup gives: the selection, else the first date
  /// that can be picked, leaving a [todayFromClock] today to the client.
  DateTime get serverTabStop => todayFromClock && value.isEmpty
      ? _preferredDay(withToday: false)
      : focused;

  DateTime _preferredDay({required bool withToday}) {
    for (final day in [...value, if (withToday) today]) {
      if (showsMonth(day) && isPickable(day)) return day;
    }
    final first = _bound(month), end = monthAt(months);
    for (
      var day = first;
      day.isBefore(end);
      day = day.add(const Duration(days: 1))
    ) {
      if (isPickable(day)) return day;
    }
    return first;
  }

  bool showsCell(DateTime day, DateTime gridMonth) =>
      sameMonth(day, gridMonth) || showOutsideDays && !showsMonth(day);
  CalendarLabels? _labels;
  CalendarLabels get labels => _labels ??= CalendarLabels.localized(
    effectiveLocale ?? 'en-US',
    monthFormat: monthFormat,
    weekdayFormat: weekdayFormat,
  );

  int choiceValue(CalendarChoice kind) =>
      kind == CalendarChoice.month ? month.month : month.year;
  List<SelectOption> choices(CalendarChoice kind, {CalendarLabels? labels}) {
    final names = labels ?? this.labels;
    if (kind == CalendarChoice.month) {
      return [
        for (var i = 1; i <= 12; i++)
          SelectOption(
            '$i',
            names.months[i - 1],
            disabled:
                min != null && month.year == min!.year && i < min!.month ||
                max != null && month.year == max!.year && i > max!.month,
          ),
      ];
    }
    final from = min?.year ?? (month.year - 10).clamp(1, 9999);
    final to = max?.year ?? (month.year + 10).clamp(1, 9999);
    return [for (var y = from; y <= to; y++) SelectOption('$y', names.year(y))];
  }

  bool choosePeriod(CalendarChoice kind, int picked) {
    if (disabled ||
        picked < 1 ||
        (kind == CalendarChoice.month ? picked > 12 : picked > 9999)) {
      return false;
    }
    final month = _latestMonth.value;
    return setMonth(
      DateTime.utc(
        kind == CalendarChoice.month ? month.year : picked,
        kind == CalendarChoice.month ? picked : month.month,
      ),
      reason: kind == CalendarChoice.month
          ? CalendarNavigationReason.monthSelect
          : CalendarNavigationReason.yearSelect,
    );
  }

  List<DateTime> get value => _value;

  static bool sameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;
  DateTime _bound(DateTime d) => min != null && d.isBefore(min!)
      ? min!
      : max != null && d.isAfter(max!)
      ? max!
      : d;
  List<DateTime> _normalize(Iterable<DateTime> raw) {
    final days = raw.map(civilDate).toList()..sort();
    return List.unmodifiable(switch (mode) {
      CalendarMode.single => days.take(1),
      CalendarMode.multiple => days.toSet(),
      CalendarMode.range => days.length == 2 ? days : <DateTime>[],
    });
  }

  bool allowsSelection(List<DateTime> next) {
    if (next.isEmpty) return true;
    if (mode == CalendarMode.single && next.length != 1 ||
        mode == CalendarMode.range &&
            (next.length != 2 || next.last.isBefore(next.first))) {
      return false;
    }
    for (final day in next) {
      if (min != null && day.isBefore(min!) ||
          max != null && day.isAfter(max!) ||
          unavailable?.call(day) == true) {
        return false;
      }
    }
    if (mode == CalendarMode.range) {
      final length = next.last.difference(next.first).inDays + 1;
      if (length < minDays || maxDays != null && length > maxDays!) {
        return false;
      }
      if (!allowUnavailable && unavailable != null) {
        for (
          var day = next.first;
          day.isBefore(next.last);
          day = day.add(const Duration(days: 1))
        ) {
          if (unavailable!(day)) return false;
        }
      }
    }
    return true;
  }

  /// The most days a range that an agent names can span, unless [maxDays] says
  /// it. A person's own range has no such limit.
  static const _agentSpan = 3660;

  /// Why an agent's [step] can't set the range it names on the control called
  /// [name], or null while it can.
  String? agentLimit(AgentStep step, String name) {
    if (mode != CalendarMode.range ||
        maxDays != null ||
        step.action != 'setValue') {
      return null;
    }
    final days = [
      if (step.arguments.firstOrNull case final List<Object?> items)
        for (final item in items)
          if (item is String) ?parseCivilDate(item),
    ];
    if (days.length != 2 ||
        days.last.difference(days.first).inDays.abs() < _agentSpan) {
      return null;
    }
    return 'An agent can set a range of up to $_agentSpan days on $name. '
        'Choose a shorter one, or let a person pick it.';
  }

  bool _writeAgentSelection(
    Object? raw,
    bool Function(Iterable<DateTime>) write,
  ) {
    if (disabled || readOnly) return false;
    final items = raw == null
        ? const []
        : raw is List
        ? raw
        : mode == CalendarMode.single && raw is String
        ? [raw]
        : null;
    if (items == null || items.any((item) => item is! String)) return false;
    final parsed = items.cast<String>().map(parseCivilDate).toList();
    if (parsed.contains(null)) return false;
    final days = parsed.cast<DateTime>();
    if (!allowsSelection(days)) return false;
    final expected = _normalize(days);
    bool applied() =>
        value.length == expected.length &&
        expected.indexed.every((e) => e.$2 == value[e.$1]);
    return applied() || write(days) && applied();
  }

  Map<String, AgentMethod> agentActions(
    bool Function(Iterable<DateTime>) write,
  ) => {
    'setValue': (args) {
      return args.length == 1 && _writeAgentSelection(args.single, write);
    },
    'setMonth': (args) {
      if (disabled || args.length != 1 || args.single is! String) return false;
      final date = parseCivilDate('${args.single}-01');
      return date != null &&
          date == _boundMonth(date) &&
          (month == date || setMonth(date) && month == date);
    },
    for (final (name, delta) in [('previous', -1), ('next', 1)])
      name: (args) {
        if (args.isNotEmpty || !canPage(delta)) return false;
        final old = month;
        page(delta);
        return month != old;
      },
  };

  void bindObservation(
    ValueObservationBinding<List<String>> binding,
    ObservationRegistry? registry, {
    String? label,
  }) {
    binding.bind(
      registry,
      this,
      component: 'calendar',
      key: 'value',
      action: 'setValue',
      label: label,
      locked: () => disabled || readOnly,
      read: () => value.map(isoDay).toList(),
      write: (v) => _writeAgentSelection(v, setValue),
      limits: (step, name, _) => agentLimit(step, name),
      extraActions: () => agentActions(setValue),
    );
  }

  /// The range drawn in the grid, including a valid uncommitted preview.
  ({DateTime start, DateTime end})? get shownRange {
    if (mode != CalendarMode.range) return null;
    final start = anchor;
    if (start == null) {
      return value.length == 2 ? (start: value.first, end: value.last) : null;
    }
    final end = _previewEnd ?? start;
    return end.isBefore(start)
        ? (start: end, end: start)
        : (start: start, end: end);
  }

  bool isSelected(DateTime day) => switch (shownRange) {
    final range? => !day.isBefore(range.start) && !day.isAfter(range.end),
    null => value.contains(day),
  };

  bool _updatePreview(DateTime date) {
    if (anchor == null) return false;
    final day = civilDate(date);
    final next = day != anchor && isPickable(day) ? day : null;
    if (next == _previewEnd) return false;
    _previewEnd = next;
    return true;
  }

  void previewRangeTo(DateTime day) {
    if (_updatePreview(day)) notifyListeners();
  }

  /// The pointer left the days: a range being picked previews to the
  /// focused day again, as the keyboard would.
  void previewFocused() => previewRangeTo(focused);

  bool inBounds(DateTime date) {
    final day = civilDate(date);
    return day == _bound(day);
  }

  bool isAvailable(DateTime day) =>
      !disabled && inBounds(day) && unavailable?.call(day) != true;

  /// Whether [day] can be pressed now: a range being picked takes only an
  /// end its rules allow, besides its own start.
  bool isPickable(DateTime day) {
    if (!isAvailable(day)) return false;
    final anchor = _anchor;
    return anchor == null || day == anchor || allowsRangeTo(day);
  }

  /// Whether the range from the anchor to [day] keeps to the range rules.
  bool allowsRangeTo(DateTime day) {
    final anchor = _anchor;
    if (anchor == null) return false;
    final start = anchor.isBefore(day) ? anchor : day;
    final end = anchor.isBefore(day) ? day : anchor;
    final count = end.difference(start).inDays + 1;
    if (count < minDays || maxDays != null && count > maxDays!) return false;
    if (!allowUnavailable && unavailable != null) {
      for (var d = start; !d.isAfter(end); d = d.add(const Duration(days: 1))) {
        if (unavailable!(d)) return false;
      }
    }
    return true;
  }

  List<DateTime> get grid => gridAt(0);
  List<DateTime> gridAt(int index) {
    RangeError.checkValueInInterval(index, 0, months - 1);
    final first = monthAt(index);
    final offset = (first.weekday - weekStartsOn) % 7;
    final days = DateTime.utc(first.year, first.month + 1, 0).day;
    final count = fixedWeeks ? 42 : ((offset + days + 6) ~/ 7) * 7;
    return List.generate(
      count,
      (i) => DateTime.utc(first.year, first.month, i + 1 - offset),
    );
  }

  final _monthRequest = ChangeRequest();
  final _valueRequest = SupersedingChangeRequest<List<DateTime>>(
    sameCalendarSelection,
  );

  late final _latestMonth = LatestValue<DateTime>(() => _month);
  late final _latestValue = LatestValue<List<DateTime>>(() => _value);

  bool _requestMonth(DateTime next, CalendarNavigationReason reason) {
    if (_latestMonth.value == next) return month == next;
    final event = ValueChange(next, reason);
    return _monthRequest.run(
          () {
            onMonthChange?.call(event);
            return !event.cancelled;
          },
          () {
            if (controlledMonth) {
              _latestMonth.ask(next);
            } else {
              _month = next;
            }
          },
        ) &&
        month == next;
  }

  void syncMonth(DateTime date) {
    final next = _boundMonth(date);
    _monthRequest.sync(() {
      _latestMonth.clear();
      if (month == next) return;
      _month = next;
      _settleFocus();
      notifyListeners();
    });
  }

  bool setMonth(
    DateTime date, {
    CalendarNavigationReason reason = CalendarNavigationReason.imperative,
  }) {
    final next = _boundMonth(date), previousFocus = focused;
    if (next == _latestMonth.value || !_requestMonth(next, reason)) {
      return false;
    }
    if (focused == previousFocus) _settleFocus();
    if (reason == CalendarNavigationReason.listNavigation) {
      _updatePreview(focused);
    }
    notifyListeners();
    return true;
  }

  /// A focused day the months turned away from gives the tab stop to the
  /// preferred day of the months shown.
  void _settleFocus() {
    if (!showsMonth(focused)) _focused = preferredDay;
  }

  bool focus(
    DateTime date, {
    CalendarNavigationReason reason = CalendarNavigationReason.imperative,
  }) {
    final next = _bound(civilDate(date));
    if (disabled || _focused == next) return false;
    final request = ValueChange(next, reason);
    onFocusedChange?.call(request);
    if (request.cancelled) return false;
    final month = _latestMonth.value;
    var first = month;
    if (next.isBefore(month) || !next.isBefore(_monthFrom(month, months))) {
      final offset = (next.year - month.year) * 12 + next.month - month.month;
      first = _boundMonth(
        pageBy == CalendarPageBy.page
            ? _monthFrom(month, (offset / months).floor() * months)
            : next.isBefore(month)
            ? next
            : DateTime.utc(next.year, next.month - months + 1),
      );
    }
    if (!_requestMonth(first, reason)) return false;
    _focused = next;
    if (reason == CalendarNavigationReason.listNavigation) _updatePreview(next);
    notifyListeners();
    return true;
  }

  int get _pageSize => pageBy == CalendarPageBy.page ? months : 1;
  bool canPage(int delta) => _canPage(delta, month);
  bool _canPage(int delta, DateTime month) {
    if (disabled || delta == 0) return false;
    if (delta > 0 &&
        max != null &&
        !_monthFrom(
          month,
          months,
        ).isBefore(DateTime.utc(max!.year, max!.month + 1))) {
      return false;
    }
    if (delta < 0 &&
        min != null &&
        !month.isAfter(DateTime.utc(min!.year, min!.month))) {
      return false;
    }
    return true;
  }

  void page(int delta, {CalendarNavigationReason? reason}) {
    final month = _latestMonth.value;
    if (!_canPage(delta, month)) return;
    setMonth(
      _monthFrom(month, delta * _pageSize),
      reason:
          reason ??
          (delta < 0
              ? CalendarNavigationReason.previousPress
              : CalendarNavigationReason.nextPress),
    );
  }

  void move(CalendarKey key, {bool rtl = false, bool shift = false}) {
    final offset = (focused.weekday - weekStartsOn) % 7;
    final days = switch (key) {
      CalendarKey.left => rtl ? 1 : -1,
      CalendarKey.right => rtl ? -1 : 1,
      CalendarKey.up => -7,
      CalendarKey.down => 7,
      CalendarKey.home => -offset,
      CalendarKey.end => 6 - offset,
      _ => 0,
    };
    if (key == CalendarKey.pageUp || key == CalendarKey.pageDown) {
      final months = shift ? 12 : 1;
      focus(
        shiftCalendarMonth(
          focused,
          key == CalendarKey.pageUp ? -months : months,
        ),
        reason: CalendarNavigationReason.listNavigation,
      );
    } else {
      focus(
        focused.add(Duration(days: days)),
        reason: CalendarNavigationReason.listNavigation,
      );
    }
  }

  bool _allowsAnchor(DateTime? next, CalendarAnchorReason reason) {
    final event = ValueChange<DateTime?, CalendarAnchorReason>(next, reason);
    onAnchorChange?.call(event);
    return !event.cancelled;
  }

  bool setRangeAnchor(
    DateTime? date, {
    CalendarAnchorReason reason = CalendarAnchorReason.imperative,
  }) {
    final day = date == null ? null : civilDate(date);
    if (mode != CalendarMode.range ||
        day == _anchor ||
        day != null && (readOnly || !isAvailable(day)) ||
        !_allowsAnchor(day, reason)) {
      return false;
    }
    _anchor = day;
    _previewEnd = null;
    notifyListeners();
    return true;
  }

  bool cancelRange() =>
      setRangeAnchor(null, reason: CalendarAnchorReason.escapeKey);

  bool setValue(
    Iterable<DateTime> raw, {
    CalendarReason reason = CalendarReason.imperative,
  }) {
    final next = _normalize(raw);
    final accepted = _valueRequest.run(
      next,
      () {
        if (_anchor != null &&
            !_allowsAnchor(
              null,
              reason == CalendarReason.itemPress
                  ? CalendarAnchorReason.itemPress
                  : CalendarAnchorReason.imperative,
            )) {
          return false;
        }
        final change = ValueChange(next, reason);
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlled) {
          _latestValue.ask(next);
        } else {
          _value = next;
        }
        _anchor = null;
        _previewEnd = null;
      },
      unchanged:
          _anchor == null && sameCalendarSelection(_latestValue.value, next),
    );
    if (accepted) notifyListeners();
    return accepted;
  }

  void syncValue(Iterable<DateTime> raw) {
    final next = _normalize(raw);
    _valueRequest.sync(() {
      _latestValue.clear();
      _value = next;
      _anchor = null;
      _previewEnd = null;
      notifyListeners();
    });
  }

  bool press(DateTime date) {
    final day = civilDate(date);
    if (disabled || !inBounds(day)) return false;
    if (day != focused &&
        !focus(day, reason: CalendarNavigationReason.itemPress)) {
      return false;
    }
    if (readOnly || !isPickable(day)) return false;
    if (mode == CalendarMode.range && anchor == null) {
      return setRangeAnchor(day, reason: CalendarAnchorReason.itemPress);
    }
    // An end the rules refuse keeps the range's start.
    if (mode == CalendarMode.range && !allowsRangeTo(day)) return false;
    final latest = _latestValue.value;
    final next = switch (mode) {
      CalendarMode.single =>
        deselectable && latest.contains(day) ? <DateTime>[] : [day],
      CalendarMode.multiple =>
        latest.contains(day) ? latest.where((d) => d != day) : [...latest, day],
      CalendarMode.range => [anchor!, day],
    };
    return setValue(next, reason: CalendarReason.itemPress);
  }
}

String _calendarLocale(String locale) {
  initializeDateFormatting();
  // Dart intl looks up Gregorian display symbols by base locale.
  final base = locale
      .replaceAll('_', '-')
      .split(RegExp('-u-', caseSensitive: false))
      .first;
  return Intl.verifiedLocale(
    base,
    DateFormat.localeExists,
    onFailure: (_) => 'en',
  )!;
}

class CalendarLabels {
  const CalendarLabels({
    this.weekdays = const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
    this.months = const [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ],
    this.locale,
    this.dateFormat,
    this.monthFormat = CalendarNameFormat.long,
    this.previous = 'Previous month',
    this.next = 'Next month',
  });
  factory CalendarLabels.localized(
    String locale, {
    CalendarNameFormat monthFormat = CalendarNameFormat.long,
    CalendarWeekdayFormat weekdayFormat = CalendarNameFormat.short,
    String previous = 'Previous month',
    String next = 'Next month',
  }) {
    final resolved = _calendarLocale(locale);
    final dateFormat = DateTextFormat(locale);
    return CalendarLabels(
      locale: resolved,
      monthFormat: monthFormat,
      dateFormat: dateFormat,
      weekdays: dateFormat.weekdayNames(weekdayFormat),
      months: dateFormat.monthNames(monthFormat),
      previous: previous,
      next: next,
    );
  }
  final DateTextFormat? dateFormat;
  String weekdayName(int index) =>
      (dateFormat?.weekdayNames(CalendarNameFormat.long) ?? weekdays)[index];
  final String? locale;
  final CalendarNameFormat monthFormat;
  String year(int y) {
    final format = dateFormat;
    if (format != null && y >= 1 && y <= 9999) return format.formatYear(y);
    return locale == null ? '$y' : DateFormat.y(locale).format(DateTime.utc(y));
  }

  final List<String> weekdays, months;
  final String previous, next;
  String heading(DateTime start, DateTime end) {
    if (CalendarController.sameMonth(start, end)) return month(start);
    return dateFormat?.formatMonthRange(start, end, monthFormat) ??
        '${month(start)} – ${month(end)}';
  }

  String gridMonth(DateTime day) =>
      dateFormat?.formatMonth(day, CalendarNameFormat.long) ?? month(day);
  String month(DateTime day) =>
      dateFormat?.formatMonth(day, monthFormat) ??
      (locale == null
          ? '${months[day.month - 1]} ${day.year}'
          : switch (monthFormat) {
              CalendarNameFormat.long => DateFormat.yMMMM(locale).format(day),
              CalendarNameFormat.short => DateFormat.yMMM(locale).format(day),
              CalendarNameFormat.narrow =>
                DateFormat.yMMMM(locale)
                    .format(day)
                    .replaceFirst(
                      DateFormat.MMMM(locale).format(day),
                      months[day.month - 1],
                    ),
            });
  String dayNumber(DateTime day) =>
      dateFormat?.formatDayNumber(day.day) ??
      (locale == null
          ? '${day.day}'
          : NumberFormat.decimalPattern(locale).format(day.day));
  String day(DateTime day) =>
      dateFormat?.formatLong(day) ??
      (locale != null
          ? DateFormat.yMMMMEEEEd(locale).format(day)
          : '${weekdays[day.weekday % 7]}, ${months[day.month - 1]} ${day.day}, ${day.year}');
}
