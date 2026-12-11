import 'controller.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'radio.dart';
import 'rating.dart';

class SdkRatingOptions {
  /// Renders [controller]'s score, range and availability.
  const SdkRatingOptions({
    required RatingController this.controller,
    this.required = false,
    this.name,
    this.form,
    this.previewOnHover = true,
    this.valueLabel = defaultRatingLabel,
  }) : value = null,
       defaultValue = null,
       onValueChange = null,
       max = 5,
       step = 1,
       deselectable = false,
       disabled = false,
       readOnly = false,
       loop = false;

  /// Creates a rating for each mount. A non-null [value] gives ownership of
  /// the score to the caller. A read-only rating shows [value] or
  /// [defaultValue] as a static average, which may fall between scores.
  const SdkRatingOptions.declarative({
    this.value,
    this.defaultValue,
    this.onValueChange,
    this.max = 5,
    this.step = 1,
    this.deselectable = false,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.loop = false,
    this.previewOnHover = true,
    this.valueLabel = defaultRatingLabel,
  }) : controller = null;

  final RatingController? controller;
  final double? value, defaultValue;
  final void Function(ValueChange<double?, RadioReason>)? onValueChange;
  final int max;
  final double step;
  final bool deselectable, disabled, readOnly, required, loop, previewOnHover;

  /// The native inputs' name and form owner.
  final String? name, form;

  /// Names a score, such as "3 stars".
  final String Function(double value, int max) valueLabel;
}

/// The rating. Call [leave] when the pointer leaves it, to end a preview.
typedef RatingRootState = ({
  double? value,
  int max,
  String label,
  bool readOnly,
  bool disabled,
  void Function() leave,
});

/// One visual star and the scores it holds, one per fractional segment.
typedef RatingStarState = ({
  int index,
  double fill,
  bool checked,
  bool highlighted,
  bool disabled,
  bool readOnly,
  List<double> scores,
});

/// One selectable score. Call [press] for a click or Space, [navigate] for
/// arrow, Home and End keys, and [hover] when the pointer enters it.
typedef RatingRadioState = ({
  double score,
  String value,
  String label,
  bool checked,
  bool tabStop,
  bool disabled,
  bool Function([Object? event]) press,
  bool Function(String key, {bool rtl}) navigate,
  void Function() hover,
});
typedef RatingInputState = ({
  String value,
  bool checked,
  bool disabled,
  bool required,
  String? name,
  String? form,
});

typedef RatingParts = ({
  PrimitiveSlot<void, RatingRootState> root,
  PrimitiveSlot<int, RatingStarState> item,
  PrimitiveSlot<double, RatingRadioState> radio,
  PrimitiveSlot<double, RatingInputState> input,
});

/// A score as its form value: whole scores without a decimal point.
String ratingFormValue(double score) =>
    score == score.roundToDouble() ? score.toInt().toString() : '$score';

class RatingApi {
  RatingApi._(this._context) {
    SdkRatingOptions? previous;
    void Function()? detach;
    var request = 0;
    void sync() {
      if (request != controller.radio.focusRequest) {
        request = controller.radio.focusRequest;
        if (controller.radio.tabStop case final stop?) _focus?.call(stop);
      }
      if (!_context.setState(controller.value)) _context.notifyListeners();
    }

    void bind(SdkRatingOptions options) {
      final old = previous;
      previous = options;
      final supplied = options.controller;
      final replace =
          old == null ||
          !identical(old.controller, supplied) ||
          supplied == null &&
              ((old.value == null) != (options.value == null) ||
                  old.max != options.max ||
                  old.step != options.step ||
                  old.deselectable != options.deselectable ||
                  old.disabled != options.disabled ||
                  old.readOnly != options.readOnly ||
                  old.loop != options.loop);
      if (replace) {
        detach?.call();
        if (supplied != null) {
          _controller = supplied;
        } else {
          final current = old == null ? null : value;
          final initial = options.value ?? current ?? options.defaultValue;
          _controller = RatingController(
            max: options.max,
            step: options.step,
            initial: initial,
            readOnly: options.readOnly,
            disabled: options.disabled,
            deselectable: options.deselectable,
            controlled: options.value != null,
            loop: options.loop,
            previewOnHover: options.previewOnHover,
            onChange: (change) => _context.options.onValueChange?.call(change),
          );
          if (!options.readOnly) {
            controller.radio.setDefault(_score(options.defaultValue));
          }
        }
        request = controller.radio.focusRequest;
        detach = _context.listenTo(controller, sync);
      } else if (supplied == null) {
        controller.previewOnHover = options.previewOnHover;
        if (!options.previewOnHover) controller.preview(null);
        if (options.value case final value?) controller.syncValue(value);
        if (!options.readOnly) {
          controller.radio.setDefault(_score(options.defaultValue));
        }
      }
      sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      detach?.call();
      _focus = null;
      _pressed = null;
    });
  }

  final PrimitiveContext<SdkRatingOptions, double?> _context;
  late RatingController _controller;
  RatingController get controller => _controller;
  void Function(double score)? _focus, _pressed;

  double? _score(double? value) =>
      value == null ? null : controller.radio.parseRequestedValue!(value);

  double? get value => controller.value;
  int get max => controller.max;
  bool get readOnly => controller.readOnly;
  bool get disabled => controller.radio.disabled || _context.formDisabled;
  bool get required => _context.options.required;
  String label(double score) => _context.options.valueLabel(score, max);

  /// The renderer focuses the radio for this score.
  void bindFocusHandler(void Function(double score) focus) {
    if (_context.mounted) _focus = focus;
  }

  /// Runs after a press or arrow key selects a score, so a renderer can
  /// notify its form.
  void bindPressHandler(void Function(double score) pressed) {
    if (_context.mounted) _pressed = pressed;
  }

  /// Updates the inherited state of the rendered root when its fieldset changes.
  void setFormDisabled(bool disabled) => _context.setFormDisabled(disabled);

  /// Moves focus to the selected or first score.
  void focus() {
    if (!_context.mounted || disabled || readOnly) return;
    if (controller.radio.tabStop case final stop?) _focus?.call(stop);
  }

  bool setValue(double? next) =>
      _context.mounted && !disabled && controller.setValue(next);

  /// Restores the default score when the owning form resets.
  bool reset() => _context.mounted && !readOnly && controller.radio.reset();

  bool _press(double score) {
    if (!_context.mounted || disabled || readOnly) return false;
    final changed = controller.radio.press(score);
    if (changed) _pressed?.call(score);
    return changed;
  }

  bool _navigate(double from, String key, {bool rtl = false}) {
    if (!_context.mounted || disabled || readOnly) return false;
    final (delta, boundary) = switch (key) {
      'Home' => (-1, true),
      'End' => (1, true),
      'ArrowUp' => (1, false),
      'ArrowDown' => (-1, false),
      'ArrowLeft' => (rtl ? 1 : -1, false),
      'ArrowRight' => (rtl ? -1 : 1, false),
      _ => (0, false),
    };
    if (delta == 0) return false;
    final before = controller.radio.value;
    final target = controller.radio.navigate(from, delta, boundary: boundary);
    if (target == null) return true;
    if (controller.radio.value != before) _pressed?.call(target);
    _focus?.call(target);
    return true;
  }

  RatingStarState _item(int index) {
    final star = controller.itemState(index);
    return (
      index: star.index,
      fill: star.fill,
      checked: star.checked,
      highlighted: star.highlighted,
      disabled: disabled,
      readOnly: star.readOnly,
      scores: ratingItemValues(index, step: controller.step),
    );
  }

  RatingRadioState _radio(double score) => (
    score: score,
    value: ratingFormValue(score),
    label: label(score),
    checked: controller.radio.value == score,
    tabStop: !disabled && controller.radio.tabStop == score,
    disabled: disabled,
    press: ([_]) => _press(score),
    navigate: (key, {rtl = false}) => _navigate(score, key, rtl: rtl),
    hover: () {
      if (!disabled && _context.options.previewOnHover) {
        controller.preview(score);
      }
    },
  );

  RatingInputState _input(double score) => (
    value: ratingFormValue(score),
    checked: controller.radio.value == score,
    disabled: disabled,
    required: required,
    name: _context.options.name,
    form: _context.options.form,
  );

  Map<String, AgentMethod> _actions() => disabled || readOnly
      ? const {}
      : {
          'setValue': (args) {
            if (args.length != 1) return false;
            final target = args.single;
            if (target != null && target is! num) return false;
            final score = target is num ? _score(target.toDouble()) : null;
            if (target != null && score == null) return false;
            return value == score || controller.setValue(score);
          },
        };
}

final ratingPrimitive =
    PrimitiveDefinition<SdkRatingOptions, double?, RatingApi, RatingParts>(
      name: 'rating',
      schema: primitiveSchemas['rating']!,
      initial: (options) =>
          options.controller?.value ?? options.value ?? options.defaultValue,
      api: RatingApi._,
      observedKey: 'value',
      restore: (api, value) =>
          !api.disabled &&
          !api.readOnly &&
          (value == null || api._score(value) != null) &&
          api.controller.radio.restore(
            value == null ? null : api._score(value),
          ),
      agentActions: (_, api) => api._actions(),
      agentItems: (_, api) => [
        for (final score in api.controller.scores)
          AgentItem(
            ratingFormValue(score),
            api.label(score),
            disabled: api.disabled,
          ),
      ],
      parts: (context, api) => (
        root: PrimitiveSlot<void, RatingRootState>(
          (_) => (
            value: api.value,
            max: api.max,
            label: api.label(api.value ?? 0),
            readOnly: api.readOnly,
            disabled: api.disabled,
            leave: () => api.controller.preview(null),
          ),
        ),
        item: PrimitiveSlot<int, RatingStarState>(api._item),
        radio: PrimitiveSlot<double, RatingRadioState>(api._radio),
        input: PrimitiveSlot<double, RatingInputState>(api._input),
      ),
    );
