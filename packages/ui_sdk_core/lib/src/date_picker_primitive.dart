import 'calendar.dart';
import 'controller.dart';
import 'date_picker.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

class SdkDatePickerOptions {
  /// Renders [controller]'s fields, popup and calendar.
  const SdkDatePickerOptions({
    required this.id,
    required DatePickerController this.controller,
    this.label = 'Date',
    this.name,
    this.endName,
    this.form,
    this.presets = const [],
  }) : range = false,
       value = null,
       defaultValue = const [],
       onValueChange = null,
       defaultMonth = null,
       onMonthChange = null,
       open = null,
       defaultOpen = false,
       onOpenChange = null,
       min = null,
       max = null,
       unavailable = null,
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
       allowUnavailable = false,
       disabled = false,
       readOnly = false,
       required = false,
       closeOnSelect = true,
       dismissible = true,
       onDismissAttempt = null;

  /// A non-null [value] or [open] gives ownership of that state to the
  /// caller.
  const SdkDatePickerOptions.declarative({
    required this.id,
    this.label = 'Date',
    this.range = false,
    this.value,
    this.defaultValue = const [],
    this.onValueChange,
    this.defaultMonth,
    this.onMonthChange,
    this.open,
    this.defaultOpen = false,
    this.onOpenChange,
    this.min,
    this.max,
    this.unavailable,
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
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.closeOnSelect = true,
    this.dismissible = true,
    this.onDismissAttempt,
    this.name,
    this.endName,
    this.form,
    this.presets = const [],
  }) : controller = null;

  /// Prefixes the field, trigger, popup and calendar ids.
  final String id;
  final DatePickerController? controller;
  final String label;
  final String? name, endName, form, locale, timeZone;
  final List<DatePickerPreset> presets;
  final bool range;
  final List<DateTime>? value;
  final List<DateTime> defaultValue;
  final void Function(ValueChange<List<DateTime>, DatePickerReason> change)?
  onValueChange;
  final DateTime? defaultMonth, min, max, today;
  final void Function(ValueChange<DateTime, CalendarNavigationReason> change)?
  onMonthChange;
  final bool? open;
  final bool defaultOpen;
  final void Function(ValueChange<bool, DatePopupReason> change)? onOpenChange;
  final bool Function(DateTime day)? unavailable;
  final int months, minDays;
  final int? weekStartsOn, maxDays;
  final CalendarPageBy pageBy;
  final CalendarWeekdayFormat weekdayFormat;
  final CalendarNameFormat monthFormat;
  final bool fixedWeeks, showOutsideDays, allowUnavailable;
  final bool disabled, readOnly, required, closeOnSelect, dismissible;
  final void Function(DatePopupReason reason)? onDismissAttempt;
}

/// One typed date field. Report drafts with [edit] and blur or Enter with
/// [commit].
typedef DatePickerInputState = ({
  String id,
  String text,
  bool invalid,
  bool disabled,
  bool readOnly,
  void Function(String draft) edit,
  bool Function() commit,
});
typedef DatePickerFormState = ({
  String? name,
  String? form,
  String value,
  bool required,
  bool disabled,
});
typedef DatePickerPresetState = ({
  String label,
  bool disabled,

  /// Whether the preset's dates are the current selection.
  bool pressed,
  bool Function() press,
});

typedef DatePickerParts = ({
  PrimitiveSlot<
    void,
    ({
      String id,
      bool open,
      bool disabled,
      List<DateTime> value,

      /// Whether a field holds text that isn't a date people can pick.
      bool invalid,
    })
  >
  root,
  PrimitiveSlot<bool, DatePickerInputState> input,
  PrimitiveSlot<bool, DatePickerFormState> hiddenInput,
  PrimitiveSlot<
    void,
    ({String id, String label, bool open, void Function() press})
  >
  trigger,
  PrimitiveSlot<void, ({String id, bool open, void Function() close})> content,
  PrimitiveSlot<void, ({bool open})> viewport,
  PrimitiveSlot<void, ({bool open, bool range, String placeholder})> hint,
  PrimitiveSlot<void, ({bool hidden, bool Function() press})> clear,
  PrimitiveSlot<int, DatePickerPresetState> preset,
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

class DatePickerApi {
  DatePickerApi._(this._context) {
    SdkDatePickerOptions? previous;
    void bind(SdkDatePickerOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null || old.controller != null || _differs(old)) {
        _use(_build(keep: old != null));
      } else {
        if (options.value case final value?) _controller.syncValue(value);
        if (options.open case final open?) _controller.syncOpen(open);
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      _detach?.call();
      _focus = null;
    });
  }

  final PrimitiveContext<SdkDatePickerOptions, List<String>> _context;
  late DatePickerController _controller;
  void Function()? _detach;
  void Function(DateTime day)? _focus;

  DatePickerController get controller => _controller;
  SdkDatePickerOptions get options => _context.options;
  String get id => options.id;
  bool get disabled => _controller.calendar.disabled || _context.formDisabled;

  late final _calendar = CalendarPartResolver(
    () => _controller.calendar,
    () => _context.mounted,
    () {
      if (_context.mounted) _focus?.call(_controller.calendar.focused);
    },
    formDisabled: () => _context.formDisabled,
  );

  /// The renderer moves focus to the day button for this date.
  void bindFocusHandler(void Function(DateTime day) focus) {
    if (_context.mounted) _focus = focus;
  }

  bool setValue(Iterable<DateTime> next) =>
      _context.mounted && _controller.setValue(next);

  bool setOpen(bool open) =>
      _context.mounted &&
      (open && _controller.calendar.disabled
          ? false
          : _controller.setOpen(open));

  /// Restores the default selection when the owning form resets.
  void reset() {
    if (_context.mounted) _controller.reset();
  }

  bool _differs(SdkDatePickerOptions old) {
    final o = options;
    return o.range != old.range ||
        (o.value == null) != (old.value == null) ||
        (o.open == null) != (old.open == null) ||
        o.min != old.min ||
        o.max != old.max ||
        o.unavailable != old.unavailable ||
        o.months != old.months ||
        o.pageBy != old.pageBy ||
        o.locale != old.locale ||
        o.weekStartsOn != old.weekStartsOn ||
        o.weekdayFormat != old.weekdayFormat ||
        o.monthFormat != old.monthFormat ||
        o.fixedWeeks != old.fixedWeeks ||
        o.showOutsideDays != old.showOutsideDays ||
        o.today != old.today ||
        o.timeZone != old.timeZone ||
        o.minDays != old.minDays ||
        o.maxDays != old.maxDays ||
        o.allowUnavailable != old.allowUnavailable ||
        o.disabled != old.disabled ||
        o.readOnly != old.readOnly ||
        o.required != old.required ||
        o.closeOnSelect != old.closeOnSelect ||
        o.dismissible != old.dismissible;
  }

  DatePickerController _build({required bool keep}) {
    final o = options;
    final built = DatePickerController(
      range: o.range,
      today: o.today,
      timeZone: o.timeZone,
      // An empty open still goes back to `defaultMonth`, or to today's
      // month within the new bounds, wherever the old one was browsing.
      initialMonth: o.defaultMonth,
      controlled: o.value != null,
      onMonthChange: (change) => _context.options.onMonthChange?.call(change),
      controlledOpen: o.open,
      initialOpen: keep ? _controller.isOpen : o.defaultOpen,
      dismissible: o.dismissible,
      onDismissAttempt: (reason) =>
          _context.options.onDismissAttempt?.call(reason),
      months: o.months,
      pageBy: o.pageBy,
      locale: o.locale,
      monthFormat: o.monthFormat,
      weekdayFormat: o.weekdayFormat,
      weekStartsOn: o.weekStartsOn,
      fixedWeeks: o.fixedWeeks,
      showOutsideDays: o.showOutsideDays,
      initial: o.value ?? (keep ? _controller.value : o.defaultValue),
      min: o.min,
      max: o.max,
      unavailable: o.unavailable,
      minDays: o.minDays,
      maxDays: o.maxDays,
      allowUnavailable: o.allowUnavailable,
      disabled: o.disabled,
      readOnly: o.readOnly,
      required: o.required,
      closeOnSelect: o.closeOnSelect,
      onChange: (change) => _context.options.onValueChange?.call(change),
      onOpenChange: (change) => _context.options.onOpenChange?.call(change),
    );
    if (keep) built.calendar.syncMonth(_controller.calendar.month);
    return built;
  }

  void _use(DatePickerController next) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    _controller = next;
    _detach = _context.listenTo(next, () {
      if (!_context.setState(_isoDays(next.value))) {
        _context.notifyListeners();
      }
    });
    _context.setState(_isoDays(next.value));
  }

  List<DateTime>? _parseIso(Object? input) {
    if (input is! List) return null;
    final parsed = [
      for (final v in input) v is String ? parseCivilDate(v) : null,
    ];
    if (parsed.contains(null) ||
        parsed.length == 2 && parsed.first!.isAfter(parsed.last!)) {
      return null;
    }
    return parsed.cast<DateTime>();
  }

  bool _writeIso(Object? input) {
    final parsed = _parseIso(input);
    return parsed != null && setValue(parsed);
  }

  bool _restore(Object? input) {
    final parsed = _parseIso(input);
    if (parsed == null || !_context.mounted) return false;
    // An agent can't bring back a date it couldn't pick now.
    return currentChangeSource == ChangeSource.agent
        ? setValue(parsed)
        : _controller.restore(parsed);
  }

  DatePickerInputState _input(bool end) {
    final c = _controller, index = end && c.fields > 1 ? 1 : 0;
    return (
      id: '$id-value-$index',
      text: c.text(index),
      invalid: c.invalid(index),
      disabled: disabled,
      readOnly: c.calendar.readOnly,
      edit: (draft) {
        if (_context.mounted && !disabled) c.edit(index, draft);
      },
      commit: () => _context.mounted && !disabled && c.commit(index),
    );
  }

  DatePickerFormState _form(bool end) {
    final c = _controller, index = end && c.fields > 1 ? 1 : 0;
    final day = index < c.value.length ? isoDay(c.value[index]) : '';
    return (
      name: end ? options.endName : options.name,
      form: options.form,
      value: day,
      required: c.required,
      disabled: disabled,
    );
  }

  DatePickerPresetState _preset(int index) {
    final preset = options.presets.elementAtOrNull(index);
    final usable = preset != null && _controller.canApplyPreset(preset);
    return (
      label: preset?.label ?? '',
      disabled: disabled || !usable,
      pressed: preset != null && _controller.presetSelected(preset),
      press: () =>
          _context.mounted && usable && _controller.applyPreset(preset),
    );
  }

  Map<String, AgentMethod> _agentActions() {
    final c = _controller;
    if (disabled || c.calendar.readOnly) return const {};
    return {
      ...c.calendar.agentActions(c.setValue),
      'setValue': (args) => args.length == 1 && _writeIso(args.single),
      'setOpen': (args) =>
          args.length == 1 &&
          args.single is bool &&
          (c.isOpen == args.single || setOpen(args.single as bool)) &&
          c.isOpen == args.single,
      'clear': (args) =>
          args.isEmpty && (c.value.isEmpty || c.clear() && c.value.isEmpty),
    };
  }
}

final datePickerPrimitive =
    PrimitiveDefinition<
      SdkDatePickerOptions,
      List<String>,
      DatePickerApi,
      DatePickerParts
    >(
      name: 'datePicker',
      schema: primitiveSchemas['datePicker']!,
      initial: (options) => _isoDays(
        options.controller?.value ?? options.value ?? options.defaultValue,
      ),
      api: DatePickerApi._,
      observedKey: 'value',
      restore: (api, value) => api._restore(value),
      agentActions: (_, api) => api._agentActions(),
      agentLimits: (api, step, name) =>
          api.controller.calendar.agentLimit(step, name),
      agentReads: (api) => {'mode': () => api.controller.calendar.mode.name},
      parts: (_, api) => (
        root: PrimitiveSlot(
          (_) => (
            id: api.id,
            open: api.controller.isOpen,
            disabled: api.disabled,
            value: api.controller.value,
            invalid: [
              for (var i = 0; i < api.controller.fields; i++)
                api.controller.invalid(i),
            ].contains(true),
          ),
        ),
        input: PrimitiveSlot(api._input),
        hiddenInput: PrimitiveSlot(api._form),
        trigger: PrimitiveSlot(
          (_) => (
            id: '${api.id}-trigger',
            label: api.controller.triggerAccessibleName(
              api.controller.defaultTriggerLabel,
            ),
            open: api.controller.isOpen,
            press: () {
              if (api._context.mounted && !api.disabled) {
                api.controller.setOpen(
                  !api.controller.isOpen,
                  reason: DatePopupReason.triggerPress,
                );
              }
            },
          ),
        ),
        content: PrimitiveSlot(
          (_) => (
            id: '${api.id}-popup',
            open: api.controller.isOpen,
            close: () {
              if (api._context.mounted) {
                api.controller.setOpen(
                  false,
                  reason: DatePopupReason.escapeKey,
                );
              }
            },
          ),
        ),
        viewport: PrimitiveSlot((_) => (open: api.controller.isOpen)),
        hint: PrimitiveSlot(
          (_) => (
            open: api.controller.isOpen,
            range: api.controller.fields > 1,
            placeholder: api.controller.textFormat.placeholder,
          ),
        ),
        clear: PrimitiveSlot(
          (_) => (
            hidden: api.controller.value.isEmpty,
            press: () =>
                api._context.mounted && !api.disabled && api.controller.clear(),
          ),
        ),
        preset: PrimitiveSlot(api._preset),
        heading: PrimitiveSlot((_) => api._calendar.heading()),
        previous: PrimitiveSlot((_) => api._calendar.page(-1)),
        next: PrimitiveSlot((_) => api._calendar.page(1)),
        monthSelect: PrimitiveSlot(
          (_) => api._calendar.select(CalendarChoice.month),
        ),
        yearSelect: PrimitiveSlot(
          (_) => api._calendar.select(CalendarChoice.year),
        ),
        grid: PrimitiveSlot(api._calendar.grid),
        weekdays: PrimitiveSlot(
          (_) => (positions: List.unmodifiable(List.generate(7, (i) => i))),
        ),
        weekday: PrimitiveSlot(api._calendar.weekday),
        week: PrimitiveSlot((_) => ()),
        day: PrimitiveSlot(api._calendar.day),
      ),
    );
