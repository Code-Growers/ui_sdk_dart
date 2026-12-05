import 'change_source.dart' show withChangeEvent;
import 'controller.dart';
import 'otp_input.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

class SdkOtpInputOptions {
  /// Renders [controller]'s code.
  const SdkOtpInputOptions({
    required OtpController this.controller,
    this.name,
    this.form,
    this.required = false,
    this.autoComplete = 'one-time-code',
    this.inputMode,
  }) : value = null,
       defaultValue = '',
       onValueChange = null,
       onValueCommit = null,
       maxLength = 6,
       pattern = OtpPattern.digits,
       customPattern = null,
       disabled = false,
       readOnly = false;

  /// Creates a controller for each mount. A non-null [value] gives ownership
  /// of the code to the caller.
  const SdkOtpInputOptions.declarative({
    this.value,
    this.defaultValue = '',
    this.onValueChange,
    this.onValueCommit,
    this.maxLength = 6,
    this.pattern = OtpPattern.digits,
    this.customPattern,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.autoComplete = 'one-time-code',
    this.inputMode,
  }) : controller = null;

  final OtpController? controller;
  final String? value;
  final String defaultValue;
  final void Function(ValueChange<String, OtpReason> change)? onValueChange;
  final void Function(String value, OtpReason reason)? onValueCommit;
  final int maxLength;
  final OtpPattern pattern;
  final RegExp? customPattern;
  final bool disabled, readOnly, required;
  final String? name, form, inputMode;
  final String autoComplete;
}

/// The single native editor behind the slots.
typedef OtpControlState = ({
  String value,
  OtpSelection selection,
  int length,
  bool disabled,
  bool readOnly,
  bool required,
  String? name,
  String? form,
  String autoComplete,
  String inputMode,

  /// The validation pattern, which a short code may not need.
  String? Function({required bool tooShort}) pattern,
  bool Function(String text, int caret, {OtpReason reason, bool deleting}) edit,
  bool Function(String text, {OtpReason reason}) insert,
  String? Function(String text) normalize,
  bool Function(String key, {bool rtl}) key,
  void Function(int start, int end) select,
  void Function(bool focused) focus,
});
typedef OtpRootState = ({
  String value,
  bool complete,
  bool filled,
  bool focused,
  bool disabled,
});
typedef OtpSlotState = ({
  int index,
  String? character,
  bool active,
  bool caret,
  bool disabled,
  void Function() press,
});
typedef OtpInputParts = ({
  PrimitiveSlot<void, OtpRootState> root,
  PrimitiveSlot<void, OtpControlState> control,
  PrimitiveSlot<void, ({bool disabled})> group,
  PrimitiveSlot<int, OtpSlotState> slot,
  PrimitiveSlot<void, ({bool disabled})> separator,
});

class OtpInputApi {
  OtpInputApi._(this._context) {
    SdkOtpInputOptions? previous;
    void Function()? detach;
    void sync() {
      if (_controller.focusRequest != _request) {
        _request = _controller.focusRequest;
        _focus?.call();
      }
      if (!_context.setState(_controller.value)) _context.notifyListeners();
    }

    void bind(SdkOtpInputOptions options) {
      final old = previous;
      previous = options;
      final supplied = options.controller;
      final replace =
          old == null ||
          !identical(old.controller, supplied) ||
          supplied == null &&
              ((old.value == null) != (options.value == null) ||
                  old.defaultValue != options.defaultValue ||
                  old.maxLength != options.maxLength ||
                  old.pattern != options.pattern ||
                  old.customPattern?.pattern !=
                      options.customPattern?.pattern ||
                  old.disabled != options.disabled ||
                  old.readOnly != options.readOnly);
      if (replace) {
        detach?.call();
        final before = old == null ? null : _controller;
        _controller =
            supplied ??
            OtpController(
              length: options.maxLength,
              pattern: options.pattern,
              customPattern: options.customPattern,
              initial: options.defaultValue,
              disabled: options.disabled,
              readOnly: options.readOnly,
              controlled: options.value != null,
              onChange: (change) =>
                  _context.options.onValueChange?.call(change),
              onCommit: (value, reason) =>
                  _context.options.onValueCommit?.call(value, reason),
            );
        final current = options.value ?? before?.value;
        if (supplied == null && current != null) {
          _controller.syncValue(current);
        }
        _request = _controller.focusRequest;
        detach = _context.listenTo(_controller, sync);
      } else if (options.value case final value? when supplied == null) {
        _controller.syncValue(value);
      }
      sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() => detach?.call());
  }

  final PrimitiveContext<SdkOtpInputOptions, String> _context;
  late OtpController _controller;
  int _request = 0;
  void Function()? _focus;

  OtpController get controller => _controller;
  SdkOtpInputOptions get options => _context.options;
  String get value => _controller.value;
  bool get disabled => _controller.disabled || _context.formDisabled;
  bool get locked => disabled || _controller.readOnly;

  /// Focuses the rendered control when a slot press asks for it.
  void bindFocusHandler(void Function() focus) => _focus = focus;

  /// Sets the code. The [event] behind the change reaches onValueChange.
  bool setValue(String code, {Object? event}) =>
      _context.mounted &&
      withChangeEvent(event, () => controller.setValue(code));

  /// Restores the default code when the owning form resets.
  bool reset() => _context.mounted && controller.reset();

  OtpControlState _control() {
    final c = _controller;
    return (
      value: c.editingValue,
      selection: c.editingSelection,
      length: c.length,
      disabled: disabled,
      readOnly: c.readOnly,
      required: options.required,
      name: options.name,
      form: options.form,
      autoComplete: options.autoComplete,
      inputMode:
          options.inputMode ??
          (c.pattern == OtpPattern.digits && c.customPattern == null
              ? 'numeric'
              : 'text'),
      pattern: ({required tooShort}) => !tooShort
          ? '${c.characterClass}{${c.length}}'
          : c.customPattern == null
          ? '${c.characterClass}*'
          : null,
      edit: (text, caret, {reason = OtpReason.input, deleting = false}) =>
          _context.mounted &&
          !locked &&
          c.edit(text, caret, reason: reason, deleting: deleting),
      insert: (text, {reason = OtpReason.paste}) =>
          _context.mounted && !locked && c.insert(text, reason: reason),
      normalize: c.normalizeInsertion,
      key: (key, {rtl = false}) =>
          _context.mounted && !disabled && c.key(key, rtl: rtl),
      select: (start, end) {
        if (_context.mounted) c.select(start, end);
      },
      focus: (focused) {
        if (_context.mounted) c.didFocus(focused && !disabled);
      },
    );
  }

  OtpSlotState _slot(int index) {
    final slots = _controller.slots;
    final slot = index >= 0 && index < slots.length ? slots[index] : null;
    return (
      index: index,
      character: slot?.character,
      active: slot?.active ?? false,
      caret: slot?.caret ?? false,
      disabled: disabled,
      press: () {
        if (_context.mounted && !disabled) _controller.pressSlot(index);
      },
    );
  }
}

final otpInputPrimitive =
    PrimitiveDefinition<SdkOtpInputOptions, String, OtpInputApi, OtpInputParts>(
      name: 'otp-input',
      schema: primitiveSchemas['otpInput']!,
      initial: (options) =>
          options.controller?.value ?? options.value ?? options.defaultValue,
      api: OtpInputApi._,
      observedKey: 'value',
      restore: (api, value) => api.setValue(value),
      agentActions: (_, api) => api.locked
          ? const {}
          : {
              'setValue': (args) {
                if (args.length != 1 || args.single is! String) return false;
                api.controller.setValue(args.single as String);
                return api.value == args.single;
              },
              'clear': (args) => args.isEmpty && api.controller.clear(),
            },
      parts: (_, api) => (
        root: PrimitiveSlot<void, OtpRootState>(
          (_) => (
            value: api.value,
            complete: api.controller.complete,
            filled: api.value.isNotEmpty,
            focused: api.controller.focused && !api.disabled,
            disabled: api.disabled,
          ),
        ),
        control: PrimitiveSlot<void, OtpControlState>((_) => api._control()),
        group: PrimitiveSlot<void, ({bool disabled})>(
          (_) => (disabled: api.disabled),
        ),
        slot: PrimitiveSlot<int, OtpSlotState>(api._slot),
        separator: PrimitiveSlot<void, ({bool disabled})>(
          (_) => (disabled: api.disabled),
        ),
      ),
    );
