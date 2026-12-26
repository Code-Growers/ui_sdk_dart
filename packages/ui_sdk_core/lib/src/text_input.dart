import 'controller.dart';
import 'change_request.dart';
import 'observation.dart';

enum InputReason { input, clear, reset, imperative }

class InputChange extends ValueChange<String, InputReason> {
  InputChange(super.value, super.reason, {this.composing = false});
  final bool composing;
}

class InputController with ControllerNotifications {
  InputController({this.initial = '', this.onChange, this.controlled = false})
    : _value = initial;
  final String initial;
  final bool controlled;
  InputReason? _requestReason;
  final _request = ChangeRequest();
  final void Function(InputChange)? onChange;
  String _value;
  String get value => _value;
  late final _latest = LatestValue<String>(() => _value);
  final _observers = <ObservedControl>{};
  bool _password = false;

  /// Whether a field for this text was a password. It stays private for
  /// agents while the field shows it.
  bool get holdsPassword => _password || this is PasswordController;

  /// Notes that a field for this text is a password now. A renderer calls it
  /// while the field hides what a person types.
  void notePassword() => _password = true;
  bool get filled => value.isNotEmpty;
  bool setValue(
    String text, {
    InputReason reason = InputReason.imperative,
    bool composing = false,
  }) {
    if (_latest.value == text) return false;
    return _request.run(
      () {
        final event = InputChange(text, reason, composing: composing);
        _requestReason = reason;
        try {
          onChange?.call(event);
        } finally {
          _requestReason = null;
        }
        return !event.cancelled;
      },
      () {
        if (controlled) {
          _latest.ask(text);
        } else {
          syncValue(text, reason: reason);
        }
      },
    );
  }

  void syncValue(String text, {InputReason? reason}) {
    final source = reason ?? _requestReason ?? InputReason.imperative;
    _request.sync(() {
      _latest.clear();
      if (_value == text) return;
      final previous = _value;
      _value = text;
      for (final observer in _observers.toList()) {
        observer.change('value', previous, text, source.name);
      }
      notifyListeners();
    });
  }

  bool clear() => setValue('', reason: InputReason.clear);
  bool reset() => setValue(initial, reason: InputReason.reset);
}

enum PasswordReason { toggle, submit, reset, pageHidden, imperative }

class PasswordController extends InputController {
  PasswordController({
    super.initial,
    super.onChange,
    super.controlled,
    this.controlledVisibility = false,
    bool visible = false,
    this.onVisibility,
  }) : _visible = visible;
  final void Function(ValueChange<bool, PasswordReason>)? onVisibility;
  final bool controlledVisibility;
  bool _visible;
  final _visibilityRequest = ChangeRequest();
  late final _latestVisible = LatestValue<bool>(() => _visible);
  bool get visible => _visible;
  bool setVisible(
    bool value, {
    PasswordReason reason = PasswordReason.imperative,
  }) {
    if (value == _latestVisible.value) return false;
    return _visibilityRequest.run(
      () {
        final change = ValueChange(value, reason);
        onVisibility?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlledVisibility) {
          _latestVisible.ask(value);
        } else {
          syncVisible(value);
        }
      },
    );
  }

  /// Shows or hides the password.
  bool toggleVisible({PasswordReason reason = PasswordReason.toggle}) =>
      setVisible(!_latestVisible.value, reason: reason);

  void syncVisible(bool value) => _visibilityRequest.sync(() {
    _latestVisible.clear();
    if (_visible == value) return;
    _visible = value;
    notifyListeners();
  });

  @override
  bool reset() {
    final hidden = setVisible(false, reason: PasswordReason.reset);
    return super.reset() || hidden;
  }
}

enum TextareaSubmitShortcut {
  enter,
  modEnter;

  bool matches({
    required bool shift,
    required bool modifier,
    required bool alt,
    required bool composing,
  }) =>
      !shift && !composing && (this == modEnter ? modifier : !modifier && !alt);
}

/// Connects a mounted text editor to its nearest observation scope.
class InputObservationBinding with ObservationPlacement {
  bool Function()? _locked, _resolveSecret;
  String? Function()? _resolvePlaceholder;
  (ObservationRegistry?, InputController, String, String?, bool)? _identity;
  ObservedControl? _entry;
  void bind(
    ObservationRegistry? registry,
    InputController controller, {
    required String component,
    bool Function()? locked,
    String? label,
    bool secret = false,
    bool Function()? resolveSecret,
    String? Function()? resolvePlaceholder,
  }) {
    _entry?.noteHeld();
    _locked = locked;
    _resolveSecret = resolveSecret;
    _resolvePlaceholder = resolvePlaceholder;
    final identity = (registry, controller, component, label, secret);
    if (identity == _identity) return;
    _dispose(private: secret);
    _identity = identity;
    if (registry == null) return;
    final entry = registry.attach(
      component,
      resolvePosition: currentPosition,
      resolveSections: currentSections,
      resolveRow: currentRow,
      label: label,
      secret: secret || controller is PasswordController,
      resolveSecret: () =>
          controller.holdsPassword ||
          isInSecretScope() ||
          _resolveSecret?.call() == true,
      hidden: isInHiddenScope,
      placement: this,
      resolveConfirm: () => surroundingConfirm?.call(),
      // What a person must approve stops at what covers it meanwhile.
      inert: () =>
          surroundingConfirm?.call() != null &&
          surroundingInert?.call() == true,
      resolvePlaceholder: () => _resolvePlaceholder?.call(),
      read: () => {'value': controller.value},
      actions: () => _locked?.call() == true
          ? const {}
          : {
              'setValue': (args) =>
                  args.length == 1 &&
                  args.first is String &&
                  (args.first == controller.value ||
                      controller.setValue(args.first as String) &&
                          controller.value == args.first),
              'clear': (args) =>
                  args.isEmpty &&
                  (!controller.filled ||
                      controller.clear() && !controller.filled),
            },
      restore: (key, expected, next) =>
          _locked?.call() != true &&
          key == 'value' &&
          controller.value == expected &&
          next is String &&
          (controller.value == next || controller.setValue(next)) &&
          controller.value == next,
    );
    _entry = entry;
    controller._observers.add(entry);
  }

  void dispose() => _dispose();
  void _dispose({bool private = false}) {
    if (_entry case final entry?) {
      _identity?.$2._observers.remove(entry);
      entry.detach(private: private);
    }
    _entry = null;
    _identity = null;
  }
}

bool sensitiveAutofill(Iterable<String> hints) => hints.any((hint) {
  final key = hint.toLowerCase();
  return key.contains('password') ||
      key.startsWith('cc-') ||
      key.startsWith('creditcard') ||
      key == 'one-time-code' ||
      key == 'onetimecode';
});
