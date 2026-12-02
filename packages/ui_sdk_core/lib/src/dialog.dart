import 'dart:async';
import 'controller.dart';
import 'action.dart' show popupResultFuture, awaitsAction;
import 'observation.dart';

enum PopupReason {
  shortcut,
  action,
  triggerPress,
  triggerHover,
  triggerFocus,
  focusOut,
  windowBlur,
  anchorHidden,
  closePress,
  parentClose,
  escapeKey,
  outsidePress,
  back,
  swipe,
  imperative,
  unmount,
}

class PopupResult<R> {
  const PopupResult(this.reason, this.value);
  final PopupReason reason;
  final R? value;
}

class DialogController<P, R> with ControllerNotifications {
  DialogController({
    bool initialOpen = false,
    bool? controlledOpen,
    this.dismissible = true,
    this.alert = false,
    this.onOpenChange,
    this.onPayloadChange,
    bool? closeOnOutsidePress,
    this.onDismissAttempt,
  }) : _outside = closeOnOutsidePress,
       _controlled = controlledOpen != null {
    if (controlledOpen ?? initialOpen) _session = Completer<PopupResult<R>>();
  }
  String get observationComponent => alert ? 'alert-dialog' : 'dialog';
  Map<String, AgentMethod> observationActions() => const {};
  void bindObservation(
    ValueObservationBinding<bool> binding,
    ObservationRegistry? registry, {
    required String label,
    List<String> Function()? resolveSections,
    P? payload,
    required bool Function() disabled,
    bool Function()? openFromTrigger,
  }) {
    binding.bind(
      registry,
      this,
      component: observationComponent,
      label: label,
      resolveSections: resolveSections,
      key: 'open',
      action: 'setOpen',
      read: () => isOpen,
      locked: disabled,
      write: (next) {
        if (!next) return close();
        return openFromTrigger?.call() ?? (open(payload: payload) != null);
      },
      extraActions: observationActions,
    );
  }

  final bool _controlled;
  Completer<PopupResult<R>>? _requestedSession;
  P? _requestedPayload;
  PopupResult<R>? _requestedClose;
  bool _changing = false;
  bool? _ownerUpdate;

  /// Apply owner state without firing another change request. An update made
  /// inside onOpenChange commits only after the callback has had a chance to veto.
  void syncOpen(bool value) {
    if (!_controlled) return;
    if (_changing) {
      _ownerUpdate = value;
      return;
    }
    if (value && !isOpen) {
      prepareOpening();
      _sessionNumber++;
      _session = _requestedSession ?? Completer<PopupResult<R>>();
      _requestedSession = null;
      _payload = _requestedPayload;
      _requestedPayload = null;
      notifyListeners();
    } else if (!value) {
      final close = _requestedClose;
      _requestedClose = null;
      if (_session case final session?) {
        _finish(session, close?.reason ?? PopupReason.imperative, close?.value);
      } else {
        _cancelOpen(PopupReason.imperative);
      }
    } else {
      _requestedClose = null;
    }
  }

  void _cancelOpen(PopupReason reason) {
    _requestedSession?.complete(PopupResult(reason, null));
    _requestedSession = null;
    _requestedPayload = null;
  }

  bool _request(bool value, PopupReason reason) {
    final change = ValueChange(value, reason);
    _changing = true;
    try {
      onOpenChange?.call(change);
    } finally {
      _changing = false;
      if (change.cancelled) _ownerUpdate = null;
    }
    return !change.cancelled;
  }

  void _applyOwnerUpdate() {
    final update = _ownerUpdate;
    _ownerUpdate = null;
    if (update != null) syncOpen(update);
  }

  final bool? _outside;
  bool outsideCloses({required bool modal}) => _outside ?? modal;
  bool get closeOnOutsidePress => outsideCloses(modal: true);
  final bool dismissible, alert;
  final void Function(ValueChange<P?, PopupReason>)? onPayloadChange;
  String? _pendingAction;
  String? get pendingAction => _pendingAction;
  final _actionErrors = <String, Object>{};
  Object? actionError(String key) => _actionErrors[key];
  Timer? _announcement;
  bool announcePending = false;
  Future<bool> pressClose({
    R? value,
    String key = 'close',
    FutureOr<void> Function()? action,
  }) async {
    final session = _session;
    if (session == null || _pendingAction != null) return false;
    if (action == null)
      return close(value: value, reason: PopupReason.closePress);
    _pendingAction = key;
    _actionErrors.remove(key);
    try {
      final result = action();
      if (result is Future<void> && awaitsAction(result)) {
        if (_session == session) {
          _announcement = Timer(const Duration(seconds: 1), () {
            announcePending = true;
            notifyListeners();
          });
          notifyListeners();
        }
        await result;
      }
      if (_session != session) return false;
      return close(value: value, reason: PopupReason.action);
    } catch (error) {
      if (_session == session) _actionErrors[key] = error;
      return false;
    } finally {
      if (_session == session) {
        _pendingAction = null;
        _announcement?.cancel();
        announcePending = false;
        notifyListeners();
      }
    }
  }

  final void Function(ValueChange<bool, PopupReason>)? onOpenChange;
  final void Function(PopupReason reason)? onDismissAttempt;
  Completer<PopupResult<R>>? _session;
  P? _payload;
  DialogController<dynamic, dynamic>? _parent;
  final _children = <DialogController<dynamic, dynamic>>{};
  bool get nested => isOpen && _parent?.isOpen == true;
  int get stackDepth {
    var depth = 0;
    for (final child in _children) {
      if (!child.isOpen) continue;
      final next = child.stackDepth + 1;
      if (next > depth) depth = next;
    }
    return depth;
  }

  void bindParent(DialogController<dynamic, dynamic>? parent) {
    if (identical(parent, _parent)) return;
    for (var p = parent; p != null; p = p._parent) {
      if (identical(p, this))
        throw ArgumentError('A dialog cannot contain itself.');
    }
    _parent?._children.remove(this);
    _parent = parent;
    parent?._children.add(this);
  }

  /// Apply per-opening state before subscribers see the new session.
  void prepareOpening() {}

  int _sessionNumber = 0;

  /// Identity of the visible opening, stable across payload changes.
  int get sessionNumber => _sessionNumber;
  bool get hasPendingOpen => _requestedSession != null;
  bool get isOpen => _session != null;
  P? get payload => _payload;

  /// A vetoed opening returns null. Repeat opens share the active close result.
  Future<PopupResult<R>>? open({
    P? payload,
    PopupReason reason = PopupReason.imperative,
  }) {
    final existing = _session;
    if (existing != null) {
      if (payload != null) _setPayload(payload, reason);
      return popupResultFuture(existing.future);
    }
    if (_changing || !_request(true, reason)) return null;
    final session = _requestedSession ?? Completer<PopupResult<R>>();
    final payloadChange = ValueChange(payload, reason);
    if (payload != null) onPayloadChange?.call(payloadChange);
    final nextPayload = payloadChange.cancelled ? null : payload;
    if (_controlled) {
      _requestedSession = session;
      _requestedPayload = nextPayload;
      _applyOwnerUpdate();
    } else {
      prepareOpening();
      _sessionNumber++;
      _session = session;
      _payload = nextPayload;
      notifyListeners();
    }
    return popupResultFuture(session.future);
  }

  void setPayload(P? next) => _setPayload(next, PopupReason.imperative);
  bool updatePayload(P? next, PopupReason reason) => _setPayload(next, reason);
  bool _setPayload(P? next, PopupReason reason) {
    if (isOpen && _payload != next) {
      final change = ValueChange(next, reason);
      onPayloadChange?.call(change);
      if (change.cancelled) return false;
      _payload = next;
      notifyListeners();
    }
    return isOpen;
  }

  bool close({R? value, PopupReason reason = PopupReason.imperative}) {
    final session = _session;
    if (session == null) return false;
    if (_pendingAction != null &&
        reason != PopupReason.imperative &&
        reason != PopupReason.action &&
        reason != PopupReason.parentClose) {
      onDismissAttempt?.call(reason);
      return false;
    }
    final dismiss =
        reason == PopupReason.escapeKey ||
        reason == PopupReason.focusOut ||
        reason == PopupReason.windowBlur ||
        reason == PopupReason.outsidePress ||
        reason == PopupReason.back ||
        reason == PopupReason.swipe;
    if (dismiss &&
        (!dismissible ||
            (alert || !closeOnOutsidePress) &&
                reason == PopupReason.outsidePress)) {
      onDismissAttempt?.call(reason);
      return false;
    }
    if (_changing || !_request(false, reason)) return false;
    if (_controlled) {
      _requestedClose = PopupResult(reason, value);
      _applyOwnerUpdate();
    } else {
      _finish(session, reason, value);
    }
    return true;
  }

  void _finish(
    Completer<PopupResult<R>> session,
    PopupReason reason,
    R? value,
  ) {
    _pendingAction = null;
    _announcement?.cancel();
    announcePending = false;
    _actionErrors.clear();
    _session = null;
    _payload = null;
    for (final child in _children.toList().reversed) {
      if (child.isOpen) child.close(reason: PopupReason.parentClose);
    }
    session.complete(PopupResult(reason, value));
    notifyListeners();
  }

  void unmount() {
    bindParent(null);
    _cancelOpen(PopupReason.unmount);
    _ownerUpdate = null;
    _requestedClose = null;
    if (_session case final session?)
      _finish(session, PopupReason.unmount, null);
  }
}

class ConfirmOptions {
  const ConfirmOptions(
    this.title, {
    this.description,
    this.confirmLabel = 'Continue',
    this.cancelLabel = 'Cancel',
  });
  final String title, confirmLabel, cancelLabel;
  final String? description;
}

/// Attach [controller] to an SdkDialog and close it with the value "confirm"
/// to accept the current question. Escape, cancellation and unmount answer false.
class ConfirmQueue<P> {
  ConfirmQueue({void Function(ValueChange<bool, PopupReason>)? onOpenChange}) {
    controller = _ConfirmDialogController<P>(_hostLeft, onOpenChange);
  }

  late final DialogController<P, String> controller;
  final _pending = <({P? payload, Completer<bool> answer})>[];
  bool _running = false;

  Future<bool> call([P? payload]) {
    final answer = Completer<bool>();
    _pending.add((payload: payload, answer: answer));
    if (!_running) unawaited(_drain());
    return answer.future;
  }

  Future<void> _drain() async {
    _running = true;
    try {
      while (_pending.isNotEmpty) {
        final request = _pending.removeAt(0);
        try {
          final result = await controller.open(payload: request.payload);
          request.answer.complete(result?.value == 'confirm');
        } catch (error, stack) {
          request.answer.completeError(error, stack);
        }
      }
    } finally {
      _running = false;
    }
  }

  void _hostLeft() {
    for (final request in _pending) {
      request.answer.complete(false);
    }
    _pending.clear();
  }
}

class _ConfirmDialogController<P> extends DialogController<P, String> {
  _ConfirmDialogController(
    this.onUnmount,
    void Function(ValueChange<bool, PopupReason>)? change,
  ) : super(alert: true, onOpenChange: change);

  final void Function() onUnmount;
  @override
  void unmount() {
    onUnmount();
    super.unmount();
  }
}
