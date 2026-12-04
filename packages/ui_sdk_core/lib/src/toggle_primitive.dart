import 'controller.dart';
import 'primitive.dart';

enum PressReason { press, imperative }

class ToggleOptions {
  const ToggleOptions({
    this.pressed,
    this.defaultPressed = false,
    this.disabled = false,
    this.onChange,
    this.controller,
    this.onFocus,
  });
  final ToggleController? controller;
  final void Function()? onFocus;
  final bool? pressed;
  final bool defaultPressed, disabled;
  final void Function(ValueChange<bool, PressReason>)? onChange;
}

class ToggleController {
  ToggleApi? _api;
  bool get isPressed => _api?.isPressed ?? false;
  bool setPressed(bool value) => _api?.setPressed(value) ?? false;
  bool toggle() => _api?.setPressed(!isPressed) ?? false;
  void focus() => _api?.focus();
}

class ToggleApi {
  ToggleApi(this._context) {
    ToggleController? attached;
    void bind(ToggleOptions options) {
      if (identical(options.controller, attached)) return;
      if (attached?._api == this) attached?._api = null;
      attached = options.controller;
      attached?._api = this;
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      focusRenderedRoot = null;
      if (attached?._api == this) attached?._api = null;
    });
  }
  bool get isPressed => _context.state;
  bool get disabled => _context.options.disabled || _context.formDisabled;
  void Function()? focusRenderedRoot;
  void focus() {
    if (_context.mounted)
      (_context.options.onFocus ?? focusRenderedRoot)?.call();
  }

  final PrimitiveContext<ToggleOptions, bool> _context;
  bool setPressed(bool next, {PressReason reason = PressReason.imperative}) {
    final options = _context.options;
    if (disabled) return false;
    return _context.change(
      next,
      reason,
      controlled: options.pressed != null,
      onChange: options.onChange,
    );
  }

  bool press() => setPressed(!_context.state, reason: PressReason.press);
}

typedef ToggleRoot = ({bool pressed, bool disabled, bool Function() press});
typedef ToggleParts = ({PrimitiveSlot<void, ToggleRoot> root});
final togglePrimitive =
    PrimitiveDefinition<ToggleOptions, bool, ToggleApi, ToggleParts>(
      name: 'toggle',
      agentActions: (_, api) => api.disabled
          ? const {}
          : {
              'setPressed': (args) =>
                  args.length == 1 &&
                  args.first is bool &&
                  (api.isPressed == args.first ||
                      api.setPressed(args.first as bool) &&
                          api.isPressed == args.first),
            },
      restore: (api, value) => api.setPressed(value),
      observedKey: 'pressed',
      initial: (options) => options.pressed ?? options.defaultPressed,
      sync: (options, previous) => options.pressed ?? previous,
      api: ToggleApi.new,
      parts: (context, api) => (
        root: PrimitiveSlot<void, ToggleRoot>(
          (_) => (
            pressed: context.state,
            disabled: api.disabled,
            press: api.press,
          ),
        ),
      ),
    );
