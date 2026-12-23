import 'number_format.dart';
import 'number_input.dart' show NumberFormEvent;
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'slider.dart';

enum SliderOrientation { horizontal, vertical }

class SdkSliderOptions {
  /// Renders [controller]'s thumbs, range and steps.
  const SdkSliderOptions({
    required SliderController this.controller,
    this.orientation = SliderOrientation.horizontal,
    this.thumbAlignment = SliderThumbAlignment.center,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.format,
    this.locale,
  }) : value = null,
       defaultValue = null,
       onValueChange = null,
       onValueCommit = null,
       min = 0,
       max = 100,
       step = 1,
       largeStep = null,
       minStepsBetweenThumbs = 0;

  /// Creates a slider for each mount. A non-null [value] gives ownership of
  /// the thumbs to the caller. Each value is one thumb.
  const SdkSliderOptions.declarative({
    this.value,
    this.defaultValue,
    this.onValueChange,
    this.onValueCommit,
    this.min = 0,
    this.max = 100,
    this.step = 1,
    this.largeStep,
    this.minStepsBetweenThumbs = 0,
    this.orientation = SliderOrientation.horizontal,
    this.thumbAlignment = SliderThumbAlignment.center,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.format,
    this.locale,
  }) : controller = null;

  final SliderController? controller;
  final List<double>? value, defaultValue;

  /// Runs for every change, and when a drag or key press ends.
  final void Function(SliderChange)? onValueChange, onValueCommit;
  final double min, max, step;
  final double? largeStep;
  final int minStepsBetweenThumbs;
  final SliderOrientation orientation;

  /// With [SliderThumbAlignment.edge] the thumbs stay inside the track: a
  /// thumb's center travels a thumb's size less than the track, and presses
  /// map onto that span. The renderer measures the thumb for [SliderTravel].
  final SliderThumbAlignment thumbAlignment;
  final bool disabled, readOnly, required;

  /// The hidden form input's name and form owner.
  final String? name, form;

  /// How thumb values are announced and shown.
  final NumberInputFormat? format;
  final String? locale;
}

typedef SliderRootState = ({
  List<double> values,
  SliderOrientation orientation,
  SliderThumbAlignment thumbAlignment,
  bool disabled,
  bool readOnly,
  bool dragging,
});

/// The pointer surface. Pass viewport or global pointer coordinates to
/// [press], [move] and [release]; the renderer measures the control at
/// [press]. A press on a thumb passes its index, so the thumb keeps its
/// offset from the pointer.
typedef SliderControlState = ({
  bool dragging,
  bool Function(double x, double y, {int? thumb}) press,
  void Function(double x, double y) move,
  void Function() release,
  void Function() cancel,
});
typedef SliderTrackState = ({SliderOrientation orientation});

/// The filled part of the track, as fractions of the range.
typedef SliderIndicatorState = ({double start, double size});

/// One thumb. Call [key] on key down and [keyUp] when keys are released or
/// the thumb loses focus, so the change is committed once.
typedef SliderThumbState = ({
  int index,
  double value,
  double fraction,
  SliderThumbAlignment thumbAlignment,
  double min,
  double max,
  double step,
  String valueText,
  bool disabled,
  bool readOnly,
  bool dragging,
  bool Function(String key, {bool shift, bool rtl}) key,
  void Function() keyUp,
});

/// A thumb's native range input, which assistive technology adjusts.
typedef SliderThumbInputState = ({
  double value,
  double min,
  double max,
  double step,
  String valueText,
  bool disabled,
  String? form,
  void Function(double value) adjust,
});
typedef SliderValueState = ({List<double> values, String text});
typedef SliderInputState = ({
  String value,
  String? name,
  String? form,
  bool disabled,
  bool required,
});

typedef SliderParts = ({
  PrimitiveSlot<void, SliderRootState> root,
  PrimitiveSlot<void, SliderControlState> control,
  PrimitiveSlot<void, SliderTrackState> track,
  PrimitiveSlot<void, SliderIndicatorState> indicator,
  PrimitiveSlot<int, SliderThumbState> thumb,
  PrimitiveSlot<int, SliderThumbInputState> thumbInput,
  PrimitiveSlot<void, SliderValueState> value,
  PrimitiveSlot<void, SliderInputState> input,
});

bool _sameValues(List<double> a, List<double> b) =>
    a.length == b.length && a.indexed.every((e) => b[e.$1] == e.$2);

class SliderApi {
  SliderApi._(this._context) {
    SdkSliderOptions? previous;
    void Function()? detach;
    void sync() {
      if (_sameValues(_context.state, controller.values) ||
          !_context.setState(controller.values)) {
        _context.notifyListeners();
      }
    }

    void bind(SdkSliderOptions options) {
      final old = previous;
      previous = options;
      final supplied = options.controller;
      final replace =
          old == null ||
          !identical(old.controller, supplied) ||
          supplied == null &&
              ((old.value == null) != (options.value == null) ||
                  old.min != options.min ||
                  old.max != options.max ||
                  old.step != options.step ||
                  old.largeStep != options.largeStep ||
                  old.minStepsBetweenThumbs != options.minStepsBetweenThumbs);
      if (replace) {
        detach?.call();
        _cancelDrag();
        _controller =
            supplied ??
            SliderController(
              min: options.min,
              max: options.max,
              step: options.step,
              largeStep: options.largeStep,
              minStepsBetweenThumbs: options.minStepsBetweenThumbs,
              initial:
                  options.value ??
                  (old == null ? options.defaultValue : _context.state),
              defaultValues: options.defaultValue,
              controlled: options.value != null,
              onChange: (change) =>
                  _context.options.onValueChange?.call(change),
              onCommit: (change) =>
                  _context.options.onValueCommit?.call(change),
            );
        detach = _context.listenTo(controller, sync);
      } else if (supplied == null) {
        if (options.value case final value?) controller.syncValues(value);
        if (options.defaultValue case final values?) {
          controller.setDefault(values);
        }
      }
      if (!editable) _finishDrag();
      sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      _drag = null;
      detach?.call();
      _measure = null;
      _focus = null;
      _formEvent = null;
    });
  }

  final PrimitiveContext<SdkSliderOptions, List<double>> _context;
  late SliderController _controller;
  SliderController get controller => _controller;
  SliderTravel? Function()? _measure;
  void Function(int index)? _focus;
  void Function(NumberFormEvent event)? _formEvent;
  SliderDrag? _drag;
  SliderTravel? _travel;
  List<double>? _keyStart;
  int? _keyThumb;
  String? _pageLocale;

  List<double> get values => controller.values;
  SliderOrientation get orientation => _context.options.orientation;
  bool get vertical => orientation == SliderOrientation.vertical;
  SliderThumbAlignment get thumbAlignment => _context.options.thumbAlignment;
  bool get disabled => _context.options.disabled || _context.formDisabled;
  bool get readOnly => _context.options.readOnly;
  bool get required => _context.options.required;
  bool get editable => _context.mounted && !disabled && !readOnly;

  /// The thumb being dragged, if any.
  int? get dragging => _drag?.focusedIndex;

  /// The renderer measures the control's travel when a press starts, in the
  /// same coordinates it passes to the control's press and move. With
  /// [SliderThumbAlignment.edge] it passes the thumb's size as
  /// [SliderTravel.new]'s `thumbExtent`.
  void bindTravel(SliderTravel? Function() measure) {
    if (_context.mounted) _measure = measure;
  }

  /// The renderer focuses the thumb with this index.
  void bindFocusHandler(void Function(int index) focus) {
    if (_context.mounted) _focus = focus;
  }

  /// The renderer dispatches native input and change events for the form.
  void bindFormEventHandler(void Function(NumberFormEvent event) handler) {
    if (_context.mounted) _formEvent = handler;
  }

  /// The renderer supplies the page language when no locale is set.
  void inheritLocale(String? locale) {
    if (!_context.mounted || locale == _pageLocale) return;
    _pageLocale = locale;
    _context.notifyListeners();
  }

  /// Updates the inherited state of the rendered root when its fieldset changes.
  void setFormDisabled(bool disabled) {
    _context.setFormDisabled(disabled);
    if (!editable) _finishDrag();
  }

  /// Formats [value] in the slider's locale, the page's, or English, so a
  /// server in another language renders what the page hydrates.
  String format(double value) => controller.formatValue(
    value,
    locale: _context.options.locale ?? _pageLocale ?? 'en',
    formatOptions: _context.options.format,
  );

  void focus([int index = 0]) {
    if (_context.mounted && !disabled && index < controller.length) {
      _focus?.call(index);
    }
  }

  /// Sets every thumb. A disabled or read-only slider accepts only a form
  /// reset or restore.
  bool setValues(
    List<double> next, {
    SliderReason reason = SliderReason.imperative,
  }) =>
      (editable ||
          _context.mounted &&
              (reason == SliderReason.reset ||
                  reason == SliderReason.restore)) &&
      controller.setValues(next, reason: reason);

  /// Restores the default thumbs when the owning form resets.
  bool reset() => _context.mounted && controller.reset();

  double _target(double x, double y) =>
      controller.valueForFraction(_travel!.fractionAt(x, y));

  bool _press(double x, double y, {int? thumb}) {
    if (!editable || _drag != null) return false;
    final travel = _measure?.call();
    if (travel == null) return false;
    _travel = travel;
    final owner = controller;
    _drag = SliderDrag(
      owner,
      _target(x, y),
      thumb: thumb != null && thumb >= 0 && thumb < owner.length ? thumb : null,
      onFormEvent: (event) {
        if (identical(owner, controller)) _formEvent?.call(event);
      },
    );
    _focus?.call(_drag!.focusedIndex);
    _context.notifyListeners();
    return true;
  }

  void _move(double x, double y) {
    final drag = _drag;
    if (drag == null) return;
    if (!editable) return _finishDrag();
    final before = drag.index;
    drag.updateFraction(_travel!.fractionAt(x, y));
    if (before != drag.index) {
      _focus?.call(drag.focusedIndex);
      _context.notifyListeners();
    }
  }

  void _finishDrag() {
    final drag = _drag;
    if (drag == null) return;
    _drag = null;
    drag.finish();
    if (_context.mounted) _context.notifyListeners();
  }

  void _cancelDrag() {
    final drag = _drag;
    if (drag == null) return;
    _drag = null;
    drag.cancel();
    if (_context.mounted) _context.notifyListeners();
  }

  static const _keys = {
    'ArrowLeft': SliderKey.left,
    'ArrowRight': SliderKey.right,
    'ArrowUp': SliderKey.up,
    'ArrowDown': SliderKey.down,
    'Home': SliderKey.home,
    'End': SliderKey.end,
    'PageUp': SliderKey.pageUp,
    'PageDown': SliderKey.pageDown,
  };

  bool _key(int index, String key, {bool shift = false, bool rtl = false}) {
    if (key == 'Escape' && _drag != null) {
      _cancelDrag();
      return true;
    }
    final command = _keys[key];
    if (command == null || !_context.mounted) return false;
    // A recognized key is consumed even when the slider cannot move.
    if (!editable) return true;
    _keyStart ??= controller.values;
    if (controller.key(
      index,
      command,
      shift: shift,
      rtl: rtl,
      vertical: vertical,
    )) {
      _keyThumb = index;
      _formEvent?.call(NumberFormEvent.input);
    }
    return true;
  }

  void _keyUp() {
    final start = _keyStart, index = _keyThumb;
    _keyStart = null;
    _keyThumb = null;
    if (start == null || index == null || !controller.changedFrom(start)) {
      return;
    }
    controller.commit(index, SliderReason.stepKey);
    _formEvent?.call(NumberFormEvent.change);
  }

  void _adjust(int index, double value) {
    if (!editable || !value.isFinite) return;
    final before = controller.values;
    controller.move(index, value, SliderReason.accessibilityAdjust);
    if (controller.changedFrom(before)) {
      controller.commit(index, SliderReason.accessibilityAdjust);
    }
  }

  SliderThumbState _thumb(int index) {
    final (lo, hi) = controller.bounds(index);
    final value = controller.valueAt(index);
    return (
      index: index,
      value: value,
      fraction: controller.fraction(index),
      thumbAlignment: thumbAlignment,
      min: lo,
      max: hi,
      step: controller.step,
      valueText: format(value),
      disabled: disabled,
      readOnly: readOnly,
      dragging: _drag?.focusedIndex == index,
      key: (key, {shift = false, rtl = false}) =>
          _key(index, key, shift: shift, rtl: rtl),
      keyUp: _keyUp,
    );
  }

  SliderThumbInputState _thumbInput(int index) {
    final (lo, hi) = controller.bounds(index);
    final value = controller.valueAt(index);
    return (
      value: value,
      min: lo,
      max: hi,
      step: controller.step,
      valueText: format(value),
      disabled: disabled,
      form: _context.options.form,
      adjust: (next) => _adjust(index, next),
    );
  }

  List<double>? _parse(Object? input) {
    final list = input is num ? [input] : input;
    if (list is! List || list.length != controller.length) return null;
    final values = <double>[];
    for (final item in list) {
      if (item is! num || !item.isFinite) return null;
      final value = item.toDouble();
      if (value < controller.min || value > controller.max) return null;
      if (values.isNotEmpty && value < values.last) return null;
      values.add(value);
    }
    return values;
  }

  Map<String, AgentMethod> _actions() => !editable
      ? const {}
      : {
          'setValue': (args) {
            if (args.length != 1) return false;
            final next = _parse(args.single);
            if (next == null) return false;
            controller.setValues(next);
            return controller.matches(
              List.generate(
                next.length,
                (i) => controller.adjustedValue(i, next[i]),
              ),
            );
          },
        };

  bool _restore(Object value) {
    final next = _parse(value);
    return next != null &&
        editable &&
        controller.setValues(next, reason: SliderReason.restore);
  }
}

final sliderPrimitive =
    PrimitiveDefinition<SdkSliderOptions, List<double>, SliderApi, SliderParts>(
      name: 'slider',
      schema: primitiveSchemas['slider']!,
      initial: (options) => List.unmodifiable(
        options.controller?.values ??
            options.value ??
            options.defaultValue ??
            [options.min],
      ),
      api: SliderApi._,
      observedKey: 'value',
      restore: (api, value) => api._restore(value),
      agentActions: (_, api) => api._actions(),
      // An agent's step commits where it moved the thumbs, as a drag does.
      agentCommit: (api) => api.controller.onCommit?.call(
        SliderChange(api.controller.values, SliderReason.imperative, null),
      ),
      parts: (context, api) {
        final c = () => api.controller;
        return (
          root: PrimitiveSlot<void, SliderRootState>(
            (_) => (
              values: api.values,
              orientation: api.orientation,
              thumbAlignment: api.thumbAlignment,
              disabled: api.disabled,
              readOnly: api.readOnly,
              dragging: api._drag != null,
            ),
          ),
          control: PrimitiveSlot<void, SliderControlState>(
            (_) => (
              dragging: api._drag != null,
              press: (x, y, {thumb}) => api._press(x, y, thumb: thumb),
              move: api._move,
              release: api._finishDrag,
              cancel: api._cancelDrag,
            ),
          ),
          track: PrimitiveSlot<void, SliderTrackState>(
            (_) => (orientation: api.orientation),
          ),
          indicator: PrimitiveSlot<void, SliderIndicatorState>((_) {
            final start = c().length == 1 ? 0.0 : c().fraction(0);
            return (start: start, size: c().fraction(c().length - 1) - start);
          }),
          thumb: PrimitiveSlot<int, SliderThumbState>(api._thumb),
          thumbInput: PrimitiveSlot<int, SliderThumbInputState>(
            api._thumbInput,
          ),
          value: PrimitiveSlot<void, SliderValueState>(
            (_) => (
              values: api.values,
              text: api.values.map(api.format).join(' – '),
            ),
          ),
          input: PrimitiveSlot<void, SliderInputState>(
            (_) => (
              value: c().formValue,
              name: context.options.name,
              form: context.options.form,
              disabled: api.disabled,
              required: api.required,
            ),
          ),
        );
      },
    );
