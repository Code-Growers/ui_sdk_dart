import 'controller.dart';
import 'date_input.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

class SdkDateInputOptions {
  /// Renders [controller]'s segments.
  const SdkDateInputOptions({
    required this.id,
    required DateInputController this.controller,
    this.label = 'Date',
    this.name,
    this.form,
  }) : value = null,
       defaultValue = null,
       onValueChange = null,
       precision = DatePrecision.day,
       hourCycle = null,
       min = null,
       max = null,
       unavailable = null,
       locale = null,
       disabled = false,
       readOnly = false,
       required = false;

  /// A non-null [value] gives ownership of the value to the caller.
  const SdkDateInputOptions.declarative({
    required this.id,
    this.label = 'Date',
    this.value,
    this.defaultValue,
    this.onValueChange,
    this.precision = DatePrecision.day,
    this.hourCycle,
    this.min,
    this.max,
    this.unavailable,
    this.locale,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
  }) : controller = null;

  /// Prefixes the segment ids.
  final String id;
  final DateInputController? controller;
  final String label;
  final String? value, defaultValue, min, max, locale, name, form;
  final void Function(ValueChange<String?, DateInputReason> change)?
  onValueChange;
  final DatePrecision precision;
  final HourCycle? hourCycle;
  final bool Function(DateTime date)? unavailable;
  final bool disabled, readOnly, required;
  bool get timeOnly => false;
}

class SdkTimeInputOptions extends SdkDateInputOptions {
  /// Renders [controller]'s segments.
  const SdkTimeInputOptions({
    required super.id,
    required TimeInputController super.controller,
    super.label = 'Time',
    super.name,
    super.form,
  });

  /// A non-null [value] gives ownership of the value to the caller.
  const SdkTimeInputOptions.declarative({
    required super.id,
    super.label = 'Time',
    super.value,
    super.defaultValue,
    super.onValueChange,
    super.precision = DatePrecision.minute,
    super.hourCycle,
    super.min,
    super.max,
    super.locale,
    super.disabled,
    super.readOnly,
    super.required,
    super.name,
    super.form,
  }) : super.declarative();

  @override
  bool get timeOnly => true;
}

/// One editable segment. Report typed text with [edit], keys with [key] and
/// focus leaving it with [blur], which settles a digit still waiting.
typedef DateSegmentState = ({
  String id,
  String text,
  int? number,
  int min,
  int max,
  int width,
  String placeholder,
  String separator,
  bool disabled,
  bool readOnly,
  bool required,
  bool invalid,
  bool Function(String text) edit,
  bool Function(String key) key,
  void Function() blur,
});
typedef DateFormState = ({
  String? name,
  String? form,
  String value,
  bool required,
  bool disabled,
});

typedef DateInputParts = ({
  PrimitiveSlot<
    void,
    ({
      String id,
      String label,
      List<DatePart> segments,
      bool invalid,
      bool disabled,
    })
  >
  root,
  PrimitiveSlot<DatePart, DateSegmentState> segment,
  PrimitiveSlot<void, DateFormState> hiddenInput,
});

class DateInputApi {
  DateInputApi._(this._context) {
    SdkDateInputOptions? previous;
    void bind(SdkDateInputOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          (old.value == null) != (options.value == null) ||
          old.precision != options.precision ||
          old.hourCycle != options.hourCycle ||
          old.min != options.min ||
          old.max != options.max ||
          old.unavailable != options.unavailable ||
          old.locale != options.locale ||
          old.disabled != options.disabled ||
          old.readOnly != options.readOnly ||
          old.required != options.required) {
        _use(_build(keep: old != null), owned: true);
      } else if (options.value != old.value) {
        _controller.syncValue(options.value);
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() => _detach?.call());
  }

  final PrimitiveContext<SdkDateInputOptions, String?> _context;
  late DateInputController _controller;
  void Function()? _detach;
  void Function(DatePart part)? _focus;

  DateInputController get controller => _controller;
  SdkDateInputOptions get options => _context.options;
  String get id => options.id;
  String segmentId(DatePart part) => '$id-${part.name}';
  bool get disabled => _controller.disabled || _context.formDisabled;

  /// Lets a renderer move focus between segments.
  void bindFocusHandler(void Function(DatePart part) focus) => _focus = focus;

  String? _pageLocale;

  /// The page's language, which orders and names the segments of an input
  /// without its own [SdkDateInputOptions.locale]. A renderer passes it once
  /// the input is in the page.
  void inheritLocale(String? locale) {
    if (!_context.mounted || locale == null || locale == _pageLocale) return;
    _pageLocale = locale;
    if (options.controller != null || options.locale != null) return;
    _use(_build(keep: true), owned: true);
    _context.notifyListeners();
  }

  bool setValue(String? value) =>
      _context.mounted && !_controller.disabled && _controller.setValue(value);

  /// Restores the default value when the owning form resets.
  void reset() {
    if (_context.mounted) _controller.reset();
  }

  DateInputController _build({required bool keep}) {
    final o = options;
    final initial = o.value ?? (keep ? _controller.value : o.defaultValue);
    void onChange(ValueChange<String?, DateInputReason> change) =>
        _context.options.onValueChange?.call(change);
    return o.timeOnly
        ? TimeInputController(
            initial: initial,
            controlled: o.value != null,
            locale: o.locale ?? _pageLocale,
            hourCycle: o.hourCycle,
            precision: o.precision,
            min: o.min,
            max: o.max,
            disabled: o.disabled,
            readOnly: o.readOnly,
            required: o.required,
            onChange: onChange,
          )
        : DateInputController(
            initial: initial,
            controlled: o.value != null,
            locale: o.locale ?? _pageLocale,
            hourCycle: o.hourCycle,
            precision: o.precision,
            min: o.min,
            max: o.max,
            unavailable: o.unavailable,
            disabled: o.disabled,
            readOnly: o.readOnly,
            required: o.required,
            onChange: onChange,
          );
  }

  void _use(DateInputController next, {bool owned = false}) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    _controller = next;
    _detach = _context.listenTo(next, () {
      if (!_context.setState(next.value)) _context.notifyListeners();
    });
    _context.setState(next.value);
  }

  bool _key(DatePart part, String key) {
    final c = _controller, index = c.parts.indexOf(part);
    if (!_context.mounted || disabled || index < 0) return false;
    switch (key) {
      case 'ArrowUp' || 'ArrowDown' || 'Home' || 'End':
        if (!c.readOnly) {
          c.step(
            part,
            key == 'ArrowDown' || key == 'Home' ? -1 : 1,
            boundary: key == 'Home' || key == 'End',
          );
        }
        return true;
      case 'PageUp' || 'PageDown':
        if (!c.readOnly) {
          c.step(part, (key == 'PageDown' ? -1 : 1) * _pageSteps[part]!);
        }
        return true;
      case 'Enter':
        // The form submits right after Enter, so a waiting digit settles first.
        c.finish();
        return false;
      case 'ArrowLeft' || 'ArrowRight':
        final next = index + (key == 'ArrowLeft' ? -1 : 1);
        if (next >= 0 && next < c.parts.length) _focus?.call(c.parts[next]);
        return true;
    }
    return false;
  }

  DateSegmentState _segment(DatePart part) {
    final c = _controller;
    final (lo, hi) = c.bounds(part);
    final index = c.parts.indexOf(part);
    return (
      id: segmentId(part),
      text: c.text(part),
      number: c.number(part),
      min: lo,
      max: hi,
      width: c.width(part),
      placeholder: part == DatePart.year ? 'YYYY' : '––',
      separator: index < 0 ? '' : c.separatorAfter(index),
      disabled: disabled,
      readOnly: c.readOnly,
      required: c.required,
      invalid: c.invalid,
      edit: (text) {
        if (!_context.mounted || disabled) return false;
        if (c.separatorTyped(part, text)) {
          if (index + 1 < c.parts.length) _focus?.call(c.parts[index + 1]);
          return true;
        }
        final accepted = c.edit(part, text);
        if (accepted &&
            text.length == c.width(part) &&
            index + 1 < c.parts.length) {
          _focus?.call(c.parts[index + 1]);
        }
        return accepted;
      },
      key: (key) => _key(part, key),
      blur: () {
        if (_context.mounted) c.finish();
      },
    );
  }

  Map<String, AgentMethod> _agentActions() {
    if (disabled || _controller.readOnly) return const {};
    return {
      'setValue': (args) =>
          args.length == 1 &&
          (args.single == null || args.single is String) &&
          setValue(args.single as String?),
      'clear': (args) => args.isEmpty && setValue(null),
    };
  }
}

/// The step Page Up and Page Down take in each segment.
const _pageSteps = {
  DatePart.year: 5,
  DatePart.month: 3,
  DatePart.day: 7,
  DatePart.hour: 3,
  DatePart.minute: 15,
  DatePart.second: 15,
  DatePart.dayPeriod: 1,
};

DateInputParts _parts(Object? _, DateInputApi api) => (
  root: PrimitiveSlot(
    (_) => (
      id: api.id,
      label: api.options.label,
      segments: api.controller.parts,
      invalid: api.controller.invalid,
      disabled: api.disabled,
    ),
  ),
  segment: PrimitiveSlot(api._segment),
  hiddenInput: PrimitiveSlot(
    (_) => (
      name: api.options.name,
      form: api.options.form,
      value: api.controller.value ?? '',
      required: api.controller.required,
      disabled: api.disabled,
    ),
  ),
);

final dateInputPrimitive =
    PrimitiveDefinition<
      SdkDateInputOptions,
      String?,
      DateInputApi,
      DateInputParts
    >(
      name: 'dateInput',
      schema: primitiveSchemas['dateInput']!,
      initial: (options) =>
          options.controller?.value ?? options.value ?? options.defaultValue,
      api: DateInputApi._,
      observedKey: 'value',
      restore: (api, value) => api.setValue(value),
      agentActions: (_, api) => api._agentActions(),
      parts: _parts,
    );

final timeInputPrimitive =
    PrimitiveDefinition<
      SdkDateInputOptions,
      String?,
      DateInputApi,
      DateInputParts
    >(
      name: 'timeInput',
      schema: primitiveSchemas['timeInput']!,
      initial: (options) =>
          options.controller?.value ?? options.value ?? options.defaultValue,
      api: DateInputApi._,
      observedKey: 'value',
      restore: (api, value) => api.setValue(value),
      agentActions: (_, api) => api._agentActions(),
      parts: _parts,
    );
