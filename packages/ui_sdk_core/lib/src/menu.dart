import 'change_request.dart';
import 'change_source.dart' show resolveChangeSource;
import 'typeahead.dart';
import 'dart:async';
import 'action.dart';
import 'observation.dart';
import 'shortcuts.dart';
import 'popover.dart' show AnchorBox, PointerPosition, PopupHoverBridge;
import 'controller.dart';

enum MenuModality { pointer, modal, nonmodal }

enum MenuEntryKind { action, checkbox, radio, submenu, separator, group }

typedef MenuTriggerTarget = ({Object key, Object? payload});
typedef MenuAgentTrigger = MenuTriggerTarget;

class MenuEntry {
  const MenuEntry(
    this.id,
    this.label, {
    this.kind = MenuEntryKind.action,
    this.disabled = false,
    bool? closeOnSelect,
    this.destructive = false,
    this.onSelect,
    this.initialChecked = false,
    this.checked,
    this.onCheckedChange,
    this.radioValue,
    this.group,
    this.shortcut,
    this.children = const [],
    this.confirm,
  }) : closeOnSelect =
           closeOnSelect ??
           (kind != MenuEntryKind.checkbox && kind != MenuEntryKind.radio);
  final String id, label;
  final MenuEntryKind kind;
  final bool disabled, closeOnSelect, initialChecked;

  /// Only how the item looks. An agent can press a destructive item without
  /// asking, unless it has a [confirm] too.
  final bool destructive;

  /// What a person must approve before an agent presses this item, like "Deletes the project".
  /// On a submenu or group it covers the items inside too.
  final String? confirm;
  final FutureOr<void> Function(ActionSelection<MenuReason>)? onSelect;
  final bool? checked;
  final void Function(ValueChange<bool, MenuReason>)? onCheckedChange;

  /// The value reported by a radio item. Defaults to its menu item id.
  final String? radioValue;
  final String? group, shortcut;
  final List<MenuEntry> children;
}

class MenuRadioGroup extends MenuEntry {
  const MenuRadioGroup(
    super.id,
    super.label, {
    required super.children,
    super.confirm,
    this.initialValue,
    this.value,
    this.controlled = false,
    this.onValueChange,
  }) : super(kind: MenuEntryKind.group);

  final String? initialValue, value;

  /// Set this to hold an explicitly empty selection. A non-null [value] also controls the group.
  final bool controlled;
  final void Function(ValueChange<String, MenuReason>)? onValueChange;
  bool get _controlled => controlled || value != null;
}

/// Why an open submenu would close.
enum SubmenuCloseReason { submenuSwitch, parentClose, escape }

enum MenuReason {
  trigger,
  triggerHover,
  triggerRelease,
  contextTrigger,
  closePress,
  swipe,
  item,
  shortcut,
  escape,
  back,
  outside,
  focusOut,
  windowBlur,
  anchorHidden,
  unmount,
  imperative,
}

/// The outcome of an awaited menu opening.
typedef MenuResult = ({MenuReason reason, ChangeSource source, Object? value});

enum _MenuPayload { absent }

/// Where a controller opening directs focus.
enum MenuFocus { first, last, popup, none }

MenuFocus _menuFocus(MenuFocus? focus, bool last, bool popup) =>
    focus ??
    (popup
        ? MenuFocus.popup
        : last
        ? MenuFocus.last
        : MenuFocus.first);

class SdkMenuController with ControllerNotifications {
  SdkMenuController(
    List<MenuEntry> entries, {
    this.loop = true,
    this.onAction,
    this.onActionWithDetails,
    this.dismissible = true,
    this.onDismissAttempt,
    bool itemShortcuts = true,
    bool initialOpen = false,
    bool? controlledOpen,
    this.onOpenChange,
    this.onPayloadChange,
    this.onCheckedChange,
    this.onRadioChange,
    this.hoverDelay = const Duration(milliseconds: 100),
    this.onSubmenuClose,
    this.keepsSubmenuOpen,
  }) : _itemShortcuts = itemShortcuts,
       _controlled = controlledOpen != null,
       _open = controlledOpen ?? initialOpen {
    replaceEntries(entries);
  }

  /// Updates a data menu and all shortcut registries attached to it.
  void replaceEntries(Iterable<MenuEntry> entries) {
    final next = List<MenuEntry>.unmodifiable(entries);
    final indexed = <String, MenuEntry>{};
    final groups = <String, String>{};
    void index(List<MenuEntry> level, [String? enclosingGroup]) {
      for (final item in level) {
        if (indexed.containsKey(item.id)) {
          throw ArgumentError('Duplicate menu id ${item.id}');
        }
        if (item.kind == MenuEntryKind.radio) {
          final group = item.group ?? enclosingGroup;
          if (group == null) throw ArgumentError('Radio items require a group');
          groups[item.id] = group;
        }
        indexed[item.id] = item;
        index(
          item.children,
          item is MenuRadioGroup
              ? item.id
              : item.kind == MenuEntryKind.group
              ? enclosingGroup
              : null,
        );
      }
    }

    index(next);
    final validValues = <String, Set<String>>{};
    for (final entry in groups.entries) {
      final value = indexed[entry.key]!.radioValue ?? entry.key;
      if (!(validValues[entry.value] ??= {}).add(value)) {
        throw ArgumentError(
          'Duplicate radio value $value in group ${entry.value}',
        );
      }
    }
    _checks.removeWhere((id) => indexed[id]?.kind != MenuEntryKind.checkbox);
    _radio.removeWhere(
      (group, value) => validValues[group]?.contains(value) != true,
    );
    final keptGroups = _radio.keys.toSet();
    for (final item in indexed.values.where((item) => item.initialChecked)) {
      final old = _byId[item.id];
      if (item.kind == MenuEntryKind.checkbox && old?.kind != item.kind) {
        _checks.add(item.id);
      }
      final group = groups[item.id];
      if (group != null &&
          !keptGroups.contains(group) &&
          (_radioGroups[item.id] != group ||
              old?.radioValue != item.radioValue)) {
        _radio[group] = item.radioValue ?? item.id;
      }
    }
    _radioGroups = groups;
    _actions.removeWhere((id, _) {
      if (indexed[id]?.kind == MenuEntryKind.action) return false;
      _announcements.update(id, false, notifyListeners);
      return true;
    });

    _entries = next;
    _byId = indexed;
    var level = next;
    for (var depth = 0; depth < _path.length; depth++) {
      final page = _rows(
        level,
      ).where((item) => item.id == _path[depth]).firstOrNull;
      if (page == null || page.disabled || page.kind != MenuEntryKind.submenu) {
        _removeSubmenus(depth);
        break;
      }
      level = page.children;
    }
    if (open &&
        !_focusable.any((item) => item.id == active) &&
        (active != null ||
            _openingFocus == MenuFocus.first ||
            _openingFocus == MenuFocus.last)) {
      _active = _focusable.firstOrNull?.id;
    }
    _timer?.cancel();
    _typeahead.reset();
    _refreshShortcuts();
    notifyListeners();
  }

  Object? _activeTrigger, _payload;
  Object? get activeTrigger => _activeTrigger;
  Object? get payload => _payload;
  AnchorBox? _anchor;

  /// The placement rectangle supplied for this opening, in popup viewport coordinates.
  AnchorBox? get anchor => _anchor;
  final void Function(ValueChange<Object?, MenuReason>)? onPayloadChange;

  final _agentTriggers =
      <
        ({
          String? owner,
          MenuAgentTrigger? Function() resolve,
          Object? anchor,
          Object? key,
        })
      >[];

  /// Mounted detached anchors, including disabled triggers that still occupy a row.
  Iterable<Object> mountedTriggerAnchors({String? owner}) => _agentTriggers
      .where((entry) => entry.owner == owner)
      .map((entry) => entry.anchor)
      .nonNulls;

  /// Registers a mounted detached trigger for agent-initiated opening.
  ///
  /// A trigger that passes its [key] (the key it opens the menu with) closes
  /// the menu with [MenuReason.unmount] when it leaves while it holds the menu
  /// open, unless a trigger with the same key registers again before the next
  /// event-loop task, as a rebuilt or re-parented trigger does.
  void Function() registerAgentTrigger(
    MenuAgentTrigger? Function() resolve, {
    String? owner,
    Object? anchor,
    Object? key,
  }) {
    final entry = (owner: owner, resolve: resolve, anchor: anchor, key: key);
    _agentTriggers.add(entry);
    return () {
      if (!_agentTriggers.remove(entry) || key == null) return;
      if (!open || _activeTrigger != key) return;
      Timer.run(() {
        if (_disposed ||
            !open ||
            _activeTrigger != key ||
            _agentTriggers.any((other) => other.key == key)) {
          return;
        }
        setOpen(false, reason: MenuReason.unmount);
      });
    };
  }

  Completer<MenuResult>? _closeResult;
  MenuResult? _requestedClose;
  ({Object? trigger, Object? payload})? _beforeOpen;
  bool _disposed = false;
  int _views = 0;

  /// Tracks renderer roots so removing the last surface settles its callers.
  void Function() attachView() {
    _views++;
    var attached = true;
    return () {
      if (!attached) return;
      attached = false;
      if (--_views == 0) _settle(MenuReason.unmount);
    };
  }

  void _settle(MenuReason reason) {
    final session = _closeResult;
    _closeResult = null;
    final result = _requestedClose;
    _requestedClose = null;
    session?.complete(
      reason == MenuReason.unmount || result == null
          ? (
              reason: reason,
              source:
                  reason == MenuReason.unmount ||
                      reason == MenuReason.imperative
                  ? ChangeSource.programmatic
                  : currentChangeSource,
              value: null,
            )
          : result,
    );
  }

  void _cancelOpening(MenuReason reason) {
    if (_beforeOpen case final previous?) {
      _activeTrigger = previous.trigger;
      _payload = previous.payload;
    }
    _beforeOpen = null;
    _anchor = null;
    _requestedFocus = null;
    _settle(reason);
  }

  bool _changePayload(Object? payload, MenuReason reason) {
    if (_payload == payload) return false;
    final change = ValueChange(payload, reason);
    onPayloadChange?.call(change);
    if (change.cancelled) return false;
    _payload = payload;
    return true;
  }

  /// Opens the menu and shares one close result across callers. A supplied
  /// payload can also update an existing opening without changing its trigger.
  /// A cancelled [signal] skips the request. Cancelling it while open requests
  /// an imperative close, which the owner can veto.
  Future<MenuResult> show({
    Object? payload = _MenuPayload.absent,
    AnchorBox? anchor,
    PopupOpenSignal? signal,
    MenuFocus? focus,
    bool last = false,
    bool focusPopup = false,
  }) {
    if (_disposed || signal?.cancelled == true) {
      return popupResultFuture(
        Future.value((
          reason: _disposed ? MenuReason.unmount : MenuReason.imperative,
          source: _disposed
              ? ChangeSource.programmatic
              : resolveChangeSource(programmatic: true),
          value: null,
        )),
      );
    }
    final session = _closeResult ??= Completer<MenuResult>();
    if (!_disclosureRequest.isRequesting) {
      final target = _menuFocus(focus, last, focusPopup);
      if (open || _requestedFocus != null) {
        if (!identical(payload, _MenuPayload.absent) &&
            _changePayload(payload, MenuReason.imperative) &&
            anchor != null) {
          _anchor = anchor;
        }
        if (open) {
          _hoverOpened = false;
          _requestFocus(target);
        } else {
          _requestedFocus = (target: target, hover: false);
        }
        notifyListeners();
      } else {
        _requestOpenChange(
          true,
          reason: MenuReason.imperative,
          focus: target,
          anchor: anchor,
          payload: identical(payload, _MenuPayload.absent) ? null : payload,
        );
      }
    }
    return popupSessionResult(
      session,
      signal: signal,
      requestClose: () =>
          withChangeSource(ChangeSource.programmatic, () => close()),
    );
  }

  /// Supplies a return value to callers awaiting [show].
  bool close({Object? value, MenuReason reason = MenuReason.imperative}) =>
      setOpen(false, reason: reason, returnValue: value);

  /// Opens from [trigger] with its [payload]. An [anchor], in popup viewport
  /// coordinates, places the menu there instead of at the trigger, like a
  /// context menu at the pointer.
  bool triggerFrom(
    Object trigger, {
    Object? payload,
    bool last = false,
    bool toggle = true,
    bool keepHovered = false,
    bool focusPopup = false,
    MenuReason reason = MenuReason.trigger,
    AnchorBox? anchor,
  }) {
    if (_disposed || _disclosureRequest.isRequesting) return false;
    _triggerRevision++;
    final same = _activeTrigger == trigger;
    if (open && same && toggle) return setOpen(false, reason: reason);
    if (open && same && reason != MenuReason.contextTrigger) return false;
    if (!open) {
      return _requestOpenChange(
        true,
        reason: reason,
        payloadReason: reason,
        focus: _menuFocus(null, last, focusPopup),
        anchor: anchor,
        trigger: trigger,
        payload: payload,
      );
    }
    _activeTrigger = trigger;
    _anchor = anchor;
    _changePayload(payload, reason);
    if (reason == MenuReason.contextTrigger) {
      // A second right-click can move native focus back to the trigger.
      _active = null;
      _requestFocus(MenuFocus.popup);
    }
    if (keepHovered && _hoverOpened) {
      _hoverOpened = false;
    }
    notifyListeners();
    return true;
  }

  /// Opens on a mouse or pen press. The returned gesture can select on release.
  MenuTriggerPress? pressTrigger(
    Object trigger, {
    Object? payload,
    ChangeSource source = ChangeSource.mouse,
    required Duration time,
    required PointerPosition point,
  }) => withChangeSource(source, () {
    final opening = !open || activeTrigger != null && activeTrigger != trigger;
    if (open && activeTrigger == null && !_hoverOpened) {
      setOpen(false, reason: MenuReason.trigger);
      return null;
    }
    final revision = _triggerRevision + 1;
    final accepted = triggerFrom(
      trigger,
      payload: payload,
      keepHovered: true,
      focusPopup: true,
    );
    return opening && accepted
        ? MenuTriggerPress._(this, trigger, revision, time, point, source)
        : null;
  });

  late List<MenuEntry> _entries;
  List<MenuEntry> get entries => _entries;
  final bool loop;
  final Duration hoverDelay;
  final FutureOr<void> Function(String id)? onAction;
  final FutureOr<void> Function(String id, ActionDetails details)?
  onActionWithDetails;
  final void Function(PopupOpenChange<MenuReason, Object?>)? onOpenChange;

  /// Asked before an open submenu closes, with the submenu's entry id. A
  /// cancelled change keeps it open: a sibling can't open beside it, the
  /// highlight stays on its trigger, and its parent stays open. Upstream's
  /// `onOpenChange` on a submenu menu.
  final void Function(String submenu, ValueChange<bool, SubmenuCloseReason>)?
  onSubmenuClose;

  /// Reads a controlled submenu's open value after a close request. Return
  /// true while the owner holds it open, and call [syncSubmenuClosed] when the
  /// owner applies the close.
  final bool Function(String submenu)? keepsSubmenuOpen;

  final _escapeAsked = <String>{};

  // Whether the submenus from [depth] down let themselves close, deepest
  // first.
  bool _submenusClose(int depth, SubmenuCloseReason reason) {
    final ask = onSubmenuClose;
    if (ask == null) return true;
    for (final submenu in _path.skip(depth).toList().reversed) {
      final change = ValueChange(false, reason);
      ask(submenu, change);
      if (change.cancelled) return false;
    }
    return true;
  }

  final void Function(String id, ValueChange<bool, MenuReason>)?
  onCheckedChange;
  final void Function(String group, ValueChange<String, MenuReason>)?
  onRadioChange;
  var _byId = <String, MenuEntry>{};
  var _radioGroups = <String, String>{};
  final _checks = <String>{},
      _radio = <String, String>{},
      _actions = <String, ButtonAction>{};
  final _path = <String>[];
  final bool _controlled, dismissible;
  bool _itemShortcuts;
  bool get itemShortcuts => _itemShortcuts;
  set itemShortcuts(bool value) {
    if (_itemShortcuts == value) return;
    _itemShortcuts = value;
    notifyListeners();
  }

  final _shortcutUpdates = <void Function()>{},
      _shortcutCleanup = <void Function()>{};
  bool _open;
  ({MenuFocus target, bool hover})? _requestedFocus;
  bool _hoverOpened = false;
  int _focusRevision = 0;

  /// Changes whenever an open request asks renderers to apply focus.
  int get focusRevision => _focusRevision;
  MenuFocus get openingFocus => _openingFocus;
  MenuFocus _openingFocus = MenuFocus.first;
  MenuReason? _closeReason;
  MenuReason? get closeReason => _closeReason;

  /// Window blur and a held release outside leave focus at its destination.
  bool get restoreFocusOnClose =>
      _closeReason != MenuReason.triggerRelease &&
      _closeReason != MenuReason.windowBlur;
  final void Function(MenuReason)? onDismissAttempt;
  final _announcements = PendingAnnouncements();
  bool get announcePending => _announcements.active;
  bool get open => _open;
  int _session = 0, _triggerRevision = 0;
  String? _active;
  String? get active => _active;
  List<String> get path => List.unmodifiable(_path);

  /// Structured entries for rendering one panel, including group labels.
  List<MenuEntry> entriesAt(int depth) =>
      depth == 0 ? entries : _byId[_path[depth - 1]]!.children;

  /// What a person must approve before an agent presses the entry [id]: its
  /// own mark, those of the submenus and groups it is in, and that of the
  /// checked radio item it takes the place of.
  String? agentConfirm(String id) {
    final found = {for (final entry in agentPressed(id)) ?entry.confirm};
    return found.isEmpty ? null : found.join('; ');
  }

  /// The entries whose marks a press of the entry [id] needs: itself, the
  /// submenus and groups it is in, and the checked radio item it replaces.
  List<MenuEntry> agentPressed(String id) {
    List<MenuEntry>? path(List<MenuEntry> level) {
      for (final entry in level) {
        final inner = entry.id == id
            ? const <MenuEntry>[]
            : path(entry.children);
        if (inner != null) return [entry, ...inner];
      }
      return null;
    }

    final group = _radioGroups[id];
    return [
      ...?path(entries),
      if (group != null)
        for (final entry in _byId.values)
          if (_radioGroups[entry.id] == group && checked(entry)) entry,
    ];
  }

  List<MenuEntry> _rows(List<MenuEntry> level) {
    if (!level.any((entry) => entry.kind == MenuEntryKind.group)) return level;
    return [
      for (final entry in level)
        if (entry.kind == MenuEntryKind.group)
          ..._rows(entry.children)
        else
          entry,
    ];
  }

  List<MenuEntry> get items => itemsAt(_path.length);
  List<MenuEntry> itemsAt(int depth) => _rows(entriesAt(depth));

  /// Restores the addressed ancestor level before interacting with a sibling.
  bool address(int depth, String id, {bool focusOnly = false}) {
    if (!open || depth < 0 || depth > _path.length) return false;
    final item = itemsAt(depth).where((entry) => entry.id == id).firstOrNull;
    if (item == null ||
        item.disabled && !focusOnly ||
        item.kind == MenuEntryKind.separator) {
      return false;
    }
    if (depth == _path.length) return true;
    if (!_submenusClose(depth, SubmenuCloseReason.submenuSwitch)) return false;
    _timer?.cancel();
    _removeSubmenus(depth);
    _typeahead.reset();
    _active = id;
    notifyListeners();
    return true;
  }

  bool checked(MenuEntry entry) {
    final item = _byId[entry.id];
    if (item == null) return false;
    if (item.kind == MenuEntryKind.checkbox) {
      return item.checked ?? _checks.contains(item.id);
    }
    if (item.kind != MenuEntryKind.radio) return false;
    return radioValue(_radioGroups[item.id]!) == (item.radioValue ?? item.id);
  }

  /// The radio group of the radio item [id]: its `group`, or the
  /// [MenuRadioGroup] around it. Null for an entry that isn't a radio item.
  String? radioGroupOf(String id) => _radioGroups[id];

  /// The value of the radio item checked in [group], or null while none is.
  String? radioValue(String group) {
    final config = _byId[group];
    return config is MenuRadioGroup && config._controlled
        ? config.value
        : _radio[group] ??
              (config is MenuRadioGroup ? config.initialValue : null);
  }

  bool pending(String id) => _actions[id]?.pending ?? false;

  /// Whether an item's action is running, like one waiting for the answer of
  /// a dialog it opened.
  bool get acting => _actions.values.any((action) => action.pending);
  Object? error(String id) => _actions[id]?.error;
  Iterable<MenuEntry> get _focusable =>
      items.where((entry) => entry.kind != MenuEntryKind.separator);
  Iterable<MenuEntry> get _enabled =>
      _focusable.where((entry) => !entry.disabled);
  final _disclosureRequest = ChangeRequest();
  late final _latestOpen = LatestValue<bool>(() => _open);
  final _openingGuards = <bool Function()>{};

  /// A composite can hold the opening until another menu has closed.
  void Function() guardOpening(bool Function() guard) {
    _openingGuards.add(guard);
    return () => _openingGuards.remove(guard);
  }

  bool setOpen(
    bool value, {
    MenuReason reason = MenuReason.imperative,
    MenuFocus? focus,
    bool last = false,
    bool focusPopup = false,
    Object? returnValue,
  }) => _requestOpenChange(
    value,
    reason: reason,
    focus: _menuFocus(
      focus,
      last,
      focusPopup || reason == MenuReason.triggerHover,
    ),
    returnValue: returnValue,
  );

  bool toggle({MenuReason reason = MenuReason.imperative}) =>
      setOpen(!_latestOpen.value, reason: reason);

  bool _requestOpenChange(
    bool value, {
    required MenuReason reason,
    required MenuFocus focus,
    AnchorBox? anchor,
    MenuReason payloadReason = MenuReason.imperative,
    Object? trigger,
    Object? payload,
    Object? returnValue,
  }) {
    if (_disposed ||
        _disclosureRequest.isRequesting ||
        _latestOpen.value == value) {
      return false;
    }
    if (!value &&
        _path.isNotEmpty &&
        !_submenusClose(0, SubmenuCloseReason.parentClose)) {
      return false;
    }
    if (!value &&
        !dismissible &&
        const {
          MenuReason.escape,
          MenuReason.back,
          MenuReason.outside,
          MenuReason.focusOut,
          MenuReason.windowBlur,
          MenuReason.swipe,
        }.contains(reason)) {
      if (reason != MenuReason.windowBlur && reason != MenuReason.focusOut) {
        onDismissAttempt?.call(reason);
      }
      return false;
    }
    final change = PopupOpenChange<MenuReason, Object?>(
      value,
      reason,
      returnValue: value ? null : returnValue,
      source: resolveChangeSource(
        programmatic:
            reason == MenuReason.imperative || reason == MenuReason.unmount,
      ),
    );
    final previous = (trigger: _activeTrigger, payload: _payload);
    var requested = false;
    try {
      requested = _disclosureRequest.run(
        () {
          if (value) {
            if (trigger != null) _activeTrigger = trigger;
            _changePayload(payload, payloadReason);
          }
          if (onOpenChange case final callback?) {
            withChangeSource(change.source, () => callback(change));
          }
          if (value && change.cancelled && !_disposed) {
            _activeTrigger = previous.trigger;
            if (_payload != previous.payload) {
              onPayloadChange?.call(
                ValueChange(previous.payload, payloadReason),
              );
            }
          }
          return !change.cancelled;
        },
        () {
          final hover = reason == MenuReason.triggerHover;
          if (value) {
            _beforeOpen ??= previous;
            _anchor = anchor;
          }
          _requestedFocus = value ? (target: focus, hover: hover) : null;
          _requestedClose = value
              ? null
              : (reason: reason, source: change.source, value: returnValue);
          _closeReason = value ? null : reason;
          if (_controlled) {
            _latestOpen.ask(value);
            // Closed before the owner opened it: the opening won't come.
            if (!value && !_open) _cancelOpening(reason);
          } else {
            _applyOpen(value, focus);
          }
        },
      );
    } finally {
      if (value && !requested && !open) {
        _activeTrigger = previous.trigger;
        _payload = previous.payload;
        if (_requestedFocus == null) _cancelOpening(reason);
      }
    }
    return requested && (_controlled || _open == value);
  }

  /// Applies the owner's open state, preserving the trigger's requested focus
  /// unless the owner explicitly chooses an edge with [last].
  void syncOpen(bool value, {bool? last}) {
    if (_controlled) {
      _disclosureRequest.sync(() {
        _latestOpen.clear();
        if (_open != value) {
          var focus = _requestedFocus?.target ?? MenuFocus.first;
          if (last != null && _requestedFocus?.hover != true) {
            focus = last ? MenuFocus.last : MenuFocus.first;
          }
          _applyOpen(value, focus);
        } else if (value) {
          _requestedClose = null;
          _closeReason = null;
        } else {
          _cancelOpening(MenuReason.imperative);
        }
      });
    }
  }

  void _requestFocus(MenuFocus focus) {
    _openingFocus = focus;
    _focusRevision++;
    if (focus == MenuFocus.first || focus == MenuFocus.last) {
      _active =
          (focus == MenuFocus.first
                  ? _focusable.firstOrNull
                  : _focusable.lastOrNull)
              ?.id;
    }
  }

  void _applyOpen(bool value, MenuFocus focus) {
    final hover = _requestedFocus?.hover ?? false;
    _requestedFocus = null;
    if (value && !_open && !_openingGuards.toList().every((guard) => guard())) {
      _cancelOpening(MenuReason.imperative);
      return;
    }
    _beforeOpen = null;
    if (!value) {
      _anchor = null;
      _settle(MenuReason.imperative);
    }
    _hoverOpened = value && hover;
    if (value) _closeReason = null;
    _timer?.cancel();
    _clearAnnouncements();
    _session++;
    _open = value;
    if (!value) _triggerRevision++;
    _path.clear();
    _escapeAsked.clear();
    _typeahead.reset();
    _active = null;
    if (value) _requestFocus(focus);
    notifyListeners();
    if (!value && !_open) _activeTrigger = null;
  }

  void highlight(String id) {
    if (!open || _active == id || !_focusable.any((e) => e.id == id)) return;
    _timer?.cancel();
    _active = id;
    notifyListeners();
  }

  Timer? _timer;
  void hover(String id) {
    highlight(id);
    _timer?.cancel();
    if (_active == id &&
        _byId[id]?.kind == MenuEntryKind.submenu &&
        !_byId[id]!.disabled) {
      _timer = Timer(hoverDelay, () => enter(id));
    }
  }

  void cancelHover() => _timer?.cancel();
  void move(int delta) {
    final items = _focusable.toList();
    if (!open || items.isEmpty) return;
    final current = items.indexWhere((e) => e.id == active);
    if (current < 0) {
      edge(delta < 0);
      return;
    }
    final index = current + delta;
    highlight(
      items[loop ? index % items.length : index.clamp(0, items.length - 1)].id,
    );
  }

  void edge(bool last) {
    final e = last ? _focusable.lastOrNull : _focusable.firstOrNull;
    if (e != null) highlight(e.id);
  }

  final _typeahead = Typeahead();

  /// Highlights a matching command. An unmatched space is available to activate it.
  bool type(String key, {DateTime? now}) {
    if (!open || key.runes.length != 1) return false;
    final items = _focusable.toList();
    final index = items.indexWhere((e) => e.id == active);
    final match = _typeahead.search<MenuEntry>(
      key,
      items,
      index,
      (entry) => entry.label,
      Duration(microseconds: (now ?? DateTime.now()).microsecondsSinceEpoch),
    );
    if (match == null) {
      if (key == ' ') _typeahead.reset();
      return false;
    }
    highlight(match.id);
    return true;
  }

  bool enter(String id) {
    final e = _enabled.where((e) => e.id == id).firstOrNull;
    if (!open || e?.kind != MenuEntryKind.submenu) return false;
    _timer?.cancel();
    _escapeAsked.remove(id);
    _path.add(id);
    _typeahead.reset();
    _active = _focusable.firstOrNull?.id;
    notifyListeners();
    return true;
  }

  /// Gives the deepest submenu the first Escape. A controlled submenu that
  /// accepted a close and stayed open passes the next Escape to its parent.
  bool escape() {
    for (final submenu in _path.toList().reversed) {
      if (_escapeAsked.contains(submenu)) continue;
      final change = ValueChange(false, SubmenuCloseReason.escape);
      onSubmenuClose?.call(submenu, change);
      if (change.cancelled) return false;
      if (_path.contains(submenu)) {
        if (keepsSubmenuOpen?.call(submenu) == true) {
          _escapeAsked.add(submenu);
        } else {
          syncSubmenuClosed(submenu);
        }
      }
      return true;
    }
    return setOpen(false, reason: MenuReason.escape);
  }

  /// Applies a controlled submenu close without issuing another request.
  bool syncSubmenuClosed(String submenu) {
    final depth = _path.indexOf(submenu);
    if (depth < 0) return false;
    _timer?.cancel();
    _removeSubmenus(depth);
    _active = submenu;
    _typeahead.reset();
    notifyListeners();
    return true;
  }

  void _removeSubmenus(int depth) {
    if (depth >= _path.length) return;
    _escapeAsked.removeAll(_path.skip(depth));
    _path.removeRange(depth, _path.length);
  }

  bool back() => _path.isNotEmpty && syncSubmenuClosed(_path.last);

  Iterable<MenuAgentTrigger? Function()> _triggersOf(String? owner) => [
    for (final entry in _agentTriggers)
      if (entry.owner == owner) entry.resolve,
  ];

  /// Whether a mounted trigger of [owner], or of no owner, can be used now, or
  /// null while none is mounted.
  bool? agentTriggersUsable({String? owner}) {
    final triggers = {..._triggersOf(null), ..._triggersOf(owner)};
    return triggers.isEmpty
        ? null
        : triggers.any((resolve) => resolve() != null);
  }

  void bindObservation(
    ValueObservationBinding<bool> binding,
    ObservationRegistry? registry, {
    required String label,
    String? Function()? resolveRow,
    List<String> Function()? resolveSections,
    MenuAgentTrigger? Function()? primaryTrigger,
    String? triggerOwner,

    /// Runs once an agent opened the menu at its trigger, so a position an
    /// earlier opening left doesn't count.
    void Function()? onAgentOpen,
  }) {
    MenuAgentTrigger? usable() =>
        primaryTrigger?.call() ??
        _triggersOf(
          triggerOwner,
        ).map((resolve) => resolve()).nonNulls.firstOrNull;
    bool setAgentOpen(bool next) {
      if (open == next) return true;
      if (!next || primaryTrigger == null) return setOpen(next);
      final trigger = usable();
      if (trigger == null) return false;
      if (!triggerFrom(trigger.key, payload: trigger.payload, toggle: false)) {
        return false;
      }
      onAgentOpen?.call();
      return true;
    }

    // The entry a press names, while it can be pressed.
    MenuEntry? pressable(List<Object?> args) {
      if (args.length != 1 || args.single is! String) return null;
      final value = args.single as String;
      final labeled = _enabled.where((entry) => entry.label == value);
      final entry =
          _enabled.where((entry) => entry.id == value).firstOrNull ??
          (labeled.length == 1 ? labeled.single : null);
      return entry == null || pending(entry.id) ? null : entry;
    }

    binding.bind(
      registry,
      this,
      component: 'menu',
      key: 'open',
      action: 'setOpen',
      read: () => open,
      write: setAgentOpen,
      locked: () => false,
      unavailable: () => open || primaryTrigger == null || usable() != null
          ? null
          : 'its trigger is disabled',
      label: label,
      resolveRow: resolveRow,
      resolveSections: resolveSections,
      items: () => items
          .where((entry) => entry.kind != MenuEntryKind.separator)
          .map(
            (entry) => AgentItem(
              entry.id,
              entry.label,
              disabled: entry.disabled,
              confirm: agentConfirm(entry.id),
            ),
          ),
      takes: (step) =>
          step.action != 'press' || pressable(step.arguments) != null,
      extraActions: () => {
        'press': (args) {
          final entry = pressable(args);
          if (entry == null) return false;
          if (open) return _activate(entry, MenuReason.item);
          final confirm = agentConfirm(entry.id);
          if (!setAgentOpen(true) || !open) return false;
          // Opening it can change what it lists.
          final now = pressable(args);
          if (now == null ||
              now.id != entry.id ||
              now.label != entry.label ||
              agentConfirm(now.id) != confirm) {
            setAgentOpen(false);
            return false;
          }
          return _activate(now, MenuReason.item);
        },
      },
    );
  }

  Future<void> choose([
    String? id,
    ActionInput input = const ActionInput(),
  ]) async {
    final e = _enabled.where((e) => e.id == (id ?? active)).firstOrNull;
    if (!open || e == null) return;
    await _activate(e, MenuReason.item, input);
  }

  final _shortcutTriggers =
      <
        ({
          String keys,
          String? owner,
          bool Function() available,
          MenuTriggerTarget Function() target,
        })
      >[];

  /// Declares an opener in its menu's registry while the trigger is mounted.
  void Function() registerShortcutTrigger(
    String keys, {
    String? owner,
    required bool Function() available,
    required MenuTriggerTarget Function() target,
  }) {
    final trigger = (
      keys: keys,
      owner: owner,
      available: available,
      target: target,
    );
    _shortcutTriggers.add(trigger);
    _refreshShortcuts();
    return () {
      if (_shortcutTriggers.remove(trigger)) _refreshShortcuts();
    };
  }

  void _refreshShortcuts() {
    for (final update in _shortcutUpdates.toList()) {
      update();
    }
  }

  void Function() registerShortcuts(
    SdkShortcutRegistry registry, {
    String? scope,
    String? owner,
  }) {
    final removers = <void Function()>[];
    void visit(List<MenuEntry> items) {
      for (final item in _rows(items)) {
        if (item.disabled || item.kind == MenuEntryKind.separator) continue;
        if (item.kind == MenuEntryKind.submenu) {
          visit(item.children);
          continue;
        }
        if (item.shortcut case final keys? when keys.isNotEmpty) {
          removers.add(
            registry.register(
              ShortcutBinding(
                keys,
                () => unawaited(_activate(item, MenuReason.shortcut)),
                description: item.label,
                scope: scope,
                when: () => (open || itemShortcuts) && !pending(item.id),
              ),
            ),
          );
        }
      }
    }

    void refresh() {
      for (final remove in removers) {
        remove();
      }
      removers.clear();
      visit(entries);
      for (final trigger in _shortcutTriggers.where(
        (trigger) => trigger.owner == owner,
      )) {
        removers.add(
          registry.register(
            ShortcutBinding(
              trigger.keys,
              () {
                if (open) {
                  setOpen(false, reason: MenuReason.shortcut);
                } else {
                  final target = trigger.target();
                  triggerFrom(
                    target.key,
                    payload: target.payload,
                    reason: MenuReason.shortcut,
                  );
                }
              },
              scope: scope,
              when: trigger.available,
            ),
          ),
        );
      }
    }

    refresh();
    _shortcutUpdates.add(refresh);
    void detach() {
      _shortcutUpdates.remove(refresh);
      _shortcutCleanup.remove(detach);
      for (final remove in removers) {
        remove();
      }
      removers.clear();
    }

    _shortcutCleanup.add(detach);
    return detach;
  }

  Future<bool> _activate(
    MenuEntry e,
    MenuReason reason, [
    ActionInput input = const ActionInput(),
  ]) async {
    if (_actions[e.id]?.running == true) return false;
    final session = _session;
    switch (e.kind) {
      case MenuEntryKind.submenu:
        return enter(e.id);
      case MenuEntryKind.group:
      case MenuEntryKind.separator:
        return false;
      case MenuEntryKind.checkbox:
        final change = ValueChange(!checked(e), reason);
        e.onCheckedChange?.call(change);
        if (change.cancelled) return false;
        onCheckedChange?.call(e.id, change);
        if (change.cancelled || _byId[e.id]?.kind != e.kind) return false;
        if (e.checked == null) {
          if (change.value) {
            _checks.add(e.id);
          } else {
            _checks.remove(e.id);
          }
        }
      case MenuEntryKind.radio:
        if (!checked(e)) {
          final group = _radioGroups[e.id]!;
          final config = _byId[group];
          final value = e.radioValue ?? e.id;
          final change = ValueChange(value, reason);
          if (config is MenuRadioGroup) config.onValueChange?.call(change);
          if (change.cancelled) return false;
          onRadioChange?.call(group, change);
          if (change.cancelled || _radioGroups[e.id] != group) return false;
          if (config is! MenuRadioGroup || !config._controlled) {
            _radio[group] = value;
          }
        }
      case MenuEntryKind.action:
        if (onAction != null ||
            onActionWithDetails != null ||
            e.onSelect != null) {
          final details = ActionDetails(input);
          final action = _actions.putIfAbsent(e.id, ButtonAction.new);
          var cancelled = false;
          await action.pressAll(
            (track) {
              final selection = ActionSelection(e.id, reason, details);
              track(e.onSelect?.call(selection));
              cancelled = selection.cancelled;
              if (!cancelled) {
                track(onAction?.call(e.id));
                track(onActionWithDetails?.call(e.id, details));
              }
            },
            changed: () {
              if (!identical(_actions[e.id], action)) return;
              if (session != _session) {
                notifyListeners();
                return;
              }
              _announcements.update(e.id, action.pending, notifyListeners);
              notifyListeners();
            },
          );
          if (!identical(_actions[e.id], action) ||
              cancelled ||
              action.error != null ||
              session != _session) {
            return false;
          }
        }
    }
    notifyListeners();
    if (e.closeOnSelect && session == _session) setOpen(false, reason: reason);
    return true;
  }

  void _clearAnnouncements() => _announcements.clear();

  void dispose() {
    _disposed = true;
    _settle(MenuReason.unmount);
    _agentTriggers.clear();
    _shortcutTriggers.clear();
    for (final remove in _shortcutCleanup.toList()) {
      remove();
    }
    _clearAnnouncements();
    _timer?.cancel();
    _session++;
    _triggerRevision++;
  }
}

/// A held trigger press can activate a leaf item in the same open menu.
class MenuTriggerPress {
  MenuTriggerPress._(
    this._menu,
    this._trigger,
    this._revision,
    this._startTime,
    this._start,
    this._source,
  );
  final SdkMenuController _menu;
  final Object _trigger;
  final int _revision;
  final Duration _startTime;
  final PointerPosition _start;
  final ChangeSource _source;
  bool _released = false;

  void release({
    required Duration time,
    required PointerPosition point,
    ActionInput input = const ActionInput(),
    required bool overTrigger,
    required bool insideMenu,
    ({int depth, String id})? item,
  }) {
    if (_released) return;
    _released = true;
    if (!_menu.open ||
        _menu.activeTrigger != _trigger ||
        _menu._triggerRevision != _revision ||
        time - _startTime < const Duration(milliseconds: 200)) {
      return;
    }
    final dx = point.x - _start.x, dy = point.y - _start.y;
    if (overTrigger && dx * dx + dy * dy <= 16) return;
    if (item != null) {
      final entry = _menu._byId[item.id];
      if (entry == null ||
          entry.kind == MenuEntryKind.submenu ||
          entry.kind == MenuEntryKind.group ||
          !_menu.address(item.depth, item.id)) {
        return;
      }
      withChangeSource(_source, () => unawaited(_menu.choose(item.id, input)));
    } else if (!overTrigger && !insideMenu) {
      withChangeSource(
        _source,
        () => _menu.setOpen(false, reason: MenuReason.triggerRelease),
      );
    }
  }
}

/// Keeps the parent row active while a pointer crosses toward its open submenu.
class MenuPointer {
  MenuPointer(this.controller);
  final SdkMenuController controller;
  // Subscribe on the first pointer interaction. Until then there is nothing
  // to stop, and a server render that never interacts keeps no listener.
  bool _listening = false;
  void _listen() {
    if (_listening) return;
    _listening = true;
    controller.addListener(_changed);
  }

  final _bridge = PopupHoverBridge();
  PointerPosition? _last;
  (int, String)? _from, _pointed;
  bool get crossing => _bridge.active;

  void _changed() {
    final from = _from;
    if (!controller.open ||
        from != null && controller._path.elementAtOrNull(from.$1) != from.$2) {
      _stop();
    }
  }

  void _stop() {
    _bridge.stop();
    _from = _pointed = null;
  }

  void enterPanel(int depth) {
    final from = _from;
    if (from != null && depth > from.$1) _stop();
  }

  void track(PointerPosition point) => _last = point;

  /// Whether the pointer hasn't moved to [point]. Browsers and Flutter report
  /// an exit without movement when a panel flips or resizes away from it.
  bool stationary(PointerPosition point) => _last == point;

  void leave(int depth, String id, PointerPosition point) {
    if (stationary(point)) return;
    _listen();
    if (_pointed == (depth, id)) _pointed = null;
    controller.cancelHover();
    if (controller._path.elementAtOrNull(depth) != id) return;
    _from = (depth, id);
    _bridge.start(point);
  }

  void move(
    int depth,
    String id,
    PointerPosition point, {
    AnchorBox? childPanel,
    bool sheet = false,
  }) {
    if (!controller.open || _last == point && controller.active != null) return;
    _listen();
    _last = point;
    final row = (depth, id);
    _pointed = row;
    if (controller._path.elementAtOrNull(depth) == id) {
      _stop();
      return;
    }
    void apply() {
      if (_pointed != row) return;
      _stop();
      if (!controller.address(depth, id, focusOnly: true)) return;
      if (sheet) {
        controller.highlight(id);
      } else {
        controller.hover(id);
      }
    }

    if (!sheet &&
        _from?.$1 == depth &&
        childPanel != null &&
        _bridge.move(point, childPanel, horizontal: true, onRest: apply)) {
      return;
    }
    apply();
  }

  void dispose() {
    _stop();
    controller.cancelHover();
    controller.removeListener(_changed);
    _listening = false;
  }
}
