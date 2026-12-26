import 'change_request.dart';
import 'calendar.dart';
import 'date_text.dart';
export 'date_text.dart' show DateTextFormat, parseDate;
export 'calendar.dart' show parseCivilDate;
import 'controller.dart';
import 'observation.dart';

enum DatePickerReason {
  itemPress,
  inputCommit,
  presetPress,
  clearPress,
  reset,

  /// The browser put back a saved form, as on going back to the page.
  restore,
  imperative,
}

enum DatePopupReason {
  triggerPress,
  itemPress,
  presetPress,
  outsidePress,
  swipe,
  escapeKey,
  focusOut,
  anchorHidden,
  closePress,
  imperative,

  /// Android's back gesture.
  back,
}

class DatePickerPreset {
  DatePickerPreset(this.label, Iterable<DateTime> dates)
    : dates = List.unmodifiable(dates.map(civilDate));
  final String label;
  final List<DateTime> dates;
}

class DatePickerController with ControllerNotifications {
  DatePickerController({
    bool range = false,
    DateTime? today,
    String? timeZone,
    DateTime? initialMonth,
    bool controlled = false,
    bool controlledMonth = false,
    bool fixedWeeks = false,
    bool showOutsideDays = true,
    void Function(ValueChange<DateTime, CalendarNavigationReason>)?
    onMonthChange,
    bool? controlledOpen,
    bool initialOpen = false,
    this.dismissible = true,
    this.onDismissAttempt,
    int months = 1,
    CalendarPageBy pageBy = CalendarPageBy.month,
    String? locale,
    CalendarNameFormat monthFormat = CalendarNameFormat.long,
    CalendarWeekdayFormat weekdayFormat = CalendarNameFormat.short,
    int? weekStartsOn,
    Iterable<DateTime> initial = const [],
    DateTime? min,
    DateTime? max,
    bool Function(DateTime)? unavailable,
    int minDays = 1,
    int? maxDays,
    bool allowUnavailable = false,
    bool disabled = false,
    bool readOnly = false,
    this.required = false,
    this.closeOnSelect = true,
    this.onChange,
    this.onOpenChange,
  }) : _formatLocale = locale ?? 'en-US',
       _textFormat = DateTextFormat(locale ?? 'en-US'),
       _controlsOpen = controlledOpen != null,
       _open = controlledOpen ?? initialOpen {
    calendar = CalendarController(
      today: today,
      timeZone: timeZone,
      initialMonth: initialMonth,
      controlled: controlled,
      controlledMonth: controlledMonth,
      onMonthChange: onMonthChange,
      fixedWeeks: fixedWeeks,
      showOutsideDays: showOutsideDays,
      months: months,
      pageBy: pageBy,
      locale: locale,
      weekStartsOn: weekStartsOn,
      monthFormat: monthFormat,
      weekdayFormat: weekdayFormat,
      mode: range ? CalendarMode.range : CalendarMode.single,
      initial: initial,
      min: min,
      max: max,
      unavailable: unavailable,
      minDays: minDays,
      maxDays: maxDays,
      allowUnavailable: allowUnavailable,
      disabled: disabled,
      readOnly: readOnly,
      onChange: (change) {
        final reason = change.reason == CalendarReason.itemPress
            ? DatePickerReason.itemPress
            : _reason;
        final event = ValueChange(change.value, reason);
        onChange?.call(event);
        if (event.cancelled) {
          change.cancel();
          return;
        }
        _accepted = reason;
      },
    )..addListener(_calendarChanged);
    _lastValue = _initial = calendar.value;
    _initialMonth = initialMonth;
    _texts = List.filled(range ? 2 : 1, '');
    _errors = List.filled(_texts.length, false);
    _sync();
    if (_open) _prepareCalendar();
  }
  // With nothing selected, an open goes back to the month the picker started
  // on, else to today's within the bounds.
  late final DateTime? _initialMonth;
  late final CalendarController calendar;
  DateTextFormat _textFormat;
  DateTextFormat get textFormat => _textFormat;
  String _formatLocale;
  late final List<DateTime> _initial;
  late List<DateTime> _lastValue;
  bool _awaitingValue = false;
  DateTime? _lastAnchor;
  late final List<String> _texts;
  late final List<bool> _errors;
  final bool required, closeOnSelect;
  final void Function(ValueChange<List<DateTime>, DatePickerReason>)? onChange;
  final void Function(ValueChange<bool, DatePopupReason>)? onOpenChange;
  DatePickerReason _reason = DatePickerReason.imperative;
  DatePickerReason? _accepted;
  bool? _requestedOpen;
  DatePopupReason _lastOpenReason = DatePopupReason.imperative;
  DatePopupReason get lastOpenReason => _lastOpenReason;
  final bool dismissible, _controlsOpen;
  final void Function(DatePopupReason)? onDismissAttempt;
  bool _open;
  void syncOpen(bool open) {
    if (_controlsOpen) {
      _disclosureRequest.sync(() {
        _latestOpen.clear();
        final requested = _requestedOpen;
        _requestedOpen = null;
        if (open == _open) return;
        if (requested != open) _lastOpenReason = DatePopupReason.imperative;
        _applyOpen(open);
      });
    }
  }

  void syncValue(Iterable<DateTime> next) => calendar.syncValue(next);

  bool get isOpen => _open;
  int get fields => _texts.length;
  List<DateTime> get value => calendar.value;
  String get defaultTriggerLabel =>
      fields == 2 ? 'Choose dates' : 'Choose date';
  String triggerAccessibleName(String label) => value.isEmpty
      ? label
      : '$label, ${value.map(textFormat.formatLong).join(' to ')}';

  String text(int index) => _texts[index];

  /// Whether field [index] holds text that isn't a date it can pick, after
  /// Enter or blur, or the date the value holds there can't be picked, like
  /// one outside `min` and `max` or unavailable.
  bool invalid(int index) => _errors[index] || _heldBlocked(index);

  // The date the value holds for a field, which a form submits, even while a
  // new range waits for its end.
  bool _heldBlocked(int index) {
    final held = value;
    if (index >= held.length || fields == 1 && index > 0) return false;
    final day = held[index];
    return !calendar.inBounds(day) || calendar.unavailable?.call(day) == true;
  }

  DateTime? _fieldDate(int index) {
    if (calendar.anchor case final anchor?) return index == 0 ? anchor : null;
    return index < value.length ? value[index] : null;
  }

  String _committedText(int index) => switch (_fieldDate(index)) {
    final day? => textFormat.format(day),
    null => '',
  };

  List<DateTime?> _draftDates() => [
    for (var i = 0; i < fields; i++)
      if (_texts[i] == _committedText(i))
        _fieldDate(i)
      else
        textFormat.parse(_texts[i], referenceDate: calendar.today),
  ];

  void _sync() {
    for (var i = 0; i < fields; i++) {
      _texts[i] = _committedText(i);
      _errors[i] = false;
    }
  }

  final _formListeners = <void Function()>{};

  /// Accepted calendar, preset and clear actions need native form events.
  /// A typed edit already produces its own events.
  void Function() listenFormEvents(void Function() listener) {
    _formListeners.add(listener);
    return () => _formListeners.remove(listener);
  }

  void _calendarChanged() {
    final language = calendar.effectiveLocale ?? 'en-US';
    if (_formatLocale != language) {
      final clean = [
        for (var i = 0; i < fields; i++) _texts[i] == _committedText(i),
      ];
      _formatLocale = language;
      _textFormat = DateTextFormat(language);
      for (var i = 0; i < fields; i++) {
        if (clean[i]) _texts[i] = _committedText(i);
      }
      notifyListeners();
      return;
    }
    final reason = _accepted;
    final wroteValue = !identical(value, _lastValue);
    if (reason == null && !wroteValue && _lastAnchor == calendar.anchor) return;
    _lastAnchor = calendar.anchor;
    _lastValue = value;
    _accepted = null;
    _sync();
    if (reason == DatePickerReason.itemPress ||
        reason == DatePickerReason.presetPress ||
        reason == DatePickerReason.clearPress) {
      for (final listener in _formListeners.toList()) {
        if (_formListeners.contains(listener)) listener();
      }
    }
    if (wroteValue && _awaitingValue) {
      _awaitingValue = false;
      if (value.isNotEmpty) calendar.focus(value.first);
    }
    if (closeOnSelect &&
        (reason == DatePickerReason.itemPress ||
            reason == DatePickerReason.presetPress)) {
      setOpen(
        false,
        reason: reason == DatePickerReason.itemPress
            ? DatePopupReason.itemPress
            : DatePopupReason.presetPress,
      );
    }
    notifyListeners();
  }

  final _disclosureRequest = ChangeRequest();
  late final _latestOpen = LatestValue<bool>(() => _open);

  /// Opens the calendar, or closes it when it's open.
  bool toggle({DatePopupReason reason = DatePopupReason.triggerPress}) =>
      setOpen(!_latestOpen.value, reason: reason);
  bool setOpen(
    bool open, {
    DatePopupReason reason = DatePopupReason.imperative,
  }) {
    if (_latestOpen.value == open || open && calendar.disabled) return false;
    if (!open &&
        !dismissible &&
        const {
          DatePopupReason.outsidePress,
          DatePopupReason.escapeKey,
          DatePopupReason.focusOut,
          DatePopupReason.swipe,
          DatePopupReason.back,
        }.contains(reason)) {
      // Focus leaving is refused silently: it isn't an attempt to dismiss.
      if (reason != DatePopupReason.focusOut) onDismissAttempt?.call(reason);
      return false;
    }
    final event = ValueChange(open, reason);
    return _disclosureRequest.run(
      () {
        onOpenChange?.call(event);
        return !event.cancelled;
      },
      () {
        _lastOpenReason = reason;
        if (_controlsOpen) {
          _requestedOpen = open;
          _latestOpen.ask(open);
        } else {
          _applyOpen(open);
        }
      },
    );
  }

  void _prepareCalendar() {
    final selected = value.firstOrNull;
    if (selected == null) {
      calendar.setMonth(_initialMonth ?? calendar.today);
    } else if (!calendar.showsMonth(selected)) {
      calendar.focus(selected);
    }
    calendar.focus(calendar.preferredDay);
  }

  void _applyOpen(bool open) {
    _open = open;
    if (open) {
      _prepareCalendar();
    } else {
      calendar.cancelRange();
    }
    notifyListeners();
  }

  /// Validity of the current editor drafts, including edits still in focus.
  bool get validDraft {
    if (calendar.disabled || calendar.readOnly) return true;
    if (_texts.every((v) => v.trim().isEmpty)) return !required;
    final days = _draftDates();
    return !days.contains(null) && _allowed(days.cast<DateTime>());
  }

  bool _allowed(List<DateTime> next) => calendar.allowsSelection(next);

  void bindObservation(
    ValueObservationBinding<List<String>> binding,
    ObservationRegistry? registry, {
    required String label,
    List<String> Function()? resolveSections,
    bool Function()? disabled,
    bool Function()? openingUnavailable,
  }) {
    binding.bind(
      registry,
      this,
      component: 'date-picker',
      key: 'value',
      action: 'setValue',
      label: label,
      resolveSections: resolveSections,
      read: () => value.map(isoDay).toList(),
      reads: () => {'mode': () => calendar.mode.name},
      locked: () =>
          calendar.disabled || calendar.readOnly || disabled?.call() == true,
      write: (values) {
        final parsed = values.map(parseCivilDate).toList();
        if (parsed.contains(null) ||
            parsed.length == 2 && parsed.first!.isAfter(parsed.last!)) {
          return false;
        }
        return setValue(parsed.cast<DateTime>());
      },
      limits: (step, name, _) => calendar.agentLimit(step, name),
      extraActions: () => {
        ...calendar.agentActions(setValue),
        'setOpen': (args) =>
            args.length == 1 &&
            args.single is bool &&
            (isOpen == args.single ||
                (args.single == false || openingUnavailable?.call() != true) &&
                    setOpen(args.single as bool) &&
                    isOpen == args.single),
        'clear': (args) =>
            args.isEmpty && (value.isEmpty || clear() && value.isEmpty),
      },
    );
  }

  bool canApplyPreset(DatePickerPreset preset) =>
      !calendar.disabled &&
      !calendar.readOnly &&
      preset.dates.length == fields &&
      _allowed(preset.dates.toList()..sort());

  bool applyPreset(DatePickerPreset preset) =>
      canApplyPreset(preset) &&
      setValue(preset.dates, reason: DatePickerReason.presetPress);

  /// Whether [preset] holds the current selection.
  bool presetSelected(DatePickerPreset preset) =>
      sameCalendarSelection(preset.dates.toList()..sort(), value);

  /// Puts back a value the browser saved with its form, even on a disabled
  /// or read-only picker. Only a selection that fits the mode applies.
  bool restore(Iterable<DateTime> dates) {
    final next = dates.map(civilDate).toList()..sort();
    if (next.isNotEmpty && next.length != fields) return false;
    final previousReason = _reason;
    _reason = DatePickerReason.restore;
    try {
      return calendar.setValue(next);
    } finally {
      _reason = previousReason;
    }
  }

  bool setValue(
    Iterable<DateTime> dates, {
    DatePickerReason reason = DatePickerReason.imperative,
  }) {
    final next = dates.map(civilDate).toList()..sort();
    if (calendar.disabled || calendar.readOnly || !_allowed(next)) return false;
    final previousReason = _reason, before = value;
    _reason = reason;
    try {
      final changed = calendar.setValue(next);
      if (!identical(before, value) || sameCalendarSelection(next, value)) {
        _awaitingValue = false;
        if (value.isNotEmpty) calendar.focus(value.first);
      } else if (changed && calendar.controlled) {
        _awaitingValue = true;
      }
      return changed;
    } finally {
      _reason = previousReason;
    }
  }

  void edit(int index, String draft) {
    if (calendar.disabled || calendar.readOnly) return;
    _texts[index] = draft;
    _errors[index] = false;
    notifyListeners();
  }

  bool commit(int index) {
    if (calendar.disabled || calendar.readOnly) return false;
    if (_texts.every((v) => v.trim().isEmpty)) {
      if (required) {
        _errors[index] = true;
        notifyListeners();
        return false;
      }
      return clear();
    }
    final days = _draftDates();
    final edited = days[index];
    if (edited == null && _texts[index].trim().isNotEmpty ||
        edited != null && !calendar.isAvailable(edited)) {
      _errors[index] = true;
      notifyListeners();
      return false;
    }
    if (fields == 2 && days.contains(null)) {
      final drafts = List.of(_texts), errors = List.of(_errors);
      if (value.isNotEmpty &&
          !setValue([], reason: DatePickerReason.inputCommit)) {
        return false;
      }
      calendar.setRangeAnchor(days.first);
      for (var i = 0; i < fields; i++) {
        final day = days[i];
        _texts[i] = day == null ? drafts[i] : textFormat.format(day);
        _errors[i] = i != index && errors[i];
      }
      if (edited != null) calendar.focus(edited);
      notifyListeners();
      return false; // No complete selection yet.
    }
    final next = days.cast<DateTime>();
    if (!_allowed(next)) {
      _errors[index] = true;
      notifyListeners();
      return false;
    }
    if (!setValue(next, reason: DatePickerReason.inputCommit)) {
      _sync();
      notifyListeners();
      return false;
    }
    return true;
  }

  bool clear() {
    if (calendar.disabled || calendar.readOnly) return false;
    if (value.isEmpty) {
      _sync();
      calendar.cancelRange();
      notifyListeners();
      return false;
    }
    return setValue([], reason: DatePickerReason.clearPress);
  }

  bool reset() {
    if (setValue(_initial, reason: DatePickerReason.reset)) return true;
    if (value.length != _initial.length ||
        value.indexed.any((e) => e.$2 != _initial[e.$1])) {
      return false;
    }
    final dirty = _texts.asMap().entries.any(
      (e) => _errors[e.key] || e.value != _committedText(e.key),
    );
    if (dirty) {
      _sync();
      notifyListeners();
    }
    return dirty;
  }
}
