import 'dart:async';

import 'controller.dart';
import 'number_input.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'repeat_while_held.dart';

class SdkNumberInputOptions {
  /// Renders [controller]'s value, range, steps and format.
  const SdkNumberInputOptions({
    required NumberInputController this.controller,
    this.required = false,
    this.name,
    this.form,
  }) : value = null,
       defaultValue = null,
       onValueChange = null,
       onValueCommit = null,
       min = double.negativeInfinity,
       max = double.infinity,
       step = null,
       largeStep = null,
       smallStep = null,
       format = null,
       locale = null,
       wheel = false,
       disabled = false,
       readOnly = false;

  /// Creates a number input for each mount. A non-null [value] gives
  /// ownership of the value to the caller.
  const SdkNumberInputOptions.declarative({
    this.value,
    this.defaultValue,
    this.onValueChange,
    this.onValueCommit,
    this.min = double.negativeInfinity,
    this.max = double.infinity,
    this.step,
    this.largeStep,
    this.smallStep,
    this.format,
    this.locale,
    this.wheel = false,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
  }) : controller = null;

  final NumberInputController? controller;
  final double? value, defaultValue;
  final void Function(ValueChange<double?, NumberInputReason>)? onValueChange;

  /// Runs once when an edit, key press, button press, wheel or scrub ends.
  final void Function(double? value, NumberInputReason reason)? onValueCommit;
  final double min, max;
  final double? step, largeStep, smallStep;
  final NumberInputFormat? format;
  final String? locale;

  /// Whether the wheel steps the focused field.
  final bool wheel;
  final bool disabled, readOnly, required;

  /// The hidden input's name and form owner.
  final String? name, form;
}

typedef NumberInputRootState = ({
  double? value,
  String text,
  bool disabled,
  bool readOnly,
  bool required,
  bool editing,
  bool scrubbing,
});
typedef NumberInputGroupState = ({bool disabled, bool readOnly});

/// The text field. Use [accepts] before an insertion, [type] for each edit,
/// [commit] on blur, [key] and [keyUp] for keys, and [wheel] for wheel events
/// while the field has focus.
typedef NumberInputControlState = ({
  String text,
  double? value,
  String? valueText,
  double min,
  double max,
  NumberInputMode inputMode,
  bool disabled,
  bool readOnly,
  bool required,
  bool Function(String draft) accepts,
  void Function(String text) type,
  void Function() commit,
  bool Function(String key, {bool shift, bool alt}) key,
  void Function() keyUp,
  bool Function(double deltaY, {double deltaX, bool shift, bool alt, bool ctrl})
  wheel,
});

/// An increment or decrement button. Call [pressStart] on pointer or key
/// down to step and repeat while held, and [pressEnd] on release. A
/// deferred tap, for touch and pen, steps on release instead.
typedef NumberInputStepState = ({
  bool disabled,
  void Function({bool deferTap}) pressStart,
  void Function({bool cancelled}) pressEnd,
  bool Function() press,
});

/// A surface that changes the value by dragging. Pass pointer movement along
/// its axis to [move]; [end] commits the scrub.
typedef NumberInputScrubState = ({
  bool scrubbing,
  bool disabled,
  bool Function() start,
  void Function(double delta, {NumberStep size}) move,
  void Function({bool focusOnClick}) end,
});
typedef NumberInputScrubCursorState = ({bool visible});
typedef NumberInputHiddenState = ({
  String value,
  String? name,
  String? form,
  bool disabled,
  bool required,
});

typedef NumberInputParts = ({
  PrimitiveSlot<void, NumberInputRootState> root,
  PrimitiveSlot<void, NumberInputGroupState> group,
  PrimitiveSlot<void, NumberInputControlState> control,
  PrimitiveSlot<bool, NumberInputStepState> increment,
  PrimitiveSlot<bool, NumberInputStepState> decrement,
  PrimitiveSlot<double, NumberInputScrubState> scrubArea,
  PrimitiveSlot<void, NumberInputScrubCursorState> scrubAreaCursor,
  PrimitiveSlot<void, NumberInputHiddenState> hiddenInput,
});

class NumberInputApi {
  NumberInputApi._(this._context) {
    SdkNumberInputOptions? previous;
    void Function()? detach;
    var request = 0;
    void sync() {
      if (request != controller.focusRequest) {
        request = controller.focusRequest;
        _focus?.call();
      }
      if (!_context.setState(controller.value)) _context.notifyListeners();
    }

    void bind(SdkNumberInputOptions options) {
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
                  old.smallStep != options.smallStep ||
                  old.format != options.format ||
                  old.locale != options.locale ||
                  old.wheel != options.wheel ||
                  old.disabled != options.disabled ||
                  old.readOnly != options.readOnly);
      if (replace) {
        detach?.call();
        _endPresses();
        final previousController = old == null ? null : _controller;
        previousController?.setFormDisabled(this, false);
        _controller =
            supplied ??
            NumberInputController(
              initial: options.value ?? previousController?.value,
              defaultValue: options.defaultValue,
              min: options.min,
              max: options.max,
              step: options.step,
              largeStep: options.largeStep,
              smallStep: options.smallStep,
              formatOptions: options.format,
              locale: options.locale,
              wheel: options.wheel,
              disabled: options.disabled,
              readOnly: options.readOnly,
              controlled: options.value != null,
              onChange: (change) =>
                  _context.options.onValueChange?.call(change),
              onCommit: (value, reason) =>
                  _context.options.onValueCommit?.call(value, reason),
            );
        if (_inheritedLocale case final locale?) {
          controller.setInheritedLocale(locale);
        }
        controller.setFormDisabled(this, _context.formDisabled);
        request = controller.focusRequest;
        final owner = controller;
        final stopEvents = owner.listenFormEvents(
          (event) => _formEvent?.call(event),
        );
        final stopController = _context.listenTo(owner, sync);
        detach = () {
          stopEvents();
          stopController();
          owner.setFormDisabled(this, false);
          // Listeners can't rebuild while the tree changes.
          scheduleMicrotask(() {
            if (!_context.mounted || !identical(owner, _controller)) {
              owner.setFocused(false);
            }
          });
        };
        if (_focused) {
          scheduleMicrotask(() {
            if (_context.mounted && identical(owner, _controller)) {
              owner.setFocused(_focused);
            }
          });
        }
      } else if (supplied == null) {
        if (options.value case final value?) controller.syncValue(value);
        controller.setDefault(options.defaultValue);
      }
      sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    // A disabled fieldset also locks the controller's other surfaces.
    _context.listenTo(_context, () {
      controller.setFormDisabled(this, _context.formDisabled);
    });
    _context.onDispose(() {
      _endPresses();
      _wheelTimer?.cancel();
      detach?.call();
      _focus = null;
      _formEvent = null;
    });
  }

  final PrimitiveContext<SdkNumberInputOptions, double?> _context;
  late NumberInputController _controller;
  NumberInputController get controller => _controller;
  void Function()? _focus;
  void Function(NumberFormEvent event)? _formEvent;
  String? _inheritedLocale;
  bool _focused = false;
  Timer? _wheelTimer;
  final _presses = <int, RepeatPress>{};
  NumberScrubSession? _scrub;

  double? get value => controller.value;
  bool get disabled => controller.isDisabled || _context.formDisabled;
  bool get readOnly => controller.readOnly;
  bool get required => _context.options.required;
  bool get locked => disabled || readOnly;

  /// The renderer focuses the text field.
  void bindFocusHandler(void Function() focus) {
    if (_context.mounted) _focus = focus;
  }

  /// The renderer dispatches native input and change events for the form.
  void bindFormEventHandler(void Function(NumberFormEvent event) handler) {
    if (_context.mounted) _formEvent = handler;
  }

  /// The renderer supplies the page language when no locale or format is set.
  void inheritLocale(String? locale) {
    if (!_context.mounted || locale == null) return;
    _inheritedLocale = locale;
    if (controller.inheritsLocale) controller.setInheritedLocale(locale);
  }

  /// Updates the inherited state of the rendered root when its fieldset changes.
  void setFormDisabled(bool disabled) => _context.setFormDisabled(disabled);

  void focus() {
    if (_context.mounted) controller.focus();
  }

  bool setValue(double? next) =>
      _context.mounted && !locked && controller.setValue(next);

  /// The renderer reports when the text field gains and loses focus. A focused
  /// field shows its value without group separators.
  void setFocused(bool focused) {
    if (!_context.mounted) return;
    _focused = focused;
    controller.setFocused(focused);
  }

  /// Restores the default value when the owning form resets.
  bool reset() => _context.mounted && controller.reset();

  bool _wheel(
    double deltaY, {
    double deltaX = 0,
    bool shift = false,
    bool alt = false,
    bool ctrl = false,
  }) {
    if (!controller.wheel ||
        locked ||
        ctrl ||
        deltaY == 0 ||
        deltaX.abs() > deltaY.abs()) {
      return false;
    }
    controller.stepBy(
      deltaY < 0 ? 1 : -1,
      size: shift
          ? NumberStep.large
          : alt
          ? NumberStep.small
          : NumberStep.normal,
      reason: NumberInputReason.wheel,
    );
    _wheelTimer?.cancel();
    _wheelTimer = Timer(
      const Duration(milliseconds: 300),
      () => controller.endInteraction(only: NumberInputReason.wheel),
    );
    return true;
  }

  NumberInputReason _stepReason(int direction) => direction > 0
      ? NumberInputReason.incrementPress
      : NumberInputReason.decrementPress;

  bool _stepDisabled(int direction, bool own) =>
      own || locked || !controller.canStep(direction);

  NumberInputStepState _step(int direction, bool own) => (
    disabled: _stepDisabled(direction, own),
    pressStart: ({deferTap = false}) {
      if (!_context.mounted || _stepDisabled(direction, own)) return;
      _presses.remove(direction)?.end(cancelled: true);
      final press = _presses[direction] = RepeatPress(
        deferTap: deferTap,
        step: () =>
            controller.stepBy(direction, reason: _stepReason(direction)),
        disabled: () => !_context.mounted || _stepDisabled(direction, own),
      );
      press.start();
    },
    pressEnd: ({cancelled = false}) {
      final press = _presses.remove(direction);
      if (press == null) return;
      press.end(cancelled: cancelled);
      controller.endPress(_stepReason(direction));
    },
    press: () {
      if (!_context.mounted || _stepDisabled(direction, own)) return false;
      final changed = controller.stepBy(
        direction,
        reason: _stepReason(direction),
      );
      controller.endPress(_stepReason(direction));
      return changed;
    },
  );

  void _endPresses() {
    for (final press in _presses.values) {
      press.end(cancelled: true);
    }
    _presses.clear();
    final scrub = _scrub;
    _scrub = null;
    if (scrub != null && identical(scrub.controller, _controller)) {
      scrub.finish();
    }
  }

  NumberInputScrubState _scrubArea(double pixelsPerStep) => (
    scrubbing: controller.scrubbing,
    disabled: locked,
    start: () {
      if (!_context.mounted || locked || _scrub != null) return false;
      _scrub = controller.beginScrub(pixelsPerStep: pixelsPerStep);
      return _scrub != null;
    },
    move: (delta, {size = NumberStep.normal}) =>
        _scrub?.move(delta, size: size),
    end: ({focusOnClick = false}) {
      final scrub = _scrub;
      _scrub = null;
      scrub?.finish(focusOnClick: focusOnClick);
    },
  );

  NumberInputControlState _control() => (
    text: controller.text,
    value: value,
    valueText: value == null ? null : controller.display(value),
    min: controller.min,
    max: controller.max,
    inputMode: controller.inputMode(),
    disabled: disabled,
    readOnly: readOnly,
    required: required,
    accepts: controller.acceptsDraft,
    type: (text) {
      if (!locked) controller.type(text);
    },
    commit: () {
      if (_context.mounted) controller.commitText();
    },
    key: (key, {shift = false, alt = false}) =>
        _context.mounted &&
        !locked &&
        controller.key(key, shift: shift, alt: alt),
    keyUp: () {
      if (_context.mounted) {
        controller.endInteraction(only: NumberInputReason.stepKey);
      }
    },
    wheel: _wheel,
  );

  Map<String, AgentMethod> _actions() => locked
      ? const {}
      : {
          'setValue': (args) {
            if (args.length != 1) return false;
            final target = args.single;
            if (target != null && (target is! num || !target.isFinite)) {
              return false;
            }
            final next = (target as num?)?.toDouble();
            if (next != null &&
                (next < controller.min || next > controller.max)) {
              return false;
            }
            controller.setValue(next);
            return next == null ? value == null : value != null;
          },
          ...controller.observationActions(),
        };
}

final numberInputPrimitive =
    PrimitiveDefinition<
      SdkNumberInputOptions,
      double?,
      NumberInputApi,
      NumberInputParts
    >(
      name: 'number-input',
      schema: primitiveSchemas['numberInput']!,
      initial: (options) =>
          options.controller?.value ?? options.value ?? options.defaultValue,
      api: NumberInputApi._,
      observedKey: 'value',
      restore: (api, value) =>
          !api.locked &&
          api.controller.restoreFormValue(value == null ? '' : '$value'),
      agentActions: (_, api) => api._actions(),
      parts: (context, api) => (
        root: PrimitiveSlot<void, NumberInputRootState>(
          (_) => (
            value: api.value,
            text: api.controller.text,
            disabled: api.disabled,
            readOnly: api.readOnly,
            required: api.required,
            editing: api.controller.editing,
            scrubbing: api.controller.scrubbing,
          ),
        ),
        group: PrimitiveSlot<void, NumberInputGroupState>(
          (_) => (disabled: api.disabled, readOnly: api.readOnly),
        ),
        control: PrimitiveSlot<void, NumberInputControlState>(
          (_) => api._control(),
        ),
        increment: PrimitiveSlot<bool, NumberInputStepState>(
          (disabled) => api._step(1, disabled),
        ),
        decrement: PrimitiveSlot<bool, NumberInputStepState>(
          (disabled) => api._step(-1, disabled),
        ),
        scrubArea: PrimitiveSlot<double, NumberInputScrubState>(api._scrubArea),
        scrubAreaCursor: PrimitiveSlot<void, NumberInputScrubCursorState>(
          (_) => (visible: api.controller.scrubbing),
        ),
        hiddenInput: PrimitiveSlot<void, NumberInputHiddenState>(
          (_) => (
            value: api.controller.formValue,
            name: context.options.name,
            form: context.options.form,
            disabled: api.disabled,
            required: api.required,
          ),
        ),
      ),
    );
