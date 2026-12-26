import 'controller.dart';
import 'change_source.dart';
import 'primitive.dart';
import 'toggle_group.dart';

enum PressReason { press, imperative }

class ToggleChange extends ValueChange<bool, PressReason> {
  ToggleChange(super.value, super.reason, {this.event})
    : source = resolveChangeSource(
        programmatic: reason == PressReason.imperative,
      );
  final Object? event;
  final ChangeSource source;
}

class ToggleOptions {
  const ToggleOptions({
    this.pressed,
    this.mixed,
    this.group,
    this.value,
    this.label,
    this.defaultPressed = false,
    this.defaultMixed = false,
    this.disabled = false,
    this.onChange,
    this.controller,
    this.onFocus,
  });
  final ToggleGroupApi? group;
  final String? value, label;
  final ToggleController? controller;
  final void Function()? onFocus;
  final bool? pressed, mixed;
  final bool defaultPressed, defaultMixed, disabled;
  final void Function(ToggleChange)? onChange;
}

class ToggleController {
  ToggleApi? _api;
  bool get isPressed => _api?.isPressed ?? false;
  bool get isMixed => _api?.isMixed ?? false;
  bool setPressed(
    bool value, {
    PressReason reason = PressReason.imperative,
    Object? event,
  }) => _api?.setPressed(value, reason: reason, event: event) ?? false;
  bool toggle({PressReason reason = PressReason.imperative, Object? event}) =>
      _api?.toggle(reason: reason, event: event) ?? false;
  void focus() => _api?.focus();
}

class ToggleApi {
  ToggleApi(this._context) {
    ToggleController? attached;
    ToggleItem item() {
      final options = _context.options;
      return ToggleItem(
        _key!,
        options.label ?? _key!,
        disabled: options.disabled || _context.formDisabled,
        onChange: options.onChange,
      );
    }

    void syncMember() => _membership?.update(item());

    void groupChanged() {
      final owner = _group;
      if (owner == null || !_context.mounted) return;
      if (!_context.setState(owner.isPressed(_key!))) {
        _context.notifyListeners();
      }
    }

    void bind(ToggleOptions options) {
      if (!identical(options.controller, attached)) {
        if (attached?._api == this) attached?._api = null;
        attached = options.controller;
        attached?._api = this;
      }
      final group = options.group;
      if (!identical(_group, group) || _declaredKey != options.value) {
        _unsubscribe?.call();
        _membership?.dispose();
        _unsubscribe = null;
        _membership = null;
        _group = group;
        _declaredKey = options.value;
        _key = group == null ? null : options.value ?? group.createItemKey();
        if (group != null) {
          _mixed = false;
          _membership = group.registerItem(
            item(),
            focus: focus,
            confirm: () => _context.observationConfirm,
          );
          _unsubscribe = group.subscribe(groupChanged);
          groupChanged();
        }
      } else {
        syncMember();
      }
      if (group == null) {
        final nextMixed =
            options.mixed ??
            (options.pressed != null
                ? false
                : (_initialized ? _mixed : options.defaultMixed));
        _initialized = true;
        if (nextMixed != _mixed) {
          _mixed = nextMixed;
          if (_mixed) {
            if (!_context.setState(false)) _context.notifyListeners();
          } else {
            _context.notifyListeners();
          }
        }
      } else {
        _initialized = true;
      }
    }

    _context.listenTo(_context, syncMember);
    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      _unsubscribe?.call();
      _membership?.dispose();
      _membership = null;
      _group = null;
      focusRenderedRoot = null;
      renderedActionDisabled = null;
      if (attached?._api == this) attached?._api = null;
    });
  }
  ToggleGroupApi? _group;
  ToggleGroupItemBinding? _membership;
  void Function()? _unsubscribe;
  String? _declaredKey, _key;
  bool _mixed = false, _initialized = false;
  String? get groupValue => _key;
  bool get isPressed => !_mixed && _context.state;
  bool get isMixed => _mixed;
  bool get _pressedNow => switch (_group) {
    final group? => group.controller.pressedNow(_key!),
    null when _mixed => _context.latest && !_context.state,
    null => _context.latest,
  };
  int? get tabIndex =>
      _group == null ? null : (_group!.isTabStop(_key!) ? 0 : -1);
  ToggleGroupOrientation? get orientation => _group == null
      ? null
      : (_group!.controller.roving.vertical
            ? ToggleGroupOrientation.vertical
            : ToggleGroupOrientation.horizontal);
  void didFocus() {
    if (_group != null) _group!.controller.didFocus(_key!);
  }

  bool move(String key, {bool rtl = false, bool modified = false}) =>
      _group?.move(_key!, key, rtl: rtl, modified: modified) ?? false;
  bool get disabled =>
      _context.options.disabled ||
      _context.formDisabled ||
      _group?.disabled == true;
  void Function()? focusRenderedRoot;

  /// Reads renderer-only marks immediately before exposing or replaying an action.
  bool Function()? renderedActionDisabled;
  bool get _canAct =>
      _context.mounted && !disabled && renderedActionDisabled?.call() != true;
  void focus() {
    if (_context.mounted) {
      (_context.options.onFocus ?? focusRenderedRoot)?.call();
    }
  }

  final PrimitiveContext<ToggleOptions, bool> _context;
  bool setPressed(
    bool next, {
    PressReason reason = PressReason.imperative,
    Object? event,
  }) {
    if (!_context.mounted || disabled) return false;
    if (_membership case final member?) {
      return member.setPressed(next, reason: reason, event: event);
    }
    final options = _context.options;
    final controlled = options.pressed != null || options.mixed != null;
    final change = ToggleChange(next, reason, event: event);
    return withChangeSource(change.source, () {
      if (_mixed && !next) {
        options.onChange?.call(change);
        if (!_context.mounted || change.cancelled) return false;
        if (!controlled) {
          _mixed = false;
          _context.notifyListeners();
        }
        return true;
      }
      final changed = _context.changeWithDetails(
        change,
        controlled: controlled,
        onChange: options.onChange,
      );
      if (changed && !controlled && _mixed) {
        _mixed = false;
        _context.notifyListeners();
      }
      return changed;
    });
  }

  bool toggle({PressReason reason = PressReason.imperative, Object? event}) =>
      setPressed(!_pressedNow, reason: reason, event: event);
  bool press([Object? event]) =>
      toggle(reason: PressReason.press, event: event);
}

typedef ToggleRoot = ({
  bool pressed,
  bool mixed,
  bool disabled,
  bool Function([Object? event]) press,
});

class ToggleIconProps {
  const ToggleIconProps({this.mirror = false});
  final bool mirror;
}

typedef ToggleIconState = ({bool mirror});
typedef ToggleParts = ({
  PrimitiveSlot<void, ToggleRoot> root,
  PrimitiveSlot<ToggleIconProps, ToggleIconState> icon,
});
final togglePrimitive =
    PrimitiveDefinition<ToggleOptions, bool, ToggleApi, ToggleParts>(
      name: 'toggle',
      agentConfirm: (api) => api._group?.agentConfirm,
      agentStepConfirms: (api, step) => switch (api._group) {
        final group? when step.action == 'setPressed' =>
          group.agentPressConfirms(
            api._key!,
            step.arguments.firstOrNull == true,
          ),
        _ => const [],
      },
      agentActions: (_, api) => !api._canAct
          ? const {}
          : {
              'setPressed': (args) =>
                  args.length == 1 &&
                  args.first is bool &&
                  (api.isPressed == args.first ||
                      api.setPressed(args.first as bool) &&
                          api.isPressed == args.first),
            },
      restore: (api, value) => api._canAct && api.setPressed(value),
      observedKey: 'pressed',
      privateParent: (options) => options.group?.secret == true,
      offLimitsParent: (options) => options.group?.offLimits == true,
      initial: (options) => options.group == null
          ? (options.mixed == true ||
                    (options.mixed == null &&
                        options.pressed == null &&
                        options.defaultMixed)
                ? false
                : options.pressed ?? options.defaultPressed)
          : options.value != null && options.group!.isPressed(options.value!),
      sync: (options, previous) => options.group == null
          ? (options.mixed == true ? false : options.pressed ?? previous)
          : previous,
      api: ToggleApi.new,
      parts: (context, api) => (
        root: PrimitiveSlot<void, ToggleRoot>(
          (_) => (
            pressed: api.isPressed,
            mixed: api.isMixed,
            disabled: api.disabled,
            press: api.press,
          ),
        ),
        icon: PrimitiveSlot<ToggleIconProps, ToggleIconState>(
          (props) => (mirror: props.mirror),
        ),
      ),
    );
