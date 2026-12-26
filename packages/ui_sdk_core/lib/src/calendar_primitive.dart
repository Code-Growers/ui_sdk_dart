part of 'calendar.dart';

class SdkCalendarOptions {
  /// Renders [controller]'s selection, month and settings.
  const SdkCalendarOptions({required CalendarController this.controller})
    : mode = CalendarMode.single,
      value = null,
      defaultValue = const [],
      onValueChange = null,
      month = null,
      defaultMonth = null,
      onMonthChange = null,
      onFocusedChange = null,
      onAnchorChange = null,
      min = null,
      max = null,
      unavailable = null,
      disabled = false,
      readOnly = false,
      deselectable = false,
      months = 1,
      pageBy = CalendarPageBy.month,
      locale = null,
      weekStartsOn = null,
      weekdayFormat = CalendarNameFormat.short,
      monthFormat = CalendarNameFormat.long,
      fixedWeeks = false,
      showOutsideDays = true,
      today = null,
      timeZone = null,
      minDays = 1,
      maxDays = null,
      allowUnavailable = false;

  /// Creates a calendar for each mount. Supplying [value] or [month] gives
  /// ownership of the selection or displayed month to the caller.
  const SdkCalendarOptions.declarative({
    this.mode = CalendarMode.single,
    this.value,
    this.defaultValue = const [],
    this.onValueChange,
    this.month,
    this.defaultMonth,
    this.onMonthChange,
    this.onFocusedChange,
    this.onAnchorChange,
    this.min,
    this.max,
    this.unavailable,
    this.disabled = false,
    this.readOnly = false,
    this.deselectable = false,
    this.months = 1,
    this.pageBy = CalendarPageBy.month,
    this.locale,
    this.weekStartsOn,
    this.weekdayFormat = CalendarNameFormat.short,
    this.monthFormat = CalendarNameFormat.long,
    this.fixedWeeks = false,
    this.showOutsideDays = true,
    this.today,
    this.timeZone,
    this.minDays = 1,
    this.maxDays,
    this.allowUnavailable = false,
  }) : controller = null;

  final CalendarController? controller;
  final CalendarMode mode;
  final List<DateTime>? value;
  final List<DateTime> defaultValue;
  final void Function(ValueChange<List<DateTime>, CalendarReason>)?
  onValueChange;
  final DateTime? month, defaultMonth;
  final void Function(
    ValueChange<DateTime, CalendarNavigationReason>,
  )? onMonthChange,
      onFocusedChange;
  final void Function(ValueChange<DateTime?, CalendarAnchorReason>)?
  onAnchorChange;
  final DateTime? min, max, today;
  final bool Function(DateTime)? unavailable;
  final bool disabled,
      readOnly,
      deselectable,
      fixedWeeks,
      showOutsideDays,
      allowUnavailable;
  final int months, minDays;
  final int? weekStartsOn, maxDays;
  final CalendarPageBy pageBy;
  final String? locale, timeZone;
  final CalendarWeekdayFormat weekdayFormat;
  final CalendarNameFormat monthFormat;

  /// Whether a calendar built from [other] lays out its grids differently.
  bool _differsInLayout(SdkCalendarOptions other) =>
      mode != other.mode ||
      min != other.min ||
      max != other.max ||
      months != other.months ||
      pageBy != other.pageBy ||
      locale != other.locale ||
      weekStartsOn != other.weekStartsOn ||
      weekdayFormat != other.weekdayFormat ||
      monthFormat != other.monthFormat ||
      today != other.today ||
      timeZone != other.timeZone;
}

/// A calendar owned by a declarative mount. Its callbacks, flags and
/// availability follow the current options.
class _OwnedCalendar extends CalendarController {
  _OwnedCalendar(
    this._api,
    SdkCalendarOptions o, {
    required Iterable<DateTime> initial,
    DateTime? initialMonth,
  }) : super(
         mode: o.mode,
         today: o.today,
         timeZone: o.timeZone,
         initialMonth: initialMonth,
         initial: initial,
         min: o.min,
         max: o.max,
         weekStartsOn: o.weekStartsOn,
         months: o.months,
         pageBy: o.pageBy,
         locale: o.locale,
         monthFormat: o.monthFormat,
         weekdayFormat: o.weekdayFormat,
       );
  final CalendarApi _api;
  SdkCalendarOptions get _o => _api._context.options;
  @override
  bool get controlled => _o.value != null;
  @override
  bool get controlledMonth => _o.month != null;
  @override
  bool get disabled => _o.disabled;
  @override
  bool get readOnly => _o.readOnly;
  @override
  bool get deselectable => _o.deselectable;
  @override
  bool get fixedWeeks => _o.fixedWeeks;
  @override
  bool get showOutsideDays => _o.showOutsideDays;
  @override
  bool get allowUnavailable => _o.allowUnavailable;
  @override
  int get minDays => _o.minDays;
  @override
  int? get maxDays => _o.maxDays;
  @override
  bool Function(DateTime)? get unavailable => _o.unavailable;
  @override
  void Function(ValueChange<List<DateTime>, CalendarReason>)? get onChange =>
      _o.onValueChange;
  @override
  void Function(ValueChange<DateTime, CalendarNavigationReason>)?
  get onMonthChange => _o.onMonthChange;
  @override
  void Function(ValueChange<DateTime, CalendarNavigationReason>)?
  get onFocusedChange => _o.onFocusedChange;
  @override
  void Function(ValueChange<DateTime?, CalendarAnchorReason>)?
  get onAnchorChange => _o.onAnchorChange;
}

/// A day cell. [offset] is the index of the grid that renders it.
class CalendarDayProps {
  const CalendarDayProps(this.date, {this.offset = 0});
  final DateTime date;
  final int offset;
}

/// [focused] is the day with the tab stop, and [anchor] a range's start
/// while its end is being picked.
typedef CalendarRootState = ({
  CalendarMode mode,
  List<DateTime> value,
  bool disabled,
  bool readOnly,
  DateTime focused,
  DateTime? anchor,
});

/// [month] is the first month shown, to format the heading yourself.
typedef CalendarHeadingState = ({String text, DateTime month});

/// The previous or next page button.
typedef CalendarPageState = ({
  String label,
  bool disabled,
  void Function() press,
});

/// A month or year select. [choose] returns whether the calendar moved.
typedef CalendarSelectState = ({
  int value,
  List<SelectOption> options,
  bool disabled,
  bool Function(int picked) choose,
});

/// A month's grid. Call [leave] when the pointer leaves its days: a range
/// being picked previews to the focused day again.
typedef CalendarGridState = ({
  DateTime month,
  String label,
  List<List<DateTime>> weeks,
  bool multiselectable,
  bool readOnly,
  void Function() leave,
});

/// A weekday column header. [index] is the position from the week start.
typedef CalendarWeekdayState = ({int weekday, String label, String name});
typedef CalendarWeekdaysState = ({List<int> positions});

/// One day button. Call [didFocus] when the element receives focus,
/// [navigate] for arrow, Home, End and Page keys, and [press] for a click,
/// Enter or Space. [hover] previews a range end, and [cancel] handles Escape.
/// Bind the day part to its focusable button, so the renderer can focus it.
typedef CalendarDayState = ({
  String label,
  String text,
  bool visible,
  bool tabStop,
  bool selected,
  bool pickable,
  bool disabled,
  bool unavailable,
  bool today,
  bool outside,
  bool anchor,
  bool rangeStart,
  bool rangeEnd,
  bool rangeMiddle,
  bool preview,
  bool Function() press,
  void Function(CalendarKey key, {bool rtl, bool shift}) navigate,
  void Function() didFocus,
  void Function() hover,
  bool Function() cancel,
});
typedef CalendarParts = ({
  PrimitiveSlot<void, CalendarRootState> root,
  PrimitiveSlot<void, CalendarHeadingState> heading,
  PrimitiveSlot<void, CalendarPageState> previous,
  PrimitiveSlot<void, CalendarPageState> next,
  PrimitiveSlot<void, CalendarSelectState> monthSelect,
  PrimitiveSlot<void, CalendarSelectState> yearSelect,
  PrimitiveSlot<int, CalendarGridState> grid,
  PrimitiveSlot<void, CalendarWeekdaysState> weekdays,
  PrimitiveSlot<int, CalendarWeekdayState> weekday,
  PrimitiveSlot<void, ()> week,
  PrimitiveSlot<CalendarDayProps, CalendarDayState> day,
});

List<String> _isoDays(List<DateTime> days) =>
    List.unmodifiable(days.map(isoDay));

class CalendarApi {
  CalendarApi._(this._context) {
    SdkCalendarOptions? previous;
    void Function()? detach;
    void sync() {
      if (!_context.setState(_isoDays(controller.value))) {
        _context.notifyListeners();
      }
    }

    void attach(CalendarController next) {
      detach?.call();
      _controller = next;
      detach = _context.listenTo(next, sync);
    }

    void bind(SdkCalendarOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        if (!identical(old?.controller, supplied)) {
          attach(supplied);
          sync();
        }
        return;
      }
      if (old == null ||
          old.controller != null ||
          old._differsInLayout(options)) {
        final current = old == null ? null : controller;
        attach(
          _OwnedCalendar(
            this,
            options,
            initial: options.value ?? current?.value ?? options.defaultValue,
            initialMonth:
                options.month ?? current?.month ?? options.defaultMonth,
          ),
        );
        sync();
        return;
      }
      if (options.value case final value?) controller.syncValue(value);
      if (options.month case final month?) controller.syncMonth(month);
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      detach?.call();
      _focus = null;
    });
  }

  final PrimitiveContext<SdkCalendarOptions, List<String>> _context;
  late CalendarController _controller;
  void Function(DateTime day)? _focus;
  CalendarController get controller => _controller;

  List<DateTime> get value => controller.value;
  bool get disabled => controller.disabled || _context.formDisabled;

  /// The renderer moves focus to the day button for this date. Calls arrive
  /// before the calendar rebuilds, so the renderer waits for the next frame.
  void bindFocusHandler(void Function(DateTime day) focus) {
    if (_context.mounted) _focus = focus;
  }

  void _restoreFocus() {
    if (_context.mounted) _focus?.call(controller.focused);
  }

  /// Moves focus to [day], or to the focused day.
  void focus([DateTime? day]) {
    if (!_context.mounted) return;
    if (day != null) {
      controller.focus(day);
    }
    _restoreFocus();
  }

  /// Selects [next], when people could pick it: the calendar isn't disabled
  /// or read-only, and every date and a range's length keep to the rules.
  bool setValue(Iterable<DateTime> next) {
    final days = next.map(civilDate).toList()..sort();
    return _context.mounted &&
        !controller.disabled &&
        !controller.readOnly &&
        controller.allowsSelection(days) &&
        controller.setValue(days);
  }

  /// Shows the previous or next page of months.
  void page(int delta) {
    if (_context.mounted) controller.page(delta);
  }

  late final _resolve = CalendarPartResolver(
    () => controller,
    () => _context.mounted,
    _restoreFocus,
    formDisabled: () => _context.formDisabled,
  );

  Map<String, AgentMethod> _actions() => disabled || controller.readOnly
      ? const {}
      : controller.agentActions(controller.setValue);
}

/// Resolves the calendar slots for any primitive that embeds a calendar.
class CalendarPartResolver {
  CalendarPartResolver(
    this._controller,
    this._mounted,
    this._restoreFocus, {
    bool Function()? formDisabled,
  }) : _formDisabled = formDisabled;

  final CalendarController Function() _controller;
  final bool Function()? _formDisabled;
  bool get _disabled => controller.disabled || _formDisabled?.call() == true;
  final bool Function() _mounted;
  final void Function() _restoreFocus;
  CalendarController get controller => _controller();

  CalendarHeadingState heading() => (
    text: controller.labels.heading(
      controller.month,
      controller.monthAt(controller.months - 1),
    ),
    month: controller.month,
  );

  CalendarPageState page(int delta) => (
    label: delta < 0 ? controller.labels.previous : controller.labels.next,
    disabled: _disabled || !controller.canPage(delta),
    press: () {
      if (_mounted() && !_disabled) controller.page(delta);
    },
  );

  CalendarSelectState select(CalendarChoice kind) => (
    value: controller.choiceValue(kind),
    options: controller.choices(kind),
    disabled: _disabled,
    choose: (picked) =>
        _mounted() && !_disabled && controller.choosePeriod(kind, picked),
  );

  CalendarGridState grid(int offset) {
    final c = controller;
    final days = c.gridAt(offset.clamp(0, c.months - 1));
    final month = c.monthAt(offset.clamp(0, c.months - 1));
    return (
      month: month,
      label: c.labels.gridMonth(month),
      weeks: [
        for (var i = 0; i < days.length; i += 7)
          List.unmodifiable(days.skip(i).take(7)),
      ],
      multiselectable: c.mode != CalendarMode.single,
      readOnly: c.readOnly,
      leave: () {
        if (_mounted()) c.previewFocused();
      },
    );
  }

  CalendarWeekdayState weekday(int position) {
    final weekday = (controller.weekStartsOn + position) % 7;
    return (
      weekday: weekday,
      label: controller.labels.weekdays[weekday],
      name: controller.labels.weekdayName(weekday),
    );
  }

  CalendarDayState day(CalendarDayProps props) {
    final c = controller;
    final date = civilDate(props.date);
    final month = c.monthAt(props.offset.clamp(0, c.months - 1));
    final outside = !CalendarController.sameMonth(date, month);
    final selected = c.isSelected(date), range = c.shownRange;
    final inRange = selected && range != null, disabled = _disabled;
    return (
      label: c.labels.day(date),
      text: c.labels.dayNumber(date),
      visible: c.showsCell(date, month),
      tabStop: !disabled && date == c.focused && !outside,
      selected: selected,
      pickable: !disabled && c.isPickable(date),
      disabled: disabled,
      unavailable: c.unavailable?.call(date) == true,
      today: date == c.today,
      outside: outside,
      anchor: date == c.anchor,
      rangeStart: inRange && date == range.start,
      rangeEnd: inRange && date == range.end,
      rangeMiddle: inRange && date != range.start && date != range.end,
      preview: inRange && c.anchor != null,
      press: () {
        if (!_mounted() || disabled || !c.inBounds(date)) return false;
        final pressed = c.press(date);
        _restoreFocus();
        return pressed;
      },
      navigate: (key, {rtl = false, shift = false}) {
        if (!_mounted() || disabled) return;
        c.move(key, rtl: rtl, shift: shift);
        _restoreFocus();
      },
      didFocus: () {
        if (!_mounted() || outside || c.focused == date) return;
        if (!c.inBounds(date) ||
            !c.focus(date, reason: CalendarNavigationReason.focusIn)) {
          _restoreFocus();
        }
      },
      hover: () {
        if (_mounted() && c.mode == CalendarMode.range) {
          c.previewRangeTo(date);
        }
      },
      cancel: () => _mounted() && c.cancelRange(),
    );
  }
}

final calendarPrimitive =
    PrimitiveDefinition<
      SdkCalendarOptions,
      List<String>,
      CalendarApi,
      CalendarParts
    >(
      name: 'calendar',
      schema: primitiveSchemas['calendar']!,
      initial: (options) => _isoDays(
        options.controller?.value ?? options.value ?? options.defaultValue,
      ),
      api: CalendarApi._,
      observedKey: 'value',
      restore: (api, value) =>
          api.controller._writeAgentSelection(value, api.controller.setValue),
      agentActions: (_, api) => api._actions(),
      agentLimits: (api, step, name) => api.controller.agentLimit(step, name),
      parts: (context, api) => (
        root: PrimitiveSlot<void, CalendarRootState>(
          (_) => (
            mode: api.controller.mode,
            value: api.controller.value,
            disabled: api.disabled,
            readOnly: api.controller.readOnly,
            focused: api.controller.focused,
            anchor: api.controller.anchor,
          ),
        ),
        heading: PrimitiveSlot<void, CalendarHeadingState>(
          (_) => api._resolve.heading(),
        ),
        previous: PrimitiveSlot<void, CalendarPageState>(
          (_) => api._resolve.page(-1),
        ),
        next: PrimitiveSlot<void, CalendarPageState>(
          (_) => api._resolve.page(1),
        ),
        monthSelect: PrimitiveSlot<void, CalendarSelectState>(
          (_) => api._resolve.select(CalendarChoice.month),
        ),
        yearSelect: PrimitiveSlot<void, CalendarSelectState>(
          (_) => api._resolve.select(CalendarChoice.year),
        ),
        grid: PrimitiveSlot<int, CalendarGridState>(api._resolve.grid),
        weekdays: PrimitiveSlot<void, CalendarWeekdaysState>(
          (_) => (positions: List.unmodifiable(List.generate(7, (i) => i))),
        ),
        weekday: PrimitiveSlot<int, CalendarWeekdayState>(api._resolve.weekday),
        week: PrimitiveSlot<void, ()>((_) => ()),
        day: PrimitiveSlot<CalendarDayProps, CalendarDayState>(
          api._resolve.day,
        ),
      ),
    );
