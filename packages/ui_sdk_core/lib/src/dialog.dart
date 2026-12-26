import 'dart:async';
import 'change_request.dart';
import 'controller.dart';
import 'devtools.dart';
import 'change_source.dart' show resolveChangeSource;
import 'action.dart'
    show PopupOpenSignal, popupResultFuture, popupSessionResult, awaitsAction;
import 'observation.dart';

/// Bounds in viewport coordinates for an imperatively positioned popup.
typedef AnchorBox = ({double x, double y, double width, double height});

enum PopupReason {
  shortcut,
  action,

  /// A list closed because one of its items was chosen.
  itemPress,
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

/// How a popup was opened, which decides where focus goes: touch focuses the
/// popup itself, a key (or a screen reader's virtual click) its content.
enum PopupOpener { pointer, touch, keyboard, imperative }

/// The opener for an open from [source]. A screen reader's virtual click moves
/// focus in like a key, and code (or no event) opens it imperatively.
PopupOpener popupOpenerOf(ChangeSource? source) => switch (source) {
  ChangeSource.mouse || ChangeSource.pen => PopupOpener.pointer,
  ChangeSource.touch => PopupOpener.touch,
  ChangeSource.keyboard || ChangeSource.virtual => PopupOpener.keyboard,
  ChangeSource.programmatic ||
  ChangeSource.agent ||
  null => PopupOpener.imperative,
};

class PopupResult<R> {
  const PopupResult(
    this.reason,
    this.value, {
    this.source = ChangeSource.programmatic,
  });
  final ChangeSource source;
  final PopupReason reason;
  final R? value;

  /// The settled result for an opening whose signal was already cancelled.
  static Future<PopupResult<T>> cancelledOpening<T>() => popupResultFuture(
    Future.value(
      PopupResult<T>(
        PopupReason.imperative,
        null,
        source: resolveChangeSource(programmatic: true),
      ),
    ),
  );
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
    String? Function()? resolveLabel,
    List<String> Function()? resolveSections,
    String? Function()? resolveRow,
    P? payload,
    required bool Function() disabled,
    bool Function()? openFromTrigger,

    /// Whether a person can press a trigger while it's open, which closes it.
    /// Without it, the mounted triggers of a non-modal dialog tell.
    bool Function()? triggerInReach,
  }) {
    _triggerInReach = triggerInReach;
    binding.bind(
      registry,
      this,
      component: observationComponent,
      label: label,
      resolveLabel: resolveLabel,
      resolveSections: resolveSections,
      resolveRow: resolveRow,
      key: 'open',
      action: 'setOpen',
      read: () => isOpen,
      locked: disabled,
      unavailable: () =>
          !isOpen && triggersDisabled ? 'its trigger is disabled' : null,
      limits: (step, name, _) => closeLimit(step, name),
      write: (next) {
        if (!next) return close();
        return openFromTrigger?.call() ?? (open(payload: payload) != null);
      },
      extraActions: observationActions,
    );
  }

  bool Function()? _triggerInReach;

  /// Why an agent's [step] can't close the popup called [name] now, since a
  /// person can't close it either, or null while it can. Its own [close], and
  /// every other call of the app, still does.
  String? closeLimit(
    AgentStep step,
    String name, {
    bool Function()? triggerInReach,
  }) {
    if (step.action != 'close' &&
        (step.action != 'setOpen' || step.arguments.firstOrNull != false)) {
      return null;
    }
    final why = _staysOpen(triggerInReach);
    return why == null ? null : '$name stays open: $why.';
  }

  /// Whether leaving a trigger closes it now.
  bool get closesOnLeave => false;

  String? _staysOpen([bool Function()? triggerInReach]) {
    if (!isOpen) return null;
    if (_pendingAction != null) return 'its action is running';
    // Closing it closes what is open inside it too.
    for (final child in _children) {
      if (child._staysOpen() case final why?) return 'inside it, $why';
    }
    if (dismissible || closesOnLeave) return null;
    final inReach =
        (triggerInReach ?? _triggerInReach)?.call() ??
        !_modal && _triggers.isNotEmpty && !triggersDisabled;
    return inReach ? null : "a person can't dismiss it";
  }

  final bool _controlled;

  /// Names this popup to the devtools and in development warnings.
  String? devId;
  final _expectation = ControlledExpectation();
  Completer<PopupResult<R>>? _requestedSession;
  ({P? payload, AnchorBox? anchor})? _beforeRequest;
  int _unmountRevision = 0;
  ({Object? trigger, PopupReason reason, ChangeSource source})?
  _requestedOpener;
  Object? _trigger;
  PopupReason? _openingReason;
  ChangeSource? _openingSource;
  PopupResult<R>? _requestedClose;
  bool _changing = false;
  bool? _ownerUpdate;
  bool _closedByOwner = false;

  /// Whether the owner closed the last session directly through [syncOpen].
  /// Renderers can wait for the focus target from the same owner update.
  bool get closedByOwner => !isOpen && _closedByOwner;

  /// Apply owner state without firing another change request. An update made
  /// inside onOpenChange commits only after the callback has had a chance to veto.
  void syncOpen(bool value) {
    if (!_controlled) return;
    _expectation.heard('open', value);
    if (_changing) {
      _ownerUpdate = value;
      return;
    }
    _latestOpen.clear();
    if (value && !isOpen) {
      prepareOpening();
      _sessionNumber++;
      _session = _requestedSession ?? Completer<PopupResult<R>>();
      _requestedSession = null;
      _trigger = _requestedOpener?.trigger;
      _openingReason = _requestedOpener?.reason ?? PopupReason.imperative;
      _openingSource = _requestedOpener?.source ?? ChangeSource.programmatic;
      _requestedOpener = null;
      _beforeRequest = null;
      _parent?._restack();
      notifyListeners();
    } else if (!value) {
      final close = _requestedClose;
      _requestedClose = null;
      if (_session case final session?) {
        _finish(
          session,
          close ?? PopupResult<R>(PopupReason.imperative, null),
          byOwner: close == null,
        );
      } else {
        _cancelOpen(PopupReason.imperative);
      }
    } else {
      _requestedClose = null;
    }
  }

  void _cancelOpen(PopupReason reason, [PopupResult<R>? result]) {
    final pending = _requestedSession;
    if (pending == null) return;
    final previous = _beforeRequest!;
    final changed = _payload != previous.payload || _anchor != previous.anchor;
    _payload = previous.payload;
    _anchor = previous.anchor;
    _beforeRequest = null;
    _requestedSession = null;
    _requestedOpener = null;
    pending.complete(result ?? PopupResult(reason, null));
    if (changed && reason != PopupReason.unmount) notifyListeners();
  }

  bool _request(
    bool value,
    PopupReason reason, {
    P? openingPayload,
    AnchorBox? openingAnchor,
    R? returnValue,
  }) {
    final change = PopupOpenChange<PopupReason, R>(
      value,
      reason,
      returnValue: returnValue,
      source: _changeSource(reason),
    );
    final previous = _payload;
    final previousAnchor = _anchor;
    final revision = _unmountRevision;
    var accepted = false;
    _changing = true;
    try {
      if (value) _anchor = openingAnchor;
      if (value && openingPayload != previous) {
        final update = ValueChange(openingPayload, _payloadReason ?? reason);
        onPayloadChange?.call(update);
        if (revision != _unmountRevision) return false;
        if (!update.cancelled) _payload = openingPayload;
      }
      final preventedBefore = SdkDevtools.wasPrevented(change.event);
      if (_controlled) {
        _expectation.expect(
          component: observationComponent,
          id: devId,
          key: 'open',
          value: value,
          reason: devReason(reason),
          source: change.source,
          current: () => isOpen,
        );
      }
      if (onOpenChange case final callback?) {
        withChangeSource(change.source, () => callback(change));
      }
      if (SdkDevtools.enabled) {
        SdkDevtools.checkEvent(
          devReason(reason),
          change.event,
          component: observationComponent,
          id: devId,
        );
        SdkDevtools.checkPrevented(
          'onOpenChange',
          preventedBefore,
          change.event,
          change.cancelled,
          component: observationComponent,
          id: devId,
        );
        SdkDevtools.emit(
          DevEvent(
            type: 'change',
            component: observationComponent,
            id: devId,
            key: 'open',
            value: value,
            reason: devReason(reason),
            source: change.source,
            canceled: change.cancelled,
            controlled: _controlled,
          ),
        );
        if (change.cancelled || revision != _unmountRevision) {
          _expectation.cancel('open');
        }
      }
      if (value &&
          change.cancelled &&
          revision == _unmountRevision &&
          _payload != previous) {
        onPayloadChange?.call(ValueChange(previous, _payloadReason ?? reason));
      }
      accepted = !change.cancelled && revision == _unmountRevision;
      return accepted;
    } finally {
      _changing = false;
      if (!accepted) {
        if (value && revision == _unmountRevision) {
          _payload = previous;
          _anchor = previousAnchor;
        }
        _ownerUpdate = null;
      }
    }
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

  /// Logs this popup's action changes under this id while asserts are on,
  /// like `dialog#d pending: true (action)`, as upstream's `debug: true`.
  String? debugId;
  void _debug(String change) {
    assert(() {
      if (debugId case final id?) {
        // ignore: avoid_print
        print('$observationComponent#$id $change');
      }
      return true;
    }());
  }

  Future<bool> pressClose({
    R? value,
    String key = 'close',
    FutureOr<void> Function()? action,
  }) async {
    final session = _session;
    if (session == null || _pendingAction != null) return false;
    if (action == null) {
      return close(value: value, reason: PopupReason.closePress);
    }
    _pendingAction = key;
    _actionErrors.remove(key);
    _debug('pending: true (action)');
    Object? failed;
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
      failed = error;
      if (_session == session) _actionErrors[key] = error;
      return false;
    } finally {
      if (_session == session) {
        _pendingAction = null;
        _announcement?.cancel();
        announcePending = false;
        _debug('pending: false (action)');
        if (failed != null) _debug('error: $failed (action)');
        notifyListeners();
      }
    }
  }

  final void Function(PopupOpenChange<PopupReason, R>)? onOpenChange;
  final void Function(PopupReason reason)? onDismissAttempt;
  Completer<PopupResult<R>>? _session;
  P? _payload;
  AnchorBox? _anchor;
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

  /// How far the popups opened inside this one cover it, like upstream's
  /// `--drawer-stack`: the open depth, with a nested drawer's progress as the
  /// fraction while it moves. A fully open child adds one per level.
  double get stackProgress {
    var depth = 0.0;
    for (final child in _children) {
      if (!child.isOpen) continue;
      final next = child.stackProgress + child.stackShare;
      if (next > depth) depth = next;
    }
    return depth;
  }

  /// How much of one stack level this popup adds to its parent while open: a
  /// dialog adds a whole level, a drawer its progress.
  double get stackShare => 1;

  final _stackListeners = <void Function()>{};

  /// Hears [stackProgress] change on this popup, as a nested drawer moves or
  /// a nested popup opens or closes. Returns a function that stops it.
  void Function() listenStack(void Function() listener) {
    _stackListeners.add(listener);
    return () => _stackListeners.remove(listener);
  }

  /// Tells this popup's ancestors that its share of their stack moved.
  void stackMoved() {
    for (var p = _parent; p != null; p = p._parent) {
      for (final listener in p._stackListeners.toList()) {
        listener();
      }
    }
  }

  int _publishedDepth = 0;
  bool _restackQueued = false;
  void _restack() {
    if (_restackQueued || stackDepth == _publishedDepth) return;
    _restackQueued = true;
    // A renderer can bind a child while its parent's view is being built.
    scheduleMicrotask(() {
      _restackQueued = false;
      final depth = stackDepth;
      if (_publishedDepth == depth) return;
      _publishedDepth = depth;
      _parent?._restack();
      for (final listener in _stackListeners.toList()) {
        listener();
      }
      notifyListeners();
    });
  }

  void bindParent(DialogController<dynamic, dynamic>? parent) {
    if (identical(parent, _parent)) return;
    for (var p = parent; p != null; p = p._parent) {
      if (identical(p, this)) {
        throw ArgumentError('A dialog cannot contain itself.');
      }
    }
    final previous = _parent;
    previous?._children.remove(this);
    _parent = parent;
    parent?._children.add(this);
    if (isOpen) {
      previous?._restack();
      parent?._restack();
    }
  }

  /// Apply per-opening state before subscribers see the new session.
  void prepareOpening() {}

  int _sessionNumber = 0;

  /// Identity of the visible opening, stable across payload changes.
  int get sessionNumber => _sessionNumber;
  bool get hasPendingOpen => _requestedSession != null;
  bool get isOpen => _session != null;
  late final _latestOpen = LatestValue<bool>(() => isOpen);

  /// Whether the last controlled change in this tick asked for it open, and
  /// [isOpen] otherwise. A command that builds on the open state, like a
  /// toggle, reads it.
  bool get latestOpen => _latestOpen.value;

  /// The latest accepted payload, retained after close until the next opening.
  P? get payload => _payload;

  /// The current caller-supplied bounds, retained through the exit transition.
  AnchorBox? get anchor => _anchor;

  /// The renderer trigger that owns the visible session, if it has one.
  Object? get openingTrigger => _trigger;

  /// The accepted invocation of the visible session, including trigger takeover.
  /// A dialog mounted initially open has no invocation.
  PopupReason? get openingReason => isOpen ? _openingReason : null;

  /// Input source of the accepted opening, retained through owner updates.
  ChangeSource? get openingSource => isOpen ? _openingSource : null;

  bool _modal = true, _exiting = false, _triggerUpdateQueued = false;
  Object? _exitTrigger;

  /// Publish the mounted view's modality and exit lifetime to detached triggers.
  void syncTriggerPresentation({
    required bool modal,
    bool exiting = false,
    Object? exitTrigger,
  }) {
    modal = alert || modal;
    final owner = exiting ? exitTrigger : null;
    if (_modal == modal && _exiting == exiting && _exitTrigger == owner) return;
    _modal = modal;
    _exiting = exiting;
    _exitTrigger = owner;
    if (_triggerUpdateQueued || !hasListeners) return;
    _triggerUpdateQueued = true;
    // The view may receive new options while its renderer is building.
    scheduleMicrotask(() {
      _triggerUpdateQueued = false;
      notifyListeners();
    });
  }

  /// State of a trigger sharing this dialog's opening.
  ({bool open, bool? expanded, bool controls}) triggerState(Object key) {
    final owner = isOpen ? openingTrigger : _exitTrigger;
    final active = owner == null || owner == key;
    final open = isOpen && active;
    return (
      open: open,
      expanded: _modal ? null : open,
      controls: active && (isOpen || _exiting),
    );
  }

  final _triggers = <Object, bool Function()?>{};
  Iterable<Object> get mountedTriggers =>
      _triggers.keys.toList(growable: false);

  /// Whether every mounted trigger is disabled. One that doesn't say counts as
  /// enabled.
  bool get triggersDisabled =>
      _triggers.isNotEmpty &&
      _triggers.values.every((enabled) => enabled != null && !enabled());

  /// Allows detached triggers to share the same dialog across renderer roots.
  /// [enabled] tells whether a person can use the trigger now.
  void Function() registerTrigger(Object trigger, {bool Function()? enabled}) {
    _triggers[trigger] = enabled;
    return () {
      _triggers.remove(trigger);
      if (identical(_trigger, trigger)) _trigger = null;
      if (_requestedOpener case final pending?
          when identical(pending.trigger, trigger)) {
        _requestedOpener = (
          trigger: null,
          reason: pending.reason,
          source: pending.source,
        );
      }
    };
  }

  Object? _nextTrigger;

  /// Runs the normal opening policy for a particular renderer trigger.
  Future<PopupResult<R>>? openFrom(
    Object trigger, {
    P? payload,
    PopupReason reason = PopupReason.triggerPress,
  }) {
    _nextTrigger = trigger;
    try {
      return open(payload: payload, reason: reason);
    } finally {
      _nextTrigger = null;
    }
  }

  /// Pressing the current trigger toggles the popup. A different trigger takes
  /// over the session. A dialog shortcut toggles the current opening.
  void pressFrom(Object trigger, {P? payload, bool shortcut = false}) {
    final reason = shortcut ? PopupReason.shortcut : PopupReason.triggerPress;
    final owner = isOpen ? openingTrigger : _requestedOpener?.trigger;
    if (latestOpen && (shortcut || owner == trigger)) {
      close(reason: reason);
    } else {
      openFrom(trigger, payload: payload, reason: reason);
    }
  }

  /// A vetoed opening returns null. Repeat opens share the active close result.
  Future<PopupResult<R>>? open({
    P? payload,
    AnchorBox? anchor,
    PopupOpenSignal? signal,
    PopupReason reason = PopupReason.imperative,
  }) {
    final trigger = _nextTrigger;
    _nextTrigger = null;
    if (signal?.cancelled == true) return PopupResult.cancelledOpening<R>();
    final existing = _session;
    if (existing != null && latestOpen) {
      if (payload != null || trigger != null) {
        updatePayload(payload, reason, trigger: trigger, anchor: anchor);
      }
      return popupSessionResult(
        existing,
        signal: signal,
        requestClose: () =>
            withChangeSource(ChangeSource.programmatic, () => close()),
      );
    }
    if (_requestedSession case final waiting?
        when latestOpen && payload == null && trigger == null) {
      return popupSessionResult(
        waiting,
        signal: signal,
        requestClose: () =>
            withChangeSource(ChangeSource.programmatic, () => close()),
      );
    }
    final previous = (payload: _payload, anchor: _anchor);
    if (_changing ||
        !_request(
          true,
          reason,
          openingPayload: payload,
          openingAnchor: anchor,
        )) {
      return null;
    }
    if (existing != null) {
      // Asked open again before the owner closed it: the opening goes on.
      _requestedClose = null;
      _latestOpen.ask(true);
      _applyOwnerUpdate();
      return popupSessionResult(
        existing,
        signal: signal,
        requestClose: () =>
            withChangeSource(ChangeSource.programmatic, () => close()),
      );
    }
    final session = _requestedSession ?? Completer<PopupResult<R>>();
    if (_controlled) {
      _latestOpen.ask(true);
      if (_requestedSession == null) _beforeRequest = previous;
      _requestedSession = session;
      _requestedOpener = (
        trigger: trigger,
        reason: reason,
        source: _changeSource(reason),
      );
      _applyOwnerUpdate();
      if (_requestedSession == session &&
          (previous.payload != _payload || previous.anchor != _anchor)) {
        notifyListeners();
      }
    } else {
      prepareOpening();
      _sessionNumber++;
      _session = session;
      _trigger = trigger;
      _openingReason = reason;
      _openingSource = _changeSource(reason);
      _parent?._restack();
      notifyListeners();
    }
    return popupSessionResult(
      session,
      signal: signal,
      requestClose: () =>
          withChangeSource(ChangeSource.programmatic, () => close()),
    );
  }

  PopupReason? _payloadReason;

  /// Opens or closes for [reason] without a payload, so a payload cleared by
  /// the opening reports [PopupReason.imperative]. Returns whether it applied.
  bool setOpen(bool value, {PopupReason reason = PopupReason.imperative}) {
    if (!value) return close(reason: reason);
    if (latestOpen) return true;
    _payloadReason = PopupReason.imperative;
    try {
      return open(reason: reason) != null;
    } finally {
      _payloadReason = null;
    }
  }

  bool toggle({PopupReason reason = PopupReason.imperative}) =>
      setOpen(!latestOpen, reason: reason);

  void setPayload(P? next) => updatePayload(next, PopupReason.imperative);

  /// A new trigger takes ownership even when the payload callback vetoes its value.
  bool updatePayload(
    P? next,
    PopupReason reason, {
    Object? trigger,
    AnchorBox? anchor,
  }) {
    final session = _session;
    if (session == null) return false;
    final moved = trigger != null && trigger != _trigger;
    if (moved) {
      _trigger = trigger;
      _openingReason = reason;
      _openingSource = _changeSource(reason);
      _anchor = anchor;
    }
    final owner = _trigger;
    var changed = _payload != next;
    if (changed) {
      final change = ValueChange(next, reason);
      onPayloadChange?.call(change);
      if (_session != session || _trigger != owner) return false;
      changed = !change.cancelled;
      if (changed) {
        _payload = next;
        if (anchor != null) _anchor = anchor;
      }
      if (!changed && !moved) return false;
    }
    if (changed || moved) notifyListeners();
    return _session == session && _trigger == owner;
  }

  ChangeSource _changeSource(PopupReason reason) => resolveChangeSource(
    programmatic:
        reason == PopupReason.imperative || reason == PopupReason.unmount,
  );

  bool close({R? value, PopupReason reason = PopupReason.imperative}) {
    final session = _session;
    if (!latestOpen) return false;
    if (_pendingAction != null &&
        reason != PopupReason.imperative &&
        reason != PopupReason.action &&
        reason != PopupReason.parentClose) {
      // Focus or the window leaving, and other Close parts, aren't attempts.
      if (_attempt(reason)) onDismissAttempt?.call(reason);
      return false;
    }
    final dismiss =
        _attempt(reason) ||
        reason == PopupReason.focusOut ||
        reason == PopupReason.windowBlur;
    if (dismiss &&
        (!dismissible ||
            (alert || !closeOnOutsidePress) &&
                reason == PopupReason.outsidePress)) {
      if (_attempt(reason)) onDismissAttempt?.call(reason);
      return false;
    }
    if (_changing || !_request(false, reason, returnValue: value)) return false;
    final result = PopupResult<R>(reason, value, source: _changeSource(reason));
    if (_controlled) {
      _latestOpen.ask(false);
      if (session == null) {
        // Closed before the owner opened it: the opening won't come.
        _cancelOpen(reason, result);
      } else {
        _requestedClose = result;
      }
      _applyOwnerUpdate();
    } else {
      _finish(session!, result);
    }
    return true;
  }

  /// Dismissals made on purpose, which [onDismissAttempt] hears when refused.
  static bool _attempt(PopupReason reason) =>
      reason == PopupReason.escapeKey ||
      reason == PopupReason.outsidePress ||
      reason == PopupReason.back ||
      reason == PopupReason.swipe;

  void _finish(
    Completer<PopupResult<R>> session,
    PopupResult<R> result, {
    bool byOwner = false,
  }) {
    _closedByOwner = byOwner;
    _pendingAction = null;
    _announcement?.cancel();
    announcePending = false;
    _actionErrors.clear();
    _session = null;
    _trigger = null;
    for (final child in _children.toList().reversed) {
      if (child.isOpen) {
        withChangeSource(
          result.source,
          () => child.close(reason: PopupReason.parentClose),
        );
      }
    }
    session.complete(result);
    _parent?._restack();
    notifyListeners();
  }

  void unmount() {
    _unmountRevision++;
    _expectation.forget();
    syncTriggerPresentation(modal: true);
    bindParent(null);
    _cancelOpen(PopupReason.unmount);
    _payload = null;
    _anchor = null;
    _ownerUpdate = null;
    _requestedClose = null;
    _latestOpen.clear();
    if (_session case final session?) {
      _finish(session, PopupResult<R>(PopupReason.unmount, null));
    }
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
  ConfirmQueue({
    void Function(PopupOpenChange<PopupReason, String>)? onOpenChange,
  }) {
    controller = _ConfirmDialogController<P>(_hostLeft, onOpenChange);
  }

  late final DialogController<P, String> controller;
  final _pending =
      <({P? payload, PopupOpenSignal? signal, Completer<bool> answer})>[];
  bool _running = false;

  /// Cancelling [signal] withdraws a queued question or closes an open one.
  Future<bool> call([P? payload, PopupOpenSignal? signal]) {
    if (signal?.cancelled == true) return Future.value(false);
    final answer = Completer<bool>();
    final request = (payload: payload, signal: signal, answer: answer);
    _pending.add(request);
    final unlisten = signal?.onCancel(() {
      _pending.remove(request);
      if (!answer.isCompleted) answer.complete(false);
    });
    if (!_running) unawaited(_drain());
    return unlisten == null
        ? answer.future
        : answer.future.whenComplete(unlisten);
  }

  Future<void> _drain() async {
    _running = true;
    try {
      while (_pending.isNotEmpty) {
        final request = _pending.removeAt(0);
        try {
          final result = await controller.open(
            payload: request.payload,
            signal: request.signal,
          );
          if (!request.answer.isCompleted) {
            request.answer.complete(result?.value == 'confirm');
          }
        } catch (error, stack) {
          if (!request.answer.isCompleted) {
            request.answer.completeError(error, stack);
          }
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
    void Function(PopupOpenChange<PopupReason, String>)? change,
  ) : super(alert: true, onOpenChange: change);

  final void Function() onUnmount;

  /// Runs a moment after an approval, while a next question can take its place.
  Timer? _settling;
  void _settle() {
    _settling?.cancel();
    _settling = Timer(const Duration(milliseconds: 500), () {
      _settling = null;
    });
  }

  /// The end of a double press on the last question's button doesn't approve
  /// the question that took its place.
  @override
  bool close({String? value, PopupReason reason = PopupReason.imperative}) {
    if (value == 'confirm' &&
        reason == PopupReason.closePress &&
        _settling != null) {
      if (isOpen) _settle();
      return false;
    }
    final closed = super.close(value: value, reason: reason);
    if (closed && value == 'confirm') _settle();
    return closed;
  }

  @override
  void unmount() {
    _settling?.cancel();
    _settling = null;
    onUnmount();
    super.unmount();
  }
}

/// Whether a reason dismissed a layer: Escape, an outside press, focus or the
/// window leaving, Android's back or a swipe. For "Discard changes?":
/// `if (!change.value && isDismissal(change.reason) && dirty) change.cancel()`.
bool isDismissal(PopupReason reason) => switch (reason) {
  PopupReason.escapeKey ||
  PopupReason.outsidePress ||
  PopupReason.focusOut ||
  PopupReason.windowBlur ||
  PopupReason.back ||
  PopupReason.swipe => true,
  _ => false,
};
