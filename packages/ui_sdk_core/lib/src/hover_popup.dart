import 'dart:async';
import 'action.dart' show PopupOpenSignal;

import 'dialog.dart';
import 'popover.dart';

/// Coordinates tooltips within an interaction surface. A new hover can skip
/// the opening delay while another tip is visible or has just closed.
class TooltipGroup {
  TooltipGroup({this.warmDuration = const Duration(milliseconds: 400)});
  final Duration warmDuration;
  final _clock = Stopwatch()..start();
  TooltipController<dynamic>? _current;
  Duration? _closedAt;
  bool get warm =>
      _current != null ||
      (_closedAt != null && _clock.elapsed - _closedAt! < warmDuration);
  bool _dismissOther(TooltipController<dynamic> next, PopupReason reason) {
    final old = _current;
    if (old != null &&
        old != next &&
        !old.close(
          reason: switch (reason) {
            PopupReason.triggerFocus => PopupReason.focusOut,
            PopupReason.triggerPress ||
            PopupReason.imperative => PopupReason.outsidePress,
            _ => reason,
          },
        )) {
      return false;
    }
    if (old != null && old != next && old.isOpen) return false;
    return true;
  }

  void _release(TooltipController<dynamic> c, {bool rememberClose = true}) {
    if (_current == c) {
      _current = null;
      if (rememberClose) _closedAt = _clock.elapsed;
    }
  }
}

sealed class HoverPopupController<P> extends PopoverController<P, String> {
  HoverPopupController({
    required super.delay,
    required super.closeDelay,
    this.disabled = false,
    super.onOpenChange,
    super.controlledOpen,
    super.initialOpen,
    super.onPayloadChange,
  }) : super(openOnHover: true);

  /// Whether the triggers are ignored. It can change while the popup is open:
  /// one the pointer opened still closes once the pointer leaves.
  bool disabled;

  @override
  bool get pressTakesOver => false;

  /// A disabled popup ignores its triggers but still obeys its controller.
  bool refusesOpening(PopupReason reason) =>
      disabled &&
      (reason == PopupReason.triggerHover ||
          reason == PopupReason.triggerFocus ||
          reason == PopupReason.triggerPress ||
          reason == PopupReason.shortcut);
  Timer? _pending;
  bool _focus = false, _hover = false;
  Duration get focusDelay => delay;
  Duration get hoverDelay => delay;
  bool get pressedOpen => openingReason == PopupReason.triggerPress;
  void _schedule(Duration wait, void Function() fn) {
    cancelHover();
    if (wait == Duration.zero) {
      fn();
    } else {
      _pending = Timer(wait, fn);
    }
  }

  @override
  void cancelHover() {
    _pending?.cancel();
    _pending = null;
    super.cancelHover();
  }

  @override
  void enterTrigger({P? payload}) {
    _hover = true;
    if (disabled) return;
    if (isOpen) {
      cancelHover();
      return;
    }
    _schedule(
      hoverDelay,
      () => open(payload: payload, reason: PopupReason.triggerHover),
    );
  }

  void focusFrom(Object trigger, {P? payload}) {
    if (!disabled &&
        prepareHoverTrigger(trigger, payload, PopupReason.triggerFocus)) {
      focusTrigger(payload: payload);
    }
  }

  void focusTrigger({P? payload}) {
    _focus = true;
    if (disabled) return;
    if (isOpen) {
      open(reason: PopupReason.triggerFocus);
      return;
    }
    _schedule(
      focusDelay,
      () => open(payload: payload, reason: PopupReason.triggerFocus),
    );
  }

  void focusContent() {
    _focus = true;
    cancelHover();
  }

  void blur() {
    _focus = false;
    if (!_hover) {
      cancelHover();
      close(reason: PopupReason.focusOut);
    }
  }

  @override
  void enterContent() {
    _hover = true;
    cancelHover();
  }

  @override
  void leave() {
    _hover = false;
    if (_focus) return;
    cancelHover();
    if (openedByHover) {
      _pending = Timer(
        closeDelay,
        () => close(reason: PopupReason.triggerHover),
      );
    }
  }

  @override
  Future<PopupResult<String>>? open({
    P? payload,
    AnchorBox? anchor,
    PopupOpenSignal? signal,
    PopupReason reason = PopupReason.imperative,
  }) {
    if (signal?.cancelled == true) {
      return PopupResult.cancelledOpening<String>();
    }
    if (refusesOpening(reason)) return null;
    return super.open(
      payload: payload,
      anchor: anchor,
      reason: reason,
      signal: signal,
    );
  }

  @override
  void unmount() {
    _hover = false;
    _focus = false;
    super.unmount();
  }
}

class HoverCardController<P> extends HoverPopupController<P> {
  @override
  String get observationComponent => 'hover-card';

  HoverCardController({
    super.delay = const Duration(milliseconds: 600),
    super.closeDelay = const Duration(milliseconds: 300),
    super.disabled,
    super.onOpenChange,
    super.controlledOpen,
    super.initialOpen,
    super.onPayloadChange,
  });
  @override
  void press({P? payload}) {
    cancelHover();
    if (latestOpen) close(reason: PopupReason.triggerPress);
  }
}

class TooltipController<P> extends HoverPopupController<P> {
  @override
  String get observationComponent => 'tooltip';

  TooltipController({
    super.delay = const Duration(milliseconds: 600),
    super.closeDelay = Duration.zero,
    super.disabled,
    super.onOpenChange,
    super.controlledOpen,
    super.initialOpen,
    super.onPayloadChange,
    this.shortcutHint,
    this.toggleable = false,
    this.closeOnPress = true,
    TooltipGroup? group,
  }) : group = group ?? _defaultGroup;
  final String? shortcutHint;
  static final _defaultGroup = TooltipGroup();
  final TooltipGroup group;
  final bool toggleable, closeOnPress;
  bool instant = false;
  @override
  Duration get focusDelay => Duration.zero;
  @override
  Duration get hoverDelay => group.warm ? Duration.zero : delay;

  /// Register an initially open tooltip once its renderer mounts.
  void joinGroup() {
    if (isOpen) group._current ??= this;
  }

  @override
  void prepareOpening() {
    super.prepareOpening();
    instant = group.warm;
    if (group._dismissOther(this, PopupReason.imperative)) {
      group._current = this;
    }
  }

  @override
  Future<PopupResult<String>>? open({
    P? payload,
    AnchorBox? anchor,
    PopupOpenSignal? signal,
    PopupReason reason = PopupReason.imperative,
  }) {
    if (signal?.cancelled == true) {
      return PopupResult.cancelledOpening<String>();
    }
    if (refusesOpening(reason) ||
        !isOpen && !group._dismissOther(this, reason)) {
      return null;
    }
    return super.open(
      payload: payload,
      anchor: anchor,
      reason: reason,
      signal: signal,
    );
  }

  @override
  bool close({String? value, PopupReason reason = PopupReason.imperative}) {
    final closed = super.close(value: value, reason: reason);
    if (closed && !isOpen) group._release(this);
    return closed;
  }

  @override
  void syncOpen(bool value) {
    super.syncOpen(value);
    if (!value && !isOpen && !hasPendingOpen) group._release(this);
  }

  @override
  void press({P? payload}) {
    cancelHover();
    if (toggleable && (!latestOpen || openedByHover)) {
      open(payload: payload, reason: PopupReason.triggerPress);
    } else if (toggleable || closeOnPress) {
      close(reason: PopupReason.triggerPress);
    }
  }

  @override
  void unmount() {
    group._release(this, rememberClose: false);
    super.unmount();
  }
}
