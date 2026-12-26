import 'dart:async';

import 'controller.dart';
import 'dialog.dart';
import 'drawer.dart';
import 'popover.dart' show PopupPresentation;
import 'popup_triggers.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

typedef SdkDialogController = DialogController<Object?, Object?>;

class SdkDialogOptions {
  /// Renders [controller]'s open state, payload and pending close action.
  const SdkDialogOptions({
    required SdkDialogController this.controller,
    required this.id,
    this.modal,
    this.trapFocus = false,
    this.presentation = PopupPresentation.popover,
    this.keepMounted = false,
    this.returnFocus = true,
    this.persistentElements = const [],
    this.pendingAnnouncement = 'Loading',
    this.onOpenChangeComplete,
  }) : open = null,
       defaultOpen = false,
       onOpenChange = null,
       onPayloadChange = null,
       dismissible = true,
       onDismissAttempt = null,
       closeOnOutsidePress = null;

  /// Creates a dialog controller for each mount. A non-null [open] gives
  /// ownership of the open state to the caller.
  const SdkDialogOptions.declarative({
    required this.id,
    this.open,
    this.defaultOpen = false,
    this.onOpenChange,
    this.onPayloadChange,
    this.dismissible = true,
    this.onDismissAttempt,
    this.closeOnOutsidePress,
    this.modal,
    this.trapFocus = false,
    this.presentation = PopupPresentation.popover,
    this.keepMounted = false,
    this.returnFocus = true,
    this.persistentElements = const [],
    this.pendingAnnouncement = 'Loading',
    this.onOpenChangeComplete,
  }) : controller = null;

  final SdkDialogController? controller;

  /// The content id, and the prefix of its title and description ids.
  final String id;
  final bool? open, closeOnOutsidePress;
  final bool defaultOpen, dismissible;
  final void Function(PopupOpenChange<PopupReason, Object?> change)?
  onOpenChange;
  final void Function(ValueChange<Object?, PopupReason> change)?
  onPayloadChange;
  final void Function(PopupReason reason)? onDismissAttempt;

  /// Defaults to true unless [trapFocus] keeps focus in a non-modal dialog.
  final bool? modal;
  final bool trapFocus, keepMounted, returnFocus;
  final PopupPresentation presentation;

  /// CSS selectors, on the web, for controls that stay usable while open.
  final List<String> persistentElements;
  final String pendingAnnouncement;
  final void Function(bool open)? onOpenChangeComplete;
}

/// The props of a trigger. Give each trigger a distinct [id]; the renderer
/// returns focus to the trigger that opened the dialog.
class DialogTriggerProps {
  const DialogTriggerProps({this.id, this.payload, this.disabled = false});
  final String? id;
  final Object? payload;
  final bool disabled;
}

class DialogCloseProps {
  const DialogCloseProps({this.value, this.action, this.key = 'close'});
  final Object? value;

  /// Runs before closing. The dialog stays open while it is pending, and
  /// when it fails [DialogCloseState.error] holds the error.
  final FutureOr<void> Function()? action;
  final String key;
}

/// Call [press] on activation, and with `shortcut: true` for a keyboard
/// shortcut, which toggles the dialog from anywhere.
typedef DialogTriggerState = ({
  bool open,
  bool disabled,
  String controls,
  void Function({bool shortcut}) press,
});
typedef DialogBackdropState = ({bool open, bool modal});
typedef DialogContentState = ({
  String id,
  bool open,
  Object? payload,
  bool alert,
  bool modal,
  bool nested,
  String labelledBy,
  String? describedBy,
  bool pendingAnnouncement,
  String pendingText,
});
typedef DialogTextState = ({String id});

/// [autofocus] asks an alert dialog's close parts to take initial focus.
typedef DialogCloseState = ({
  bool autofocus,
  bool pending,
  Object? error,
  void Function() press,
});

/// A custom viewport wraps the content. [keepMounted] retains its children
/// while the dialog is closed.
class DialogViewportProps {
  const DialogViewportProps({this.placed = false, this.keepMounted = false});
  final bool placed, keepMounted;
}

typedef DialogViewportState = ({
  bool open,
  bool present,
  bool hidden,
  PopupPresentation presentation,
});

typedef DialogParts = ({
  PrimitiveSlot<DialogTriggerProps, DialogTriggerState> trigger,
  PrimitiveSlot<void, DialogBackdropState> backdrop,
  PrimitiveSlot<void, DialogContentState> content,
  PrimitiveSlot<void, DialogTextState> title,
  PrimitiveSlot<void, DialogTextState> description,
  PrimitiveSlot<DialogCloseProps, DialogCloseState> close,
  PrimitiveSlot<DialogViewportProps?, DialogViewportState> viewport,
});

class DialogApi {
  DialogApi._(this._context, this.alert) {
    _bind();
  }

  /// Whether options changed in a way that needs a new owned controller.
  bool _replaces(SdkDialogOptions old, SdkDialogOptions options) =>
      (old.open == null) != (options.open == null) ||
      old.dismissible != options.dismissible ||
      old.closeOnOutsidePress != options.closeOnOutsidePress;

  SdkDialogController _create(SdkDialogOptions options, bool wasOpen) =>
      SdkDialogController(
        initialOpen: wasOpen || options.defaultOpen,
        controlledOpen: options.open,
        dismissible: options.dismissible,
        alert: alert,
        closeOnOutsidePress: options.closeOnOutsidePress,
        onOpenChange: (change) => _context.options.onOpenChange?.call(change),
        onPayloadChange: (change) =>
            _context.options.onPayloadChange?.call(change),
        onDismissAttempt: (reason) =>
            _context.options.onDismissAttempt?.call(reason),
      );

  /// Syncs an owned controller with options that keep it.
  void _syncOwned(SdkDialogOptions options) {
    if (options.open case final open?) controller.syncOpen(open);
  }

  void _bind() {
    SdkDialogOptions? previous;
    void Function()? detach;
    void sync() {
      if (!_context.setState(controller.isOpen)) _context.notifyListeners();
    }

    void bind(SdkDialogOptions options) {
      final old = previous;
      previous = options;
      final supplied = options.controller;
      final replace =
          old == null ||
          !identical(old.controller, supplied) ||
          supplied == null && _replaces(old, options);
      if (replace) {
        detach?.call();
        final wasOpen = old != null && _controller.isOpen;
        _controller = supplied ?? _create(options, wasOpen);
        detach = _context.listenTo(controller, sync);
      } else if (supplied == null) {
        _syncOwned(options);
      }
      sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() => detach?.call());
  }

  final PrimitiveContext<SdkDialogOptions, bool> _context;
  final bool alert;
  late SdkDialogController _controller;
  SdkDialogController get controller => _controller;
  Object? Function(String? id)? _trigger;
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

  var _descriptions = 0;

  SdkDialogOptions get options => _context.options;
  String get id => options.id;
  bool get isOpen => controller.isOpen;
  bool get modal => options.modal ?? !options.trapFocus;

  /// Whether a description part is mounted to describe the content.
  bool get described => _descriptions > 0;

  /// The renderer resolves a trigger id to the object it returns focus to.
  void bindTriggerResolver(Object? Function(String? id) resolve) {
    if (_context.mounted) _trigger = resolve;
  }

  Future<PopupResult<Object?>>? open({Object? payload}) =>
      _context.mounted ? controller.open(payload: payload) : null;
  bool close({Object? value}) =>
      _context.mounted && controller.close(value: value);

  // Parts register while building, so dependents hear of it afterwards.
  PrimitivePartBinding _bindDescription() {
    void changed() => scheduleMicrotask(() {
      if (_context.mounted) _context.notifyListeners();
    });
    _descriptions++;
    changed();
    var bound = true;
    return (
      update: (_) {},
      dispose: () {
        if (!bound) return;
        bound = false;
        _descriptions--;
        changed();
      },
    );
  }

  DialogTriggerState _triggerState(DialogTriggerProps props) {
    _triggers.saw(props.id, payload: props.payload, disabled: props.disabled);
    return (
      open: isOpen,
      disabled: props.disabled,
      controls: id,
      press: ({shortcut = false}) {
        if (!_context.mounted || props.disabled) return;
        controller.pressFrom(
          _trigger?.call(props.id) ?? props.id ?? props,
          payload: props.payload,
          shortcut: shortcut,
        );
      },
    );
  }

  DialogContentState _content() => (
    id: id,
    open: isOpen,
    payload: controller.payload,
    alert: alert || controller.alert,
    modal: modal || alert || controller.alert,
    nested: controller.nested,
    labelledBy: '$id-title',
    describedBy: described ? '$id-description' : null,
    pendingAnnouncement: controller.announcePending,
    pendingText: options.pendingAnnouncement,
  );

  DialogCloseState _close(DialogCloseProps props) => (
    autofocus: alert || controller.alert,
    pending: controller.pendingAction != null,
    error: controller.actionError(props.key),
    press: () {
      if (_context.mounted) {
        controller.pressClose(
          value: props.value,
          key: props.key,
          action: props.action,
        );
      }
    },
  );
}

PrimitiveDefinition<O, bool, A, P>
_dialog<O extends SdkDialogOptions, A extends DialogApi, P>(
  String name,
  String schema,
  A Function(PrimitiveContext<O, bool> context) api,
  P Function(PrimitiveContext<O, bool> context, A api) parts,
) => PrimitiveDefinition(
  name: name,
  schema: primitiveSchemas[schema]!,
  initial: (options) =>
      options.controller?.isOpen ?? options.open ?? options.defaultOpen,
  api: api,
  observedKey: 'open',
  restore: (api, open) =>
      open ? api.open() != null || api.isOpen : api.close() || !api.isOpen,
  agentActions: (_, api) => {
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
    triggerInReach: () => !api._content().modal && api._triggerUsable,
  ),
  bindings: (api) => {
    'description': (_) => api._bindDescription(),
    'trigger': api._triggers.bind,
  },
  parts: parts,
);

DialogParts _dialogParts(PrimitiveContext<Object?, bool> _, DialogApi api) => (
  trigger: PrimitiveSlot<DialogTriggerProps, DialogTriggerState>(
    api._triggerState,
  ),
  backdrop: PrimitiveSlot<void, DialogBackdropState>(
    (_) => (open: api.isOpen, modal: api._content().modal),
  ),
  content: PrimitiveSlot<void, DialogContentState>((_) => api._content()),
  title: PrimitiveSlot<void, DialogTextState>((_) => (id: '${api.id}-title')),
  description: PrimitiveSlot<void, DialogTextState>(
    (_) => (id: '${api.id}-description'),
  ),
  close: PrimitiveSlot<DialogCloseProps, DialogCloseState>(api._close),
  viewport: PrimitiveSlot<DialogViewportProps?, DialogViewportState>((props) {
    final presentation = api is DrawerApi
        ? PopupPresentation.sheet
        : api.options.presentation;
    final placed = props?.placed == true;
    return (
      open: api.isOpen,
      present: placed
          ? api.isOpen || props!.keepMounted
          : presentation == PopupPresentation.sheet,
      hidden: placed && !api.isOpen,
      presentation: presentation,
    );
  }),
);

final dialogPrimitive = _dialog<SdkDialogOptions, DialogApi, DialogParts>(
  'dialog',
  'dialog',
  (context) => DialogApi._(context, false),
  _dialogParts,
);

/// A dialog that interrupts with a required response. It is always modal,
/// and Escape and outside presses ask [SdkDialogOptions.onDismissAttempt].
final alertDialogPrimitive = _dialog<SdkDialogOptions, DialogApi, DialogParts>(
  'alert-dialog',
  'alertDialog',
  (context) => DialogApi._(context, true),
  _dialogParts,
);

typedef SdkDrawerController = DrawerController<Object?, Object?>;

class SdkDrawerOptions extends SdkDialogOptions {
  /// Renders [controller]'s open state, snap point and drag.
  const SdkDrawerOptions({
    required SdkDrawerController super.controller,
    required super.id,
    super.trapFocus,
    super.keepMounted,
    super.returnFocus,
    super.persistentElements,
    super.pendingAnnouncement,
    super.onOpenChangeComplete,
    this.driver = DrawerDriver.auto,
    this.themeColor = false,
    this.preventEdgeSwipe = false,
  }) : snapPoints = const [DrawerSnap.content()],
       snapPoint = null,
       defaultSnapPoint = null,
       onSnapPointChange = null,
       side = DrawerSide.bottom,
       modalAbove = null,
       expandOnScroll = true,
       physics = const DrawerPhysics();

  /// Creates a drawer controller for each mount. A non-null [snapPoint]
  /// gives ownership of the snap point to the caller.
  const SdkDrawerOptions.declarative({
    required super.id,
    super.open,
    super.defaultOpen,
    super.onOpenChange,
    super.onPayloadChange,
    super.dismissible,
    super.onDismissAttempt,
    super.closeOnOutsidePress,
    super.modal,
    super.trapFocus,
    super.keepMounted,
    super.returnFocus,
    super.persistentElements,
    super.pendingAnnouncement,
    super.onOpenChangeComplete,
    this.snapPoints = const [DrawerSnap.content()],
    this.snapPoint,
    this.defaultSnapPoint,
    this.onSnapPointChange,
    this.side = DrawerSide.bottom,
    this.modalAbove,
    this.expandOnScroll = true,
    this.physics = const DrawerPhysics(),
    this.driver = DrawerDriver.auto,
    this.themeColor = false,
    this.preventEdgeSwipe = false,
  }) : super.declarative();

  final List<DrawerSnap> snapPoints;
  final DrawerSnap? snapPoint, defaultSnapPoint, modalAbove;
  final void Function(ValueChange<DrawerSnap, DrawerSnapReason> change)?
  onSnapPointChange;
  final DrawerSide side;
  final bool expandOnScroll;
  final DrawerPhysics physics;

  /// Renderer options for the web.
  final DrawerDriver driver;
  final bool themeColor, preventEdgeSwipe;
}

/// The resize handle. [press] steps to the next snap point, cycling.
typedef DrawerHandleState = ({
  DrawerSnap snap,
  bool open,
  String controls,
  bool Function(String key, {bool rtl}) key,
  void Function() press,
});
typedef DrawerParts = ({
  PrimitiveSlot<DialogTriggerProps, DialogTriggerState> trigger,
  PrimitiveSlot<void, DialogBackdropState> backdrop,
  PrimitiveSlot<void, DialogContentState> content,
  PrimitiveSlot<void, DialogTextState> title,
  PrimitiveSlot<void, DialogTextState> description,
  PrimitiveSlot<DialogCloseProps, DialogCloseState> close,
  PrimitiveSlot<DialogViewportProps?, DialogViewportState> viewport,
  PrimitiveSlot<void, ({void Function() press})> shortcut,
  PrimitiveSlot<void, DrawerHandleState> handle,
  PrimitiveSlot<void, DrawerOutletState> outlet,
});

class DrawerApi extends DialogApi {
  DrawerApi._(PrimitiveContext<SdkDrawerOptions, bool> context)
    : super._(context, false);

  @override
  SdkDrawerOptions get options => _context.options as SdkDrawerOptions;
  SdkDrawerController get drawer => controller as SdkDrawerController;

  @override
  bool get modal => drawer.isModal;

  @override
  bool _replaces(SdkDialogOptions old, SdkDialogOptions options) {
    if (super._replaces(old, options)) return true;
    final a = old as SdkDrawerOptions, b = options as SdkDrawerOptions;
    return (a.snapPoint == null) != (b.snapPoint == null) ||
        a.side != b.side ||
        a.modal != b.modal ||
        a.modalAbove != b.modalAbove ||
        a.expandOnScroll != b.expandOnScroll ||
        a.physics != b.physics ||
        a.defaultSnapPoint != b.defaultSnapPoint ||
        a.snapPoints.length != b.snapPoints.length ||
        [
          for (var i = 0; i < a.snapPoints.length; i++)
            a.snapPoints[i] == b.snapPoints[i],
        ].contains(false);
  }

  @override
  SdkDialogController _create(SdkDialogOptions options, bool wasOpen) {
    final o = options as SdkDrawerOptions;
    final before = _created;
    // An empty list keeps the drawer where it rests.
    final points = o.snapPoints.isNotEmpty
        ? o.snapPoints
        : [before?.snap ?? const DrawerSnap.content()];
    DrawerSnap? listed(DrawerSnap? point) =>
        point != null && points.contains(point) ? point : null;
    // An open drawer stays at its snap point while the new list keeps it,
    // and otherwise rests on its default, or the first point left.
    final created = SdkDrawerController(
      points: points,
      initial:
          listed(o.snapPoint) ??
          (wasOpen ? listed(before?.snap) : null) ??
          listed(o.defaultSnapPoint) ??
          points.first,
      side: o.side,
      controlled: o.snapPoint != null,
      onSnapChange: (change) => (_context.options as SdkDrawerOptions)
          .onSnapPointChange
          ?.call(change),
      physics: o.physics,
      expandOnScroll: o.expandOnScroll,
      modalAbove: o.modalAbove,
      modal: o.modal ?? !o.trapFocus,
      initialOpen: wasOpen || o.defaultOpen,
      controlledOpen: o.open,
      dismissible: o.dismissible,
      closeOnOutsidePress: o.closeOnOutsidePress,
      onOpenChange: (change) => _context.options.onOpenChange?.call(change),
      onPayloadChange: (change) =>
          _context.options.onPayloadChange?.call(change),
      onDismissAttempt: (reason) =>
          _context.options.onDismissAttempt?.call(reason),
    );
    _created = created;
    // An open drawer whose snap point left its list reports where it rests.
    if (wasOpen &&
        o.snapPoint == null &&
        before != null &&
        before.snap != created.snap) {
      o.onSnapPointChange?.call(
        ValueChange(created.snap, DrawerSnapReason.resize),
      );
    }
    return created;
  }

  SdkDrawerController? _created;

  @override
  void _syncOwned(SdkDialogOptions options) {
    super._syncOwned(options);
    if ((options as SdkDrawerOptions).snapPoint case final snap?) {
      drawer.syncSnap(snap);
    }
  }

  /// Moves an open or next-opened drawer to [point].
  bool setSnap(DrawerSnap point) =>
      _context.mounted &&
      drawer.setSnap(point, reason: DrawerSnapReason.imperative);

  DrawerHandleState _handle() => (
    snap: drawer.snap,
    open: isOpen,
    controls: id,
    key: (key, {rtl = false}) => _context.mounted && drawer.key(key, rtl: rtl),
    press: () {
      if (_context.mounted) {
        drawer.step(1, cycle: true, reason: DrawerSnapReason.handle);
      }
    },
  );
}

/// A dialog that slides from an edge and rests at snap points.
final drawerPrimitive = _dialog<SdkDrawerOptions, DrawerApi, DrawerParts>(
  'drawer',
  'drawer',
  DrawerApi._,
  (context, api) {
    final dialog = _dialogParts(context, api);
    return (
      trigger: dialog.trigger,
      backdrop: dialog.backdrop,
      content: dialog.content,
      title: dialog.title,
      description: dialog.description,
      close: dialog.close,
      viewport: dialog.viewport,
      shortcut: PrimitiveSlot<void, ({void Function() press})>(
        (_) => (
          press: () {
            if (context.mounted) {
              api.controller.pressFrom(api.id, shortcut: true);
            }
          },
        ),
      ),
      handle: PrimitiveSlot<void, DrawerHandleState>((_) => api._handle()),
      outlet: PrimitiveSlot<void, DrawerOutletState>((_) => api.drawer.outlet),
    );
  },
);
