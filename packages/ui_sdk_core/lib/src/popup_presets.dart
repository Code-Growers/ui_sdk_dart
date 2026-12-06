import 'dart:async';

import 'controller.dart';
import 'dialog.dart';
import 'popover.dart' show PopupPresentation;
import 'primitive.dart';

/// How Tab, Escape, outside presses and the window losing focus behave, by
/// the pattern a popup follows.
enum PopupBehavior {
  popover,
  dialog,
  menu,
  select,
  combobox,
  tooltip,
  hoverCard;

  /// Whether Tab out of the content closes it, as a menu or a native select.
  bool get tabCloses => this == menu || this == select;

  /// Whether the pointer and keyboard focus resting on a trigger open it.
  bool get hovers => this == tooltip || this == hoverCard;
}

/// The content's role. None for content that isn't a widget of its own.
enum PopupRole { dialog, alertdialog, menu, tooltip }

/// What being modal does: nothing, keep focus inside, block the pointer
/// outside, or all of it with the page inert.
enum PopupModal {
  nonmodal,
  trapFocus,
  pointer,
  modal;

  /// Whether the content is marked `aria-modal`. Trapping focus alone leaves
  /// the page usable, so it isn't.
  bool get marked => this == modal;
}

/// How a kind of popup behaves. Pass one of the presets to [popupPrimitive],
/// like [popoverPreset].
class PopupPreset {
  const PopupPreset({
    required this.behavior,
    this.role,
    this.modal,
    this.delay,
    this.closeDelay,
    this.focusDelay,
    this.payload = false,
    this.placement = false,
    this.sheet = false,
    this.dismissal = false,
    this.press = false,
    this.hover = false,
    this.focus = false,
    this.group = false,
    this.triggerName = false,
    this.resetStyles = false,
  });
  final PopupBehavior behavior;
  final PopupRole? role;

  /// The `modal` it has when the option doesn't say. Without one, the popup
  /// keeps `modal` itself and is never modal unless its option says.
  final PopupModal? modal;
  final Duration? delay, closeDelay, focusDelay;

  /// Hands each trigger's payload to the content.
  final bool payload;

  /// Placed beside its trigger.
  final bool placement;

  /// Can present as a sheet with the `presentation` option.
  final bool sheet;

  /// Takes `dismissible` and `onDismissAttempt`.
  final bool dismissal;

  /// Opens on a trigger press.
  final bool press;

  /// Opens when the pointer rests on the trigger.
  final bool hover;

  /// Opens when keyboard focus rests on the trigger.
  final bool focus;

  /// One open at a time, the next opening at once while one is warm.
  final bool group;

  /// An untitled popup is named after the trigger that opened it, by a copy
  /// of its text, since the page goes inert.
  final bool triggerName;

  /// Undoes the browser's own popover styles, so an arrow isn't clipped.
  final bool resetStyles;
}

/// Rich content opened from a button: a non-modal dialog placed beside its
/// trigger, that can open on hover and present as a sheet.
const popoverPreset = PopupPreset(
  behavior: PopupBehavior.popover,
  role: PopupRole.dialog,
  modal: PopupModal.nonmodal,
  payload: true,
  dismissal: true,
  placement: true,
  sheet: true,
  press: true,
  hover: true,
  resetStyles: true,
);

/// A modal dialog that can present as a sheet. An untitled one is named
/// after the trigger that opened it.
const dialogPreset = PopupPreset(
  behavior: PopupBehavior.dialog,
  role: PopupRole.dialog,
  modal: PopupModal.modal,
  payload: true,
  dismissal: true,
  sheet: true,
  press: true,
  triggerName: true,
  resetStyles: true,
);

/// Alert Dialog's: never a sheet, and it keeps `modal` itself.
const alertDialogPreset = PopupPreset(
  behavior: PopupBehavior.dialog,
  role: PopupRole.alertdialog,
  payload: true,
  dismissal: true,
  press: true,
  triggerName: true,
  resetStyles: true,
);

/// Drawer's: a sheet of its own, whose snap point decides `modal`.
const drawerPreset = PopupPreset(
  behavior: PopupBehavior.dialog,
  role: PopupRole.dialog,
  payload: true,
  dismissal: true,
  press: true,
  triggerName: true,
  resetStyles: true,
);

/// Menu's: placed beside its trigger, a sheet when asked, handing each
/// trigger's payload to the content. It keeps `modal` itself.
const menuPreset = PopupPreset(
  behavior: PopupBehavior.menu,
  role: PopupRole.menu,
  payload: true,
  dismissal: true,
  placement: true,
  sheet: true,
);

/// Select's: Tab closes it, and it is modal to the pointer.
const selectPreset = PopupPreset(
  behavior: PopupBehavior.select,
  modal: PopupModal.pointer,
  dismissal: true,
  placement: true,
  sheet: true,
);

/// The list of Combobox and Autocomplete: focus stays in their input, so
/// Tab is the browser's.
const comboboxPreset = PopupPreset(
  behavior: PopupBehavior.combobox,
  modal: PopupModal.nonmodal,
  dismissal: true,
  placement: true,
  sheet: true,
);

/// Date Picker's calendar: never modal, and its own inputs open it.
const datePickerPreset = PopupPreset(
  behavior: PopupBehavior.popover,
  dismissal: true,
  placement: true,
  sheet: true,
);

/// Trigger Menu's list, placed at the caret while focus stays in the editor.
/// It never presents as a sheet.
const triggerMenuPreset = PopupPreset(
  behavior: PopupBehavior.combobox,
  dismissal: true,
  placement: true,
);

/// A tooltip: it describes its trigger, opens when the pointer rests on it
/// and at once on keyboard focus, never takes focus, and only one is open at
/// a time, the next opening at once while one is open.
const tooltipPreset = PopupPreset(
  behavior: PopupBehavior.tooltip,
  role: PopupRole.tooltip,
  delay: Duration(milliseconds: 600),
  closeDelay: Duration.zero,
  focusDelay: Duration.zero,
  payload: true,
  placement: true,
  hover: true,
  focus: true,
  group: true,
  resetStyles: true,
);

/// A preview of what a link points to: it opens when the pointer or keyboard
/// focus rests on the link, Tab moves from the link into it, and focus
/// leaving closes it.
const hoverCardPreset = PopupPreset(
  behavior: PopupBehavior.hoverCard,
  delay: Duration(milliseconds: 600),
  closeDelay: Duration(milliseconds: 300),
  payload: true,
  placement: true,
  hover: true,
  focus: true,
  resetStyles: true,
);

/// The options a popup made with [popupPrimitive] reads.
class SdkPopupOptions {
  const SdkPopupOptions({
    this.id = 'popup',
    this.open,
    this.defaultOpen = false,
    this.onOpenChange,
    this.onPayloadChange,
    this.modal,
    this.presentation,
    this.dismissible = true,
    this.onDismissAttempt,
    this.openOnHover,
    this.delay,
    this.closeDelay,
    this.parent,
  });
  final String id;
  final bool? open;
  final bool defaultOpen;
  final void Function(PopupOpenChange<PopupReason, void>)? onOpenChange;

  /// Hears each trigger's payload as it reaches the content.
  final void Function(Object? payload, PopupReason reason)? onPayloadChange;
  final PopupModal? modal;
  final PopupPresentation? presentation;
  final bool dismissible;
  final void Function(PopupReason reason)? onDismissAttempt;

  /// Whether resting the pointer on a trigger opens it. Popups that open on
  /// a press only do with this set; hover presets do unless it is false.
  final bool? openOnHover;
  final Duration? delay, closeDelay;

  /// The popup this one opens inside, which another hover opening leaves open.
  final PopupApi? parent;
}

/// What a popup made with [popupPrimitive] holds.
typedef PopupState = ({
  bool open,
  PopupModal modal,

  /// `sheet`, `dialog` or `popover`: how it presents.
  String presentation,
  Object? payload,

  /// The trigger that opened it.
  String? trigger,
});

/// A trigger: its [id], the text that names an untitled popup it opens, and
/// the [payload] it hands the content.
class PopupTriggerProps {
  const PopupTriggerProps(this.id, {this.label, this.payload});
  final String id;
  final String? label;
  final Object? payload;
}

typedef PopupTriggerState = ({
  String id,

  /// Whether the popup is open from this trigger.
  bool open,
  String controls,

  /// A tooltip describes its trigger.
  String? describedBy,
  void Function() press,
  void Function() enter,
  void Function() leave,
  void Function() focus,
  void Function() blur,
});
typedef PopupContentState = ({
  String id,
  bool open,
  PopupRole? role,
  String? labelledBy,
  String? label,
  bool ariaModal,
  String? describedBy,

  /// Set while it presents as a sheet.
  String? presentation,
  bool placed,

  /// Tab moved focus out of the content.
  void Function() tabOut,

  /// Focus left the content and its trigger.
  void Function() focusLeave,

  /// Escape was pressed in the content.
  void Function() escape,

  /// A press landed outside the content and its trigger.
  void Function() outsidePress,
  void Function() enter,
  void Function() leave,
});
typedef PopupParts = ({
  PrimitiveSlot<PopupTriggerProps, PopupTriggerState> trigger,
  PrimitiveSlot<void, PopupContentState> content,
  PrimitiveSlot<void, ({String id})> title,
  PrimitiveSlot<void, ({String id})> description,
  PrimitiveSlot<void, ({void Function() press})> close,

  /// Points at the trigger; hidden from assistive technology.
  PrimitiveSlot<void, PopupArrowState> arrow,

  /// Beneath the popup and shown and hidden with it. A press on it is an
  /// outside press.
  PrimitiveSlot<void, PopupBackdropState> backdrop,
});
typedef PopupArrowState = ({bool open, bool ariaHidden});
typedef PopupBackdropState = ({
  bool open,
  bool hidden,
  String role,
  void Function() press,
});

/// A popup's behavior from its [preset]: opening, closing, modality,
/// presentation, naming and payloads.
class PopupApi {
  PopupApi._(this._context, this.preset) {
    final o = _context.options;
    controller = DialogController<Object?, void>(
      initialOpen: o.defaultOpen,
      controlledOpen: o.open,
      dismissible: !preset.dismissal || o.dismissible,
      onOpenChange: (change) => _context.options.onOpenChange?.call(change),
      onDismissAttempt: preset.dismissal
          ? (reason) => _context.options.onDismissAttempt?.call(reason)
          : null,
    );
    _live.add(this);
    _context.onDispose(_context.listenTo(controller, _publish));
    _context.onDispose(() {
      _openTimer?.cancel();
      _closeTimer?.cancel();
      _live.remove(this);
      _hoverOpen.remove(this);
    });
  }

  // Popups the pointer opened: another hover opening closes them.
  static final _hoverOpen = <PopupApi>{};
  static final _live = <PopupApi>{};

  final PrimitiveContext<SdkPopupOptions, PopupState> _context;
  final PopupPreset preset;
  late final DialogController<Object?, void> controller;
  PopupTriggerProps? _trigger;
  Object? _payload;
  PopupReason? _openedBy;
  Timer? _openTimer, _closeTimer;
  var _titles = 0, _descriptions = 0;

  String get id => _context.options.id;
  bool get isOpen => controller.isOpen;
  PopupApi? get parent => _context.options.parent;

  /// How it presents: a sheet only when its preset can be one and the option
  /// asks for it.
  String get presentation {
    if (preset.sheet &&
        _context.options.presentation == PopupPresentation.sheet) {
      return 'sheet';
    }
    return preset.sheet && preset.behavior == PopupBehavior.dialog
        ? 'dialog'
        : 'popover';
  }

  /// The app's `modal`, else modal while it presents as a sheet, else the
  /// preset's. A preset without one keeps `modal` itself: never modal unless
  /// the option says.
  PopupModal get modal {
    final option = _context.options.modal;
    if (preset.modal == null) return option ?? PopupModal.nonmodal;
    return option ??
        (presentation == 'sheet' ? PopupModal.modal : preset.modal!);
  }

  bool get _opensOnHover =>
      preset.hover && (_context.options.openOnHover ?? preset.behavior.hovers);
  Duration get _delay =>
      _context.options.delay ??
      preset.delay ??
      const Duration(milliseconds: 600);
  Duration get _closeDelay =>
      _context.options.closeDelay ?? preset.closeDelay ?? Duration.zero;

  PopupState _state() => (
    open: controller.isOpen,
    modal: modal,
    presentation: presentation,
    payload: preset.payload ? _payload : null,
    trigger: controller.isOpen ? _trigger?.id : null,
  );

  bool _wasOpen = false;
  void _publish() {
    final open = controller.isOpen;
    if (_wasOpen && !open) _closed();
    _wasOpen = open;
    if (!_context.setState(_state())) _context.notifyListeners();
  }

  void _closed() {
    _openTimer?.cancel();
    _closeTimer?.cancel();
    _openedBy = null;
    _hoverOpen.remove(this);
    for (final child in _live.toList()) {
      if (child.parent == this && child.isOpen) {
        child.close(reason: PopupReason.parentClose);
      }
    }
  }

  void _sync(SdkPopupOptions options) {
    if (options.open case final open?) controller.syncOpen(open);
    _publish();
  }

  bool _inside(PopupApi other) {
    for (PopupApi? at = parent; at != null; at = at.parent) {
      if (identical(at, other)) return true;
    }
    return false;
  }

  void _setPayload(PopupTriggerProps trigger, PopupReason reason) {
    if (!preset.payload || identical(trigger.payload, _payload)) return;
    _payload = trigger.payload;
    _context.options.onPayloadChange?.call(_payload, reason);
  }

  // Opens from [trigger], or hands an open popup over to it.
  void _openFrom(PopupTriggerProps trigger, PopupReason reason) {
    _openTimer?.cancel();
    _closeTimer?.cancel();
    if (isOpen) {
      if (_trigger?.id != trigger.id) {
        _trigger = trigger;
        _setPayload(trigger, reason);
        _publish();
      }
      return;
    }
    if (reason == PopupReason.triggerHover) {
      for (final other in _hoverOpen.toList()) {
        if (!identical(other, this) && !_inside(other)) {
          other.close(reason: PopupReason.triggerHover);
        }
      }
    }
    if (preset.group) {
      for (final other in _live.toList()) {
        if (!identical(other, this) && other.preset.group && other.isOpen) {
          other.close(reason: reason);
        }
      }
    }
    final previous = _trigger;
    _trigger = trigger;
    _setPayload(trigger, reason);
    controller.open(reason: reason);
    if (!isOpen && !controller.isOpen) {
      if (_context.options.open == null) _trigger = previous;
      return;
    }
    _openedBy = reason;
    if (reason == PopupReason.triggerHover) _hoverOpen.add(this);
    _publish();
  }

  /// Opens or closes from code.
  bool setOpen(bool open) => controller.setOpen(open);

  /// Opens with a [payload] for the content.
  Future<PopupResult<void>>? open({Object? payload}) {
    if (preset.payload) _payload = payload;
    final result = controller.open();
    _publish();
    return result;
  }

  bool close({PopupReason reason = PopupReason.imperative}) =>
      controller.close(reason: reason);

  void _leave() {
    _openTimer?.cancel();
    if (!isOpen || _openedBy != PopupReason.triggerHover) return;
    _closeTimer?.cancel();
    _closeTimer = Timer(
      _closeDelay,
      () => close(reason: PopupReason.triggerHover),
    );
  }

  bool get _groupWarm =>
      preset.group &&
      _live.any(
        (other) =>
            !identical(other, this) && other.isOpen && other.preset.group,
      );

  PopupTriggerState _triggerState(PopupTriggerProps props) => (
    id: props.id,
    open: controller.isOpen && _trigger?.id == props.id,
    controls: '$id-content',
    describedBy: preset.role == PopupRole.tooltip ? '$id-content' : null,
    press: () {
      if (!_context.mounted) return;
      if (preset.behavior == PopupBehavior.tooltip) {
        if (isOpen) close(reason: PopupReason.triggerPress);
        return;
      }
      if (!preset.press) return;
      if (isOpen && _trigger?.id == props.id) {
        // A press keeps open what the pointer opened.
        if (_openedBy == PopupReason.triggerHover) {
          _openedBy = PopupReason.triggerPress;
          _hoverOpen.remove(this);
          _closeTimer?.cancel();
          return;
        }
        close(reason: PopupReason.triggerPress);
        return;
      }
      _openFrom(props, PopupReason.triggerPress);
    },
    enter: () {
      if (!_context.mounted || !_opensOnHover) return;
      _closeTimer?.cancel();
      if (isOpen || _groupWarm) {
        _openFrom(props, PopupReason.triggerHover);
        return;
      }
      _openTimer?.cancel();
      _openTimer = Timer(
        _delay,
        () => _openFrom(props, PopupReason.triggerHover),
      );
    },
    leave: _leave,
    focus: () {
      if (!_context.mounted || !preset.focus) return;
      final delay = preset.focusDelay ?? _delay;
      if (delay == Duration.zero || isOpen) {
        _openFrom(props, PopupReason.triggerFocus);
        return;
      }
      _openTimer?.cancel();
      _openTimer = Timer(
        delay,
        () => _openFrom(props, PopupReason.triggerFocus),
      );
    },
    blur: () {
      _openTimer?.cancel();
      if (preset.behavior == PopupBehavior.tooltip && isOpen) {
        close(reason: PopupReason.focusOut);
      }
    },
  );

  PopupContentState _content() {
    final trigger = _trigger;
    final titled = _titles > 0;
    final untitled = !titled && preset.role != PopupRole.tooltip;
    final hovers = preset.behavior.hovers;
    return (
      id: '$id-content',
      open: controller.isOpen,
      role: preset.role,
      labelledBy: titled
          ? '$id-title'
          : untitled && !preset.triggerName && preset.role != null
          ? trigger?.id
          : null,
      label: untitled && preset.triggerName ? trigger?.label : null,
      ariaModal: modal.marked,
      describedBy: _descriptions > 0 ? '$id-description' : null,
      presentation: presentation == 'sheet' ? 'sheet' : null,
      placed: preset.placement,
      tabOut: () {
        if (preset.behavior.tabCloses) close(reason: PopupReason.focusOut);
      },
      focusLeave: () {
        if (hovers || preset.behavior.tabCloses) {
          close(reason: PopupReason.focusOut);
        }
      },
      escape: () {
        if (preset.dismissal || hovers) close(reason: PopupReason.escapeKey);
      },
      outsidePress: () {
        if (preset.dismissal || hovers) close(reason: PopupReason.outsidePress);
      },
      enter: () => _closeTimer?.cancel(),
      leave: _leave,
    );
  }

  PrimitivePartBinding _count(void Function(int delta) change) {
    change(1);
    void notify() {
      if (_context.mounted) _context.notifyListeners();
    }

    scheduleMicrotask(notify);
    var bound = true;
    return (
      update: (_) {},
      dispose: () {
        if (!bound) return;
        bound = false;
        change(-1);
        scheduleMicrotask(notify);
      },
    );
  }
}

/// A primitive for a popup an app writes itself, with the behavior of
/// [preset].
PrimitiveDefinition<SdkPopupOptions, PopupState, PopupApi, PopupParts>
popupPrimitive(String name, PopupPreset preset) => PrimitiveDefinition(
  name: name,
  initial: (o) => (
    open: o.open ?? o.defaultOpen,
    modal: PopupModal.nonmodal,
    presentation: 'popover',
    payload: null,
    trigger: null,
  ),
  sync: (options, previous) => previous,
  api: (context) {
    final api = PopupApi._(context, preset);
    api._wasOpen = api.isOpen;
    api._publish();
    context.onOptions(api._sync);
    return api;
  },
  bindings: (api) => {
    'title': (_) => api._count((delta) => api._titles += delta),
    'description': (_) => api._count((delta) => api._descriptions += delta),
  },
  parts: (_, api) => (
    trigger: PrimitiveSlot(api._triggerState),
    content: PrimitiveSlot((_) => api._content()),
    title: PrimitiveSlot((_) => (id: '${api.id}-title')),
    description: PrimitiveSlot((_) => (id: '${api.id}-description')),
    close: PrimitiveSlot(
      (_) => (press: () => api.close(reason: PopupReason.closePress)),
    ),
    arrow: PrimitiveSlot((_) => (open: api.isOpen, ariaHidden: true)),
    backdrop: PrimitiveSlot(
      (_) => (
        open: api.isOpen,
        hidden: !api.isOpen,
        role: 'presentation',
        press: api._content().outsidePress,
      ),
    ),
  ),
);
