import 'controller.dart';
import 'dialog.dart';
import 'hover_popup.dart';
import 'popover.dart';
import 'popup_triggers.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

typedef SdkPopoverController = PopoverController<Object?, Object?>;

enum PopupKind { popover, tooltip, hoverCard }

/// Options for [popoverPrimitive], [tooltipPrimitive] and
/// [hoverCardPrimitive]. Options that a kind does not support are ignored:
/// only a popover is modal or traps focus, and only a tooltip is toggled.
class SdkPopoverOptions {
  /// Renders [controller]'s open state and payload.
  const SdkPopoverOptions({
    required SdkPopoverController this.controller,
    required this.id,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.center,
    this.sideOffset = 4,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.arrowPadding = 6,
    this.modal,
    this.trapFocus = false,
    this.presentation = PopupPresentation.popover,
    this.initialFocus = PopoverFocus.auto,
    this.keepMounted = false,
    this.returnFocus = true,
    this.onOpenChangeComplete,
  }) : open = null,
       defaultOpen = false,
       onOpenChange = null,
       onPayloadChange = null,
       dismissible = true,
       onDismissAttempt = null,
       openOnHover = false,
       delay = null,
       closeDelay = null,
       disabled = false,
       toggleable = false,
       closeOnPress = true,
       shortcut = null;

  /// Creates a controller for each mount. A non-null [open] gives ownership
  /// of the open state to the caller.
  const SdkPopoverOptions.declarative({
    required this.id,
    this.open,
    this.defaultOpen = false,
    this.onOpenChange,
    this.onPayloadChange,
    this.dismissible = true,
    this.onDismissAttempt,
    this.openOnHover = false,
    this.delay,
    this.closeDelay,
    this.disabled = false,
    this.toggleable = false,
    this.closeOnPress = true,
    this.shortcut,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.center,
    this.sideOffset = 4,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.arrowPadding = 6,
    this.modal,
    this.trapFocus = false,
    this.presentation = PopupPresentation.popover,
    this.initialFocus = PopoverFocus.auto,
    this.keepMounted = false,
    this.returnFocus = true,
    this.onOpenChangeComplete,
  }) : controller = null;

  final SdkPopoverController? controller;

  /// The content id, and the prefix of its title and description ids.
  final String id;
  final bool? open, modal;
  final bool defaultOpen, dismissible, openOnHover, disabled;
  final void Function(PopupOpenChange<PopupReason, Object?> change)?
  onOpenChange;
  final void Function(ValueChange<Object?, PopupReason> change)?
  onPayloadChange;
  final void Function(PopupReason reason)? onDismissAttempt;

  /// Hover delays. Each kind has its own defaults.
  final Duration? delay, closeDelay;

  /// Tooltip behavior: a press toggles it, or a press closes it.
  final bool toggleable, closeOnPress;

  /// A tooltip's keyboard shortcut hint.
  final String? shortcut;
  final PopupSide side;
  final PopupAlign align;
  final double sideOffset, alignOffset, collisionPadding, arrowPadding;
  final bool trapFocus, keepMounted, returnFocus;
  final PopupPresentation presentation;
  final PopoverFocus initialFocus;
  final void Function(bool open)? onOpenChangeComplete;
}

/// A trigger's DOM or widget [id] identifies it while it anchors the popup.
class PopoverTriggerProps {
  const PopoverTriggerProps(this.id, {this.payload, this.disabled = false});
  final String id;
  final Object? payload;
  final bool disabled;
}

/// Call [press] on activation, [enter] and [leave] for a hovering pointer,
/// and [focus] and [blur] as the trigger gains and loses focus. [focus]
/// opens a tooltip or hover card only for a visible keyboard focus.
///
/// [group] identifies the trigger and content together, so a press on a
/// trigger does not count as a press outside the popup.
typedef PopoverTriggerState = ({
  String id,
  Object group,
  bool open,
  bool disabled,
  String controls,
  void Function({bool shortcut}) press,
  void Function() enter,
  void Function() leave,
  void Function({bool visible}) focus,
  void Function() blur,
});

/// Call [enter] and [leave] for a hovering pointer, so the popup stays open
/// while the pointer moves from the trigger to the content.
typedef PopoverContentState = ({
  String id,
  bool open,
  Object? payload,
  PopupKind kind,
  String? labelledBy,
  String? describedBy,
  void Function() enter,
  void Function() leave,
});
typedef PopoverTextState = ({String id});
typedef PopoverCloseState = ({void Function() press});
typedef PopoverShortcutState = ({String? shortcut});

typedef PopoverParts = ({
  PrimitiveSlot<PopoverTriggerProps, PopoverTriggerState> trigger,
  PrimitiveSlot<void, PopoverContentState> content,
  PrimitiveSlot<void, PopoverTextState> title,
  PrimitiveSlot<void, PopoverTextState> description,
  PrimitiveSlot<void, PopoverCloseState> close,
  PrimitiveSlot<void, ({bool open})> arrow,
  PrimitiveSlot<void, ({bool open})> viewport,
  PrimitiveSlot<void, PopoverShortcutState> shortcut,
});

class PopoverApi {
  PopoverApi._(this._context, this.kind) {
    SdkPopoverOptions? previous;
    void Function()? detach;
    void sync() {
      if (!_context.setState(controller.isOpen)) _context.notifyListeners();
    }

    void bind(SdkPopoverOptions options) {
      final old = previous;
      previous = options;
      final supplied = options.controller;
      final replace =
          old == null ||
          !identical(old.controller, supplied) ||
          supplied == null &&
              ((old.open == null) != (options.open == null) ||
                  old.dismissible != options.dismissible ||
                  old.openOnHover != options.openOnHover ||
                  old.delay != options.delay ||
                  old.closeDelay != options.closeDelay ||
                  old.toggleable != options.toggleable ||
                  old.closeOnPress != options.closeOnPress ||
                  old.shortcut != options.shortcut);
      if (replace) {
        detach?.call();
        final previousController = old == null ? null : _controller;
        final wasOpen = previousController?.isOpen ?? false;
        // Release timers of an owned controller. A caller owns the others.
        if (old?.controller == null) previousController?.unmount();
        _controller = supplied ?? _create(options, wasOpen);
        _controller.devId ??= options.id;
        if (controller case final TooltipController<Object?> tooltip) {
          tooltip.joinGroup();
        }
        detach = _context.listenTo(controller, sync);
      } else if (supplied == null) {
        // Disabled while open, the popup keeps how it opened, so one the
        // pointer opened still closes once the pointer leaves.
        if (controller case final HoverPopupController<Object?> hover) {
          hover.disabled = options.disabled;
        }
        if (options.open case final open?) controller.syncOpen(open);
      }
      sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      detach?.call();
      if (_context.options.controller == null) controller.unmount();
    });
  }

  SdkPopoverController _create(SdkPopoverOptions options, bool wasOpen) {
    final initialOpen = wasOpen || options.defaultOpen;
    void onOpenChange(PopupOpenChange<PopupReason, Object?> change) =>
        _context.options.onOpenChange?.call(change);
    void onPayloadChange(ValueChange<Object?, PopupReason> change) =>
        _context.options.onPayloadChange?.call(change);
    return switch (kind) {
      PopupKind.popover => SdkPopoverController(
        initialOpen: initialOpen,
        controlledOpen: options.open,
        dismissible: options.dismissible,
        onOpenChange: onOpenChange,
        onPayloadChange: onPayloadChange,
        onDismissAttempt: (reason) =>
            _context.options.onDismissAttempt?.call(reason),
        openOnHover: options.openOnHover,
        delay: options.delay ?? const Duration(milliseconds: 300),
        closeDelay: options.closeDelay ?? Duration.zero,
      ),
      PopupKind.tooltip => TooltipController<Object?>(
        initialOpen: initialOpen,
        controlledOpen: options.open,
        onOpenChange: onOpenChange,
        onPayloadChange: onPayloadChange,
        delay: options.delay ?? const Duration(milliseconds: 600),
        closeDelay: options.closeDelay ?? Duration.zero,
        disabled: options.disabled,
        toggleable: options.toggleable,
        closeOnPress: options.closeOnPress,
        shortcutHint: options.shortcut,
      ),
      PopupKind.hoverCard => HoverCardController<Object?>(
        initialOpen: initialOpen,
        controlledOpen: options.open,
        onOpenChange: onOpenChange,
        onPayloadChange: onPayloadChange,
        delay: options.delay ?? const Duration(milliseconds: 600),
        closeDelay: options.closeDelay ?? const Duration(milliseconds: 300),
        disabled: options.disabled,
      ),
    };
  }

  final PrimitiveContext<SdkPopoverOptions, bool> _context;
  final PopupKind kind;
  late SdkPopoverController _controller;
  SdkPopoverController get controller => _controller;
  var _titles = 0, _descriptions = 0;
  Object? Function(String id)? _resolve;

  /// The renderer resolves a trigger id to the object the popup anchors to
  /// and returns focus to. Without one, the id itself identifies it.
  void bindTriggerResolver(Object? Function(String id) resolve) {
    if (_context.mounted) _resolve = resolve;
  }

  late final _triggers = PopupTriggers(_context);

  /// Whether a rendered trigger can be used now, or null while none is
  /// rendered. The renderer asks `enabled` with the props of a trigger part.
  void bindRenderedTriggers(
    bool? Function(bool Function(Map<String, Object?> props) enabled) usable,
  ) {
    if (_context.mounted) _triggers.rendered = usable;
  }

  String? get _unavailable {
    if (isOpen) return null;
    // Triggers outside the primitive register with the controller.
    if (controller.mountedTriggers.isNotEmpty) {
      return controller.triggersDisabled && !_triggers.usable
          ? 'its trigger is disabled'
          : null;
    }
    return _triggers.unavailable;
  }

  bool get _triggerUsable =>
      _triggers.usable ||
      controller.mountedTriggers.isNotEmpty && !controller.triggersDisabled;

  Object _token(String id) => _resolve?.call(id) ?? id;

  SdkPopoverOptions get options => _context.options;
  String get id => options.id;
  bool get isOpen => controller.isOpen;
  bool get modal => kind == PopupKind.popover && (options.modal ?? false);

  Future<PopupResult<Object?>>? open({Object? payload}) =>
      _context.mounted ? controller.open(payload: payload) : null;
  bool close() => _context.mounted && controller.close();

  bool get _disabled =>
      options.disabled ||
      switch (controller) {
        final HoverPopupController<Object?> hover => hover.disabled,
        _ => false,
      };

  PopoverTriggerState _trigger(PopoverTriggerProps props) {
    final disabled = props.disabled || _disabled;
    _triggers.saw(props.id, disabled: disabled);
    final active = controller.activeTrigger, token = _token(props.id);
    // A trigger disabled while its hover or focus delay runs drops the opening.
    if (disabled && !isOpen && active == token) controller.cancelHover();
    return (
      id: props.id,
      group: controller,
      open: isOpen && (active == null || active == token),
      disabled: disabled,
      controls: id,
      press: ({shortcut = false}) {
        if (!_context.mounted || disabled) return;
        controller.pressFrom(
          _token(props.id),
          payload: props.payload,
          shortcut: shortcut,
        );
      },
      enter: () {
        if (_context.mounted && !disabled) {
          controller.enterFrom(_token(props.id), payload: props.payload);
        }
      },
      leave: () {
        if (_context.mounted && controller.activeTrigger == _token(props.id)) {
          controller.leave();
        }
      },
      focus: ({visible = true}) {
        if (controller case final HoverPopupController<Object?> hover
            when _context.mounted && !disabled && visible) {
          hover.focusFrom(_token(props.id), payload: props.payload);
        }
      },
      blur: () {
        if (controller case final HoverPopupController<Object?> hover
            when _context.mounted &&
                controller.activeTrigger == _token(props.id)) {
          hover.blur();
        }
      },
    );
  }

  PopoverContentState _content() => (
    id: id,
    open: isOpen,
    payload: controller.payload,
    kind: kind,
    labelledBy: _titles > 0
        ? '$id-title'
        : kind == PopupKind.tooltip
        ? null
        // Untitled, it's named by the trigger that opened it, or its own.
        : switch (controller.activeTrigger) {
            final String trigger when trigger.isNotEmpty => trigger,
            _ => '$id-trigger',
          },
    describedBy: _descriptions > 0 ? '$id-description' : null,
    enter: () {
      if (_context.mounted) controller.enterContent();
    },
    leave: () {
      if (_context.mounted) controller.leave();
    },
  );

  PrimitivePartBinding _count(void Function(int delta) change) {
    void notify() {
      if (_context.mounted) _context.notifyListeners();
    }

    change(1);
    Future.microtask(notify);
    var bound = true;
    return (
      update: (_) {},
      dispose: () {
        if (!bound) return;
        bound = false;
        change(-1);
        Future.microtask(notify);
      },
    );
  }
}

PrimitiveDefinition<SdkPopoverOptions, bool, PopoverApi, PopoverParts> _popup(
  String name,
  String schema,
  PopupKind kind,
) => PrimitiveDefinition(
  name: name,
  schema: primitiveSchemas[schema]!,
  initial: (options) =>
      options.controller?.isOpen ?? options.open ?? options.defaultOpen,
  api: (context) => PopoverApi._(context, kind),
  observedKey: 'open',
  restore: (api, open) =>
      open ? api.open() != null || api.isOpen : api.close() || !api.isOpen,
  agentActions: (_, api) => api._disabled
      ? const {}
      : {
          'setOpen': (args) {
            if (args.length != 1 || args.single is! bool) return false;
            if (args.single == true) {
              api.open();
              return api.isOpen;
            }
            api.close();
            return !api.isOpen;
          },
        },
  agentUnavailable: (api) => api._unavailable,
  agentLimits: (api, step, name) => api.controller.closeLimit(
    step,
    name,
    triggerInReach: () => !api.modal && api._triggerUsable,
  ),
  bindings: (api) => {
    'trigger': api._triggers.bind,
    'title': (_) => api._count((delta) => api._titles += delta),
    'description': (_) => api._count((delta) => api._descriptions += delta),
  },
  parts: (context, api) => (
    trigger: PrimitiveSlot<PopoverTriggerProps, PopoverTriggerState>(
      api._trigger,
    ),
    content: PrimitiveSlot<void, PopoverContentState>((_) => api._content()),
    title: PrimitiveSlot<void, PopoverTextState>(
      (_) => (id: '${api.id}-title'),
    ),
    description: PrimitiveSlot<void, PopoverTextState>(
      (_) => (id: '${api.id}-description'),
    ),
    close: PrimitiveSlot<void, PopoverCloseState>(
      (_) => (
        press: () {
          if (api._context.mounted) {
            api.controller.close(reason: PopupReason.closePress);
          }
        },
      ),
    ),
    arrow: PrimitiveSlot<void, ({bool open})>((_) => (open: api.isOpen)),
    viewport: PrimitiveSlot<void, ({bool open})>((_) => (open: api.isOpen)),
    shortcut: PrimitiveSlot<void, PopoverShortcutState>(
      (_) => (
        shortcut: switch (api.controller) {
          final TooltipController<Object?> tooltip => tooltip.shortcutHint,
          _ => api.options.shortcut,
        },
      ),
    ),
  ),
);

final popoverPrimitive = _popup('popover', 'popover', PopupKind.popover);
final tooltipPrimitive = _popup('tooltip', 'tooltip', PopupKind.tooltip);
final hoverCardPrimitive = _popup(
  'hover-card',
  'hoverCard',
  PopupKind.hoverCard,
);
