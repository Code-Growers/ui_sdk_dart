import 'controller.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'text_input.dart';

class SdkInputOptions {
  /// Renders [controller]'s text.
  const SdkInputOptions({
    required InputController this.controller,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.autoResize = false,
    this.submitShortcut,
    this.onSubmit,
    this.onVisibleChange,
  }) : value = null,
       defaultValue = '',
       onValueChange = null,
       visible = null,
       defaultVisible = false;

  /// Creates a controller for each mount. A non-null [value] gives ownership
  /// of the text to the caller, and a non-null [visible] ownership of a
  /// password's visibility.
  const SdkInputOptions.declarative({
    this.value,
    this.defaultValue = '',
    this.onValueChange,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.autoResize = false,
    this.submitShortcut,
    this.onSubmit,
    this.visible,
    this.defaultVisible = false,
    this.onVisibleChange,
  }) : controller = null;

  final InputController? controller;
  final String? value;
  final String defaultValue;
  final void Function(InputChange change)? onValueChange;
  final bool disabled, readOnly, required;

  /// The control's name and form owner.
  final String? name, form;

  /// A textarea grows with its text.
  final bool autoResize;

  /// The key that submits a textarea, through [onSubmit] or its form.
  final TextareaSubmitShortcut? submitShortcut;
  final void Function(String value)? onSubmit;

  /// A password's visibility.
  final bool? visible;
  final bool defaultVisible;
  final void Function(ValueChange<bool, PasswordReason> change)?
  onVisibleChange;
}

enum TextSubmitResult {
  /// The key does not submit.
  none,

  /// [SdkInputOptions.onSubmit] received the text.
  submitted,

  /// Submit the owning form, as Enter does in a single-line input.
  submitForm,
}

/// The editable control. Call [edit] with each input event's text, and
/// [submitKey] for Enter in a textarea. [type] is the input type a password
/// control uses.
typedef TextControlState = ({
  String value,
  bool filled,
  bool disabled,
  bool readOnly,
  bool required,
  String? name,
  String? form,
  bool autoResize,
  String type,
  bool Function(String text, {bool composing}) edit,
  TextSubmitResult Function({
    required bool shift,
    required bool modifier,
    required bool alt,
    required bool composing,
  })
  submitKey,
});
typedef TextRootState = ({
  String value,
  bool filled,
  bool disabled,
  bool visible,
});

/// A password's visibility toggle.
typedef PasswordToggleState = ({
  bool visible,
  bool disabled,
  void Function() press,
});

typedef InputParts = ({PrimitiveSlot<void, TextControlState> root});
typedef PasswordInputParts = ({
  PrimitiveSlot<void, TextRootState> root,
  PrimitiveSlot<void, TextControlState> control,
  PrimitiveSlot<void, PasswordToggleState> toggle,
});

class TextInputApi {
  TextInputApi._(this._context, this.password) {
    SdkInputOptions? previous;
    void Function()? detach;
    void sync() {
      if (!_context.setState(controller.value)) _context.notifyListeners();
    }

    void bind(SdkInputOptions options) {
      final old = previous;
      previous = options;
      final supplied = options.controller;
      final replace =
          old == null ||
          !identical(old.controller, supplied) ||
          supplied == null &&
              ((old.value == null) != (options.value == null) ||
                  old.defaultValue != options.defaultValue ||
                  (old.visible == null) != (options.visible == null));
      if (replace) {
        detach?.call();
        final before = old == null ? null : _controller;
        final initial = options.value ?? before?.value ?? options.defaultValue;
        void onChange(InputChange change) =>
            _context.options.onValueChange?.call(change);
        final created =
            supplied ??
            (password
                ? PasswordController(
                    initial: options.defaultValue,
                    onChange: onChange,
                    controlled: options.value != null,
                    controlledVisibility: options.visible != null,
                    visible:
                        options.visible ??
                        (before is PasswordController
                            ? before.visible
                            : options.defaultVisible),
                    onVisibility: (change) =>
                        _context.options.onVisibleChange?.call(change),
                  )
                : InputController(
                    initial: options.defaultValue,
                    onChange: onChange,
                    controlled: options.value != null,
                  ));
        if (supplied == null && created.value != initial) {
          created.syncValue(initial);
        }
        if (supplied == null && before?.holdsPassword == true) {
          created.notePassword();
        }
        _controller = created;
        detach = _context.listenTo(controller, sync);
      } else if (supplied == null) {
        if (options.value case final value?) controller.syncValue(value);
        if ((options.visible, controller) case (
          final bool visible,
          final PasswordController password,
        )) {
          password.syncVisible(visible);
        }
      }
      sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() => detach?.call());
  }

  final PrimitiveContext<SdkInputOptions, String> _context;
  final bool password;
  late InputController _controller;
  InputController get controller => _controller;

  SdkInputOptions get options => _context.options;
  String get value => controller.value;
  bool get disabled => options.disabled || _context.formDisabled;
  bool get locked => disabled || options.readOnly;
  bool get visible => switch (controller) {
    final PasswordController password => password.visible,
    _ => true,
  };

  bool setValue(String text) =>
      _context.mounted && !locked && controller.setValue(text);

  /// Empties the text from code. Like [setValue], its change reports
  /// [InputReason.imperative]; a clear button reports [InputReason.clear].
  bool clear() =>
      _context.mounted &&
      !locked &&
      controller.setValue('', reason: InputReason.imperative);

  /// Restores the default text when the owning form resets. A password hides.
  bool reset() => _context.mounted && controller.reset();

  /// Hides a password before its form submits or the page is hidden.
  void hide(PasswordReason reason) {
    if (controller case final PasswordController password
        when _context.mounted) {
      password.setVisible(false, reason: reason);
    }
  }

  /// Updates the inherited state of the rendered root when its fieldset changes.
  void setFormDisabled(bool disabled) => _context.setFormDisabled(disabled);

  TextControlState _control() => (
    value: value,
    filled: controller.filled,
    disabled: disabled,
    readOnly: options.readOnly,
    required: options.required,
    name: options.name,
    form: options.form,
    autoResize: options.autoResize,
    type: password && !visible ? 'password' : 'text',
    edit: (text, {composing = false}) =>
        _context.mounted &&
        !locked &&
        controller.setValue(
          text,
          reason: InputReason.input,
          composing: composing,
        ),
    submitKey:
        ({
          required shift,
          required modifier,
          required alt,
          required composing,
        }) {
          final shortcut = options.submitShortcut;
          if (!_context.mounted ||
              disabled ||
              shortcut == null ||
              !shortcut.matches(
                shift: shift,
                modifier: modifier,
                alt: alt,
                composing: composing,
              )) {
            return TextSubmitResult.none;
          }
          if (options.onSubmit case final submit?) {
            submit(value);
            return TextSubmitResult.submitted;
          }
          return TextSubmitResult.submitForm;
        },
  );

  Map<String, AgentMethod> _actions() => locked
      ? const {}
      : {
          'setValue': (args) {
            if (args.length != 1 || args.single is! String) return false;
            controller.setValue(args.single as String);
            return value == args.single;
          },
          'clear': (args) {
            if (args.isNotEmpty) return false;
            controller.clear();
            return value.isEmpty;
          },
          if (controller case final PasswordController password)
            'setVisible': (args) {
              if (args.length != 1 || args.single is! bool) return false;
              final visible = args.single as bool;
              return password.visible == visible ||
                  password.setVisible(visible, reason: PasswordReason.toggle) &&
                      password.visible == visible;
            },
        };
}

PrimitiveDefinition<SdkInputOptions, String, TextInputApi, P> _text<P>(
  String name,
  String schema, {
  bool password = false,
  required P Function(PrimitiveContext<SdkInputOptions, String>, TextInputApi)
  parts,
}) => PrimitiveDefinition(
  name: name,
  schema: primitiveSchemas[schema]!,
  initial: (options) =>
      options.controller?.value ?? options.value ?? options.defaultValue,
  api: (context) => TextInputApi._(context, password),
  observedKey: 'value',
  secretOptions: (options) =>
      password || options.controller?.holdsPassword == true,
  // How a password shows isn't what it holds.
  agentState: password ? (_, api) => {'visible': api.visible} : null,
  restore: (api, value) => api.setValue(value),
  agentActions: (_, api) => api._actions(),
  parts: parts,
);

final inputPrimitive = _text<InputParts>(
  'input',
  'input',
  parts: (_, api) =>
      (root: PrimitiveSlot<void, TextControlState>((_) => api._control())),
);

final textareaPrimitive = _text<InputParts>(
  'textarea',
  'textarea',
  parts: (_, api) =>
      (root: PrimitiveSlot<void, TextControlState>((_) => api._control())),
);

/// A password field whose text agents never read.
final passwordInputPrimitive = _text<PasswordInputParts>(
  'password-input',
  'passwordInput',
  password: true,
  parts: (_, api) => (
    root: PrimitiveSlot<void, TextRootState>(
      (_) => (
        value: api.value,
        filled: api.controller.filled,
        disabled: api.disabled,
        visible: api.visible,
      ),
    ),
    control: PrimitiveSlot<void, TextControlState>((_) => api._control()),
    toggle: PrimitiveSlot<void, PasswordToggleState>(
      (_) => (
        visible: api.visible,
        disabled: api.disabled,
        press: () {
          if (api.controller case final PasswordController password
              when api._context.mounted && !api.disabled) {
            password.toggleVisible();
          }
        },
      ),
    ),
  ),
);
