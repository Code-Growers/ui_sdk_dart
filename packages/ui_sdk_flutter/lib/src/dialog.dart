import 'popup_back.dart';
import 'popup_layout.dart'
    show
        PopupFocusOrder,
        PopupReturnPath,
        PopupTabFlow,
        popupPresentsAsSheet,
        returnPopupFocus;
import 'persistent_overlay.dart';
import 'field.dart' show SdkFieldSet;
import 'primitive.dart' show SdkObservationScope, SdkObservationRow;

import 'dart:async';

import 'shortcuts.dart';

import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';
import 'controller_view.dart';

/// A modal or non-modal dialog that keeps focus inside while open and returns
/// it on close.
class SdkDialog<P, R> extends StatefulWidget {
  const SdkDialog({
    super.key,
    required this.title,
    this.trigger,
    this.triggerShortcut,
    bool? modal,
    this.trapFocus = false,
    this.presentation = PopupPresentation.popover,
    required this.controller,
    required this.content,
    this.payload,
    this.description,
    this.closeLabel = 'Close',
    this.closeAction,
    this.closeValue,
    this.pendingAnnouncement = 'Loading',
    this.alignment = Alignment.center,
    this.frame,
    this.persistentContent,
    this.initialFocus,
    this.focusPanelOnOpen = false,
    this.returnFocus = true,
    this.finalFocus,
    this.onOpenChangeComplete,
    this.defaultParts = true,
    this.scrollViewport = false,
    this.placedViewport = false,
    this.keepMounted = false,
    this.observe = true,
  }) : modal = modal ?? !trapFocus;
  final ValueChanged<bool>? onOpenChangeComplete;

  /// Whether the panel shows its own title, description and close button.
  /// A typed dialog renders authored parts instead.
  final bool defaultParts;

  /// Scrolls tall content in a viewport that covers the available window.
  final bool scrollViewport;

  /// Uses the authored viewport in dialog and sheet presentations.
  final bool placedViewport;

  /// Retains the authored content while the dialog is closed.
  final bool keepMounted;

  /// Whether this widget reports the dialog to agents itself.
  final bool observe;

  /// Keep Tab and Shift+Tab inside the dialog while the page remains interactive.
  /// Passing [modal] as true still requests full modal behavior.
  final bool trapFocus;
  final bool modal;
  final PopupPresentation presentation;
  final AlignmentGeometry alignment;
  final Widget Function(BuildContext, Widget)? frame;

  /// An independently mounted control above this dialog and its nested layers.
  /// Use Align or Positioned to place it, leaving the rest of the modal interactive.
  final WidgetBuilder? persistentContent;
  final FocusNode? initialFocus, finalFocus;

  /// Focus the panel itself when no initial focus node is supplied.
  final bool focusPanelOnOpen;

  /// Whether the SDK restores focus after dismissal or removal.
  final bool returnFocus;
  final String title, closeLabel;
  final String? trigger, triggerShortcut;
  final String? description;
  final P? payload;
  final R? closeValue;
  final String pendingAnnouncement;
  final FutureOr<void> Function()? closeAction;
  final DialogController<P, R> controller;
  final Widget Function(P? payload) content;
  @override
  State<SdkDialog<P, R>> createState() => _DialogState<P, R>();
}

class _DialogAlignment extends StatelessWidget {
  const _DialogAlignment({
    required this.alignment,
    required this.child,
    this.scrollViewport = false,
  });
  final AlignmentGeometry alignment;
  final Widget child;
  final bool scrollViewport;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: scrollViewport
        ? LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              hitTestBehavior: HitTestBehavior.deferToChild,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Align(
                  alignment: alignment,
                  heightFactor: 1,
                  child: child,
                ),
              ),
            ),
          )
        : Align(alignment: alignment, child: child),
  );
}

class _ParentDialog extends InheritedWidget {
  const _ParentDialog({
    required this.controller,
    required this.raisePersistent,
    required super.child,
  });
  final void Function(OverlayState) raisePersistent;
  final DialogController<dynamic, dynamic> controller;
  @override
  bool updateShouldNotify(_ParentDialog old) => controller != old.controller;
}

class _DialogState<P, R> extends State<SdkDialog<P, R>> {
  final observation = ValueObservationBinding<bool>();
  final retainedContentKey = GlobalKey();
  bool retainedInLayer = false;
  P? retainedPayload;

  RawDialogRoute<void>? route;
  OverlayEntry? nonmodal;
  static final _nonmodalDialogs = <_DialogState<dynamic, dynamic>>[];
  static KeyEventResult outsideEscape(KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      for (final dialog in _nonmodalDialogs.reversed) {
        if (dialog.c.isOpen &&
            dialog.widget.trapFocus &&
            shortcutLayerActive(dialog.context)) {
          withActivationSource(
            ChangeSource.keyboard,
            () => dialog.c.close(reason: PopupReason.escapeKey),
          );
          return KeyEventResult.handled;
        }
      }
    }
    return KeyEventResult.ignored;
  }

  OverlayEntry? persistent;
  OverlayState? persistentHost;
  void Function(OverlayState)? raiseParent;

  void removePersistent() {
    persistent?.remove();
    persistent?.dispose();
    persistent = null;
    persistentHost = null;
  }

  void raisePersistent(OverlayState host) {
    raiseParent?.call(host);
    if (persistentHost != host || widget.persistentContent == null) {
      removePersistent();
    }
    if (widget.persistentContent == null || !c.isOpen) return;
    final entry = persistent;
    if (entry != null) {
      entry.remove();
      host.insert(entry);
    } else {
      persistentHost = host;
      host.insert(
        persistent = OverlayEntry(
          maintainState: true,
          builder: (context) =>
              widget.persistentContent?.call(context) ??
              const SizedBox.shrink(),
        ),
      );
    }
  }

  FocusNode? opener;
  final primaryKey = GlobalKey<_DialogTrigger>();
  final returnPath = PopupReturnPath();
  final contentFocus = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
  );
  bool sheet = false;
  bool get hasScrollViewport =>
      !c.alert && (widget.placedViewport || widget.scrollViewport && !sheet);
  bool? completedOpen;
  int transition = 0;
  void complete(bool open, int revision) {
    if (!mounted ||
        revision != transition ||
        c.isOpen != open ||
        completedOpen == open) {
      return;
    }
    completedOpen = open;
    widget.onOpenChangeComplete?.call(open);
  }

  double dragOffset = 0;

  DialogController<P, R> get c => widget.controller;
  bool wasOpen = false;
  int? closeOrder;
  int openOrder = 0;
  FocusScopeNode? panelScope;

  /// What has focus in a popup that opened over this one before its owner
  /// closed it.
  FocusNode? focusAbove;
  bool hadFocusOnClose = false;
  void schedule() {
    if (widget.keepMounted && c.isOpen) retainedPayload = c.payload;
    if (wasOpen != c.isOpen) {
      wasOpen = c.isOpen;
      if (wasOpen) {
        PopupFocusOrder.opened();
        openOrder = PopupFocusOrder.current;
        final reason = c.openingReason;
        returnPath.open(
          preferBefore: reason == null || reason == PopupReason.imperative,
          shortcut: reason == PopupReason.shortcut,
        );
        opener = null;
      } else {
        retainInLayer(false);
        focusAbove =
            c.closedByOwner && PopupFocusOrder.heldAbove(openOrder, panelScope)
            ? FocusManager.instance.primaryFocus
            : null;
        hadFocusOnClose =
            focusAbove == null &&
            (widget.modal || c.alert || contentFocus.hasFocus);
        returnPath.close();
        closeOrder = c.closedByOwner ? PopupFocusOrder.current : null;
      }
    }
    if (c.openingTrigger case StatefulElement(
      state: final _DialogTrigger trigger,
    )) {
      opener = trigger.focus;
      returnPath.remember(opener);
    } else if (c.openingTrigger case final FocusNode node) {
      // An authored trigger part.
      opener = node;
      returnPath.remember(opener);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) sync();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  int? visibleSession;

  Widget content(P? payload) {
    final child = _ParentDialog(
      controller: c,
      raisePersistent: raisePersistent,
      child: widget.content(payload),
    );
    return widget.keepMounted
        ? KeyedSubtree(key: retainedContentKey, child: child)
        : child;
  }

  void retainInLayer(bool visible) {
    if (!widget.keepMounted || retainedInLayer == visible) return;
    setState(() => retainedInLayer = visible);
  }

  Widget Function(BuildContext) createPanel(int session) {
    Widget? lastFrame;
    final focusPanel =
        widget.initialFocus == null &&
        (widget.focusPanelOnOpen ||
            c.openingReason == PopupReason.triggerPress &&
                c.openingSource == ChangeSource.touch);
    var focusFirst = !c.alert && !focusPanel && widget.initialFocus == null;
    final order = PopupFocusOrder.current;
    return (BuildContext context) => ControllerView(
      controller: c,
      builder: () {
        if (!c.isOpen || c.sessionNumber != session) {
          if (widget.keepMounted) return const SizedBox.shrink();
          return ExcludeFocus(
            child: ExcludeSemantics(
              child: IgnorePointer(child: lastFrame ?? const SizedBox.shrink()),
            ),
          );
        }
        final scope = widget.modal || c.alert
            ? FocusScope.of(context)
            : contentFocus;
        returnPath.bind(scope);
        panelScope = scope;
        PopupFocusOrder.mark(scope, openOrder);
        if (focusFirst) {
          focusFirst = false;
          // Descendant autofocus requests are registered as the panel mounts.
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => scheduleMicrotask(() {
              if (!mounted ||
                  !c.isOpen ||
                  c.sessionNumber != session ||
                  PopupFocusOrder.current != order ||
                  scope.context?.mounted != true) {
                return;
              }
              FocusManager.instance.applyFocusChangesIfNeeded();
              if (scope.hasFocus && !scope.hasPrimaryFocus) return;
              FocusTraversalGroup.maybeOfNode(scope)
                  ?.findFirstFocus(scope, ignoreCurrentFocus: true)
                  ?.requestFocus();
            }),
          );
        }
        final panel = Semantics(
          role: c.alert ? SemanticsRole.alertDialog : SemanticsRole.dialog,
          scopesRoute: widget.modal || c.alert,
          namesRoute: widget.modal || c.alert,
          label: widget.title,
          explicitChildNodes: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (sheet)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: (_) => dragOffset = 0,
                  onVerticalDragUpdate: (e) => dragOffset += e.delta.dy,
                  onVerticalDragEnd: (e) {
                    if (dismissSheetDrag(
                      dragOffset,
                      context.size?.height ?? 200,
                      velocity: e.primaryVelocity ?? 0,
                    )) {
                      c.close(reason: PopupReason.swipe);
                    }
                  },
                  child: const SizedBox(height: 20, width: double.infinity),
                ),
              if (widget.defaultParts) Text(widget.title),
              if (widget.description case final text? when widget.defaultParts)
                Text(text),
              if (c.isOpen) content(c.payload),
              if (widget.defaultParts)
                SdkActionControl(
                  autofocus:
                      c.alert && widget.initialFocus == null && !focusPanel,
                  button: true,
                  focusableWhenDisabled: true,
                  activate: c.pendingAction != null
                      ? null
                      : () => c.pressClose(
                          value: widget.closeValue,
                          action: widget.closeAction,
                        ),
                  child: Text(widget.closeLabel),
                ),
              if (c.announcePending)
                Semantics(
                  liveRegion: true,
                  child: Text(widget.pendingAnnouncement),
                ),
            ],
          ),
        );
        final framed = widget.frame?.call(context, panel) ?? panel;
        return lastFrame = focusPanel
            ? Focus(
                autofocus: true,
                skipTraversal: true,
                includeSemantics: false,
                child: framed,
              )
            : framed;
      },
    );
  }

  void sync() {
    if (c.isOpen && visibleSession != c.sessionNumber) removeRoute();
    if (!c.isOpen) {
      removePersistent();
      retainInLayer(false);
      final old = route;
      if (old != null || nonmodal != null) {
        final revision = ++transition;
        completedOpen = null;
        final order = closeOrder;
        final wasCurrent = old?.isCurrent == true;
        final button = opener;
        final openingOrder = PopupFocusOrder.current;
        final hadFocus = hadFocusOnClose;
        final covering = focusAbove;
        focusAbove = null;
        bool canRestore() =>
            hadFocus && (order == null || order == PopupFocusOrder.current);
        void restore() {
          if (!mounted || !widget.returnFocus || !canRestore()) return;
          if (revision != transition ||
              c.isOpen ||
              openingOrder != PopupFocusOrder.current) {
            return;
          }
          if (wasCurrent) {
            returnPopupFocus(
              [widget.finalFocus],
              path: returnPath,
              fallback: button,
            );
          } else {
            returnPopupFocus([widget.finalFocus]);
          }
        }

        if (wasCurrent) {
          route = null;
          old!.navigator?.pop();
          old.completed.then((_) => complete(false, revision));
        } else {
          removeRoute(restoreFocus: canRestore());
          complete(false, revision);
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          restore();
          // The page route takes focus as the closed one leaves.
          if (covering?.context?.mounted == true &&
              openingOrder == PopupFocusOrder.current) {
            covering!.requestFocus();
          }
        });
      }
      return;
    }
    if (route != null && !widget.modal && !c.alert ||
        nonmodal != null && (widget.modal || c.alert)) {
      removeRoute();
    }
    PopupTabFlow.bind(
      c,
      contentFocus,
      open: !widget.modal && !widget.trapFocus && !c.alert,
    );
    contentFocus.traversalEdgeBehavior = widget.trapFocus
        ? TraversalEdgeBehavior.closedLoop
        : TraversalEdgeBehavior.parentScope;
    if (route != null || nonmodal != null) return;
    final revision = ++transition;
    visibleSession = c.sessionNumber;
    retainInLayer(true);
    final requestedFocus = widget.initialFocus;
    if (requestedFocus != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            revision == transition &&
            c.isOpen &&
            requestedFocus.context?.mounted == true) {
          requestedFocus.requestFocus();
        }
      });
    }
    returnPath.remember(opener ?? primaryKey.currentState?.focus);
    final panel = createPanel(c.sessionNumber);
    completedOpen = null;
    sheet = popupPresentsAsSheet(context, widget.presentation);
    if (!widget.modal && !c.alert) {
      opener ??= FocusManager.instance.primaryFocus;
      if (_nonmodalDialogs.isEmpty) {
        FocusManager.instance.addLateKeyEventHandler(outsideEscape);
      }
      _nonmodalDialogs.add(this);
      final hostRoute = PopupBackScope.routeOf(context);
      final entry = nonmodal = OverlayEntry(
        builder: (context) => PopupBackScope(
          route: hostRoute,
          onBack: () => c.close(reason: PopupReason.back),
          child: _DialogAlignment(
            alignment: sheet ? Alignment.bottomCenter : widget.alignment,
            scrollViewport: hasScrollViewport,
            child: TapRegion(
              groupId: c,
              onTapOutside: (event) {
                if (_nonmodalDialogs.lastOrNull == this &&
                    ModalRoute.of(this.context)?.isCurrent != false &&
                    c.outsideCloses(modal: widget.trapFocus)) {
                  withActivationSource(
                    activationSource(event.kind),
                    () => c.close(reason: PopupReason.outsidePress),
                  );
                }
              },
              child: FocusScope(
                node: contentFocus,
                onKeyEvent: (_, event) {
                  if (c.isOpen && PopupTabFlow.leave(c, event, opener)) {
                    return KeyEventResult.handled;
                  }
                  if (event is KeyDownEvent &&
                      event.logicalKey == LogicalKeyboardKey.escape) {
                    withActivationSource(
                      ChangeSource.keyboard,
                      () => c.close(reason: PopupReason.escapeKey),
                    );
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                child: panel(context),
              ),
            ),
          ),
        ),
      );
      final overlay = Overlay.of(context);
      overlay.insert(entry);
      raisePersistent(overlay);
      PersistentOverlay.raise(overlay);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => complete(true, revision),
      );
      return;
    }
    final host = Navigator.of(context);
    final dialog = RawDialogRoute<void>(
      barrierDismissible: false,
      requestFocus: true,
      traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
      pageBuilder: (context, _, __) => PopupBackScope(
        onBack: () => c.close(reason: PopupReason.back),
        child: Focus(
          skipTraversal: true,
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent &&
                event.logicalKey == LogicalKeyboardKey.escape) {
              withActivationSource(
                ChangeSource.keyboard,
                () => c.close(reason: PopupReason.escapeKey),
              );
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  excludeFromSemantics: true,
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (event) => withActivationSource(
                    activationSource(event.kind),
                    () => c.close(reason: PopupReason.outsidePress),
                  ),
                ),
              ),
              _DialogAlignment(
                alignment: sheet ? Alignment.bottomCenter : widget.alignment,
                scrollViewport: hasScrollViewport,
                child: SafeArea(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    excludeFromSemantics: true,
                    child: panel(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    route = dialog;
    host.push(dialog).then((_) {
      if (identical(route, dialog)) {
        route = null;
        c.unmount();
      }
    });
    raisePersistent(host.overlay!);
    PersistentOverlay.raise(host.overlay!);
    final animation = dialog.animation;
    if (animation != null) {
      void status(AnimationStatus value) {
        if (value == AnimationStatus.completed ||
            value == AnimationStatus.dismissed) {
          animation.removeStatusListener(status);
          if (value == AnimationStatus.completed) complete(true, revision);
        }
      }

      animation.addStatusListener(status);
      status(animation.status);
    }
  }

  void removeEntry({bool restoreFocus = true}) {
    final entry = nonmodal;
    if (entry == null) return;
    nonmodal = null;
    PopupTabFlow.bind(c, contentFocus, open: false);
    _nonmodalDialogs.remove(this);
    if (_nonmodalDialogs.isEmpty) {
      FocusManager.instance.removeLateKeyEventHandler(outsideEscape);
    }
    final restore = contentFocus.hasFocus;
    entry.remove();
    entry.dispose();
    if (widget.returnFocus && restoreFocus && restore) {
      returnPopupFocus(
        [widget.finalFocus],
        path: returnPath,
        fallback: opener,
        exclude: contentFocus,
      );
    }
    opener = null;
  }

  void removeRoute({bool restoreFocus = true}) {
    removePersistent();
    removeEntry(restoreFocus: restoreFocus);
    final old = route;
    route = null;
    if (old != null && old.isActive) old.navigator?.removeRoute(old);
  }

  DialogController<dynamic, dynamic>? parent;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = context.dependOnInheritedWidgetOfExactType<_ParentDialog>();
    parent = scope?.controller;
    raiseParent = scope?.raisePersistent;
    c.bindParent(parent);
  }

  @override
  void initState() {
    super.initState();
    c.syncTriggerPresentation(modal: widget.modal);
    c.addListener(schedule);
    if (c.isOpen) schedule();
  }

  @override
  void didUpdateWidget(SdkDialog<P, R> old) {
    super.didUpdateWidget(old);
    c.syncTriggerPresentation(modal: widget.modal);
    if ((old.modal != widget.modal || old.trapFocus != widget.trapFocus) &&
        c.isOpen) {
      schedule();
    }
    if (old.keepMounted != widget.keepMounted) {
      retainedInLayer =
          widget.keepMounted && (route != null || nonmodal != null);
      nonmodal?.markNeedsBuild();
    }
    if (old.persistentContent != widget.persistentContent && c.isOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !c.isOpen) return;
        if (widget.persistentContent == null) {
          removePersistent();
        } else if (persistent != null) {
          persistent!.markNeedsBuild();
        } else {
          raisePersistent(Overlay.of(context));
        }
      });
    }
    if (old.controller != c) {
      PopupTabFlow.bind(old.controller, contentFocus, open: false);
      old.controller.removeListener(schedule);
      old.controller.unmount();
      c.bindParent(parent);
      removeRoute();
      c.addListener(schedule);
      schedule();
    }
  }

  @override
  void dispose() {
    if (c.isOpen && widget.returnFocus) {
      returnPath.restoreOnUnmount(widget.finalFocus);
    }
    returnPath.close();
    observation.dispose();
    c.removeListener(schedule);
    c.unmount();
    removePersistent();
    removeEntry(restoreFocus: false);
    contentFocus.dispose();
    final old = route;
    route = null;
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (old.isActive) old.navigator?.removeRoute(old);
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.observe) {
      c.bindObservation(
        observation,
        SdkObservationScope.of(context, placement: observation),
        label: widget.title,
        resolveRow: () => SdkObservationRow.popupName(
          context,
          triggers: c.mountedTriggers.whereType<BuildContext>(),
          active: c.openingTrigger,
        ),
        payload: widget.payload,
        disabled: () => SdkFieldSet.disabledOf(context),
        triggerInReach: () =>
            !widget.modal &&
            !c.alert &&
            c.mountedTriggers.isNotEmpty &&
            !c.triggersDisabled,
      );
    }
    final trigger = widget.trigger == null
        ? const SizedBox.shrink()
        : SdkDialogTrigger(
            key: primaryKey,
            label: widget.trigger!,
            controller: c,
            payload: widget.payload,
            shortcut: widget.triggerShortcut,
          );
    if (!widget.keepMounted || retainedInLayer) return trigger;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        trigger,
        Positioned.fill(
          child: Offstage(
            child: TickerMode(
              enabled: false,
              child: ExcludeFocus(
                child: OverflowBox(
                  maxWidth: MediaQuery.sizeOf(context).width,
                  maxHeight: MediaQuery.sizeOf(context).height,
                  child: content(retainedPayload),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The button that opens an [SdkDialog] and gets focus back when it closes.
class SdkDialogTrigger<P, R> extends StatefulWidget {
  const SdkDialogTrigger({
    super.key,
    required this.controller,
    required this.label,
    this.shortcut,
    this.payload,
    this.disabled = false,
    this.focusableWhenDisabled = false,
  });
  final DialogController<P, R> controller;
  final String label;
  final String? shortcut;
  final P? payload;
  final bool disabled, focusableWhenDisabled;
  @override
  State<SdkDialogTrigger<P, R>> createState() => _DialogTrigger<P, R>();
}

class _DialogTrigger<P, R> extends State<SdkDialogTrigger<P, R>> {
  void Function()? unregister;
  late void Function() detachTrigger;
  final focus = FocusNode();
  void attachTrigger() => detachTrigger = widget.controller.registerTrigger(
    context,
    enabled: () =>
        mounted && !widget.disabled && !SdkFieldSet.disabledOf(context),
  );
  void bind() {
    unregister?.call();
    if (widget.shortcut == null) return;
    unregister = registerTriggerShortcut((event) {
      if (event is! KeyDownEvent ||
          widget.disabled ||
          !shortcutLayerActive(context)) {
        return false;
      }
      final press = shortcutPress(event);
      if (press.inInput && !press.meta && !press.control && !press.alt ||
          !matchesShortcut(press, widget.shortcut!, apple: appleShortcuts)) {
        return false;
      }
      withActivationSource(
        ChangeSource.keyboard,
        () => widget.controller.pressFrom(
          context,
          payload: widget.payload,
          shortcut: true,
        ),
      );
      return true;
    });
  }

  @override
  void initState() {
    super.initState();
    attachTrigger();
    bind();
  }

  @override
  void didUpdateWidget(SdkDialogTrigger<P, R> old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      detachTrigger();
      attachTrigger();
    }
    if (old.shortcut != widget.shortcut) bind();
  }

  @override
  void dispose() {
    detachTrigger();
    unregister?.call();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ControllerView(
    controller: widget.controller,
    builder: () => TapRegion(
      groupId: widget.controller,
      child: Focus(
        canRequestFocus: false,
        includeSemantics: false,
        onKeyEvent: (_, event) =>
            widget.controller.isOpen &&
                PopupTabFlow.enter(widget.controller, event)
            ? KeyEventResult.handled
            : KeyEventResult.ignored,
        child: SdkActionControl(
          button: true,
          focusNode: focus,
          expanded: widget.controller.triggerState(context).expanded,
          focusableWhenDisabled: widget.focusableWhenDisabled,
          activate: widget.disabled
              ? null
              : () {
                  focus.requestFocus();
                  widget.controller.pressFrom(context, payload: widget.payload);
                },
          child: Text(widget.label),
        ),
      ),
    ),
  );
}

/// Mount once inside the app's view to answer queued confirmation requests.
class SdkConfirmHost extends StatefulWidget {
  const SdkConfirmHost({
    super.key,
    required this.child,
    this.queue,
    this.frame,
  });
  final Widget Function(BuildContext, Widget)? frame;
  final Widget child;
  final ConfirmQueue<ConfirmOptions>? queue;

  @override
  State<SdkConfirmHost> createState() => _ConfirmHost();
}

class _ConfirmScope extends InheritedWidget {
  const _ConfirmScope(this.queue, {required super.child});
  final ConfirmQueue<ConfirmOptions> queue;
  @override
  bool updateShouldNotify(_ConfirmScope old) => queue != old.queue;
}

Future<bool> sdkConfirm(
  BuildContext context,
  ConfirmOptions options, {
  PopupOpenSignal? signal,
}) {
  final scope = context.dependOnInheritedWidgetOfExactType<_ConfirmScope>();
  if (scope == null) {
    throw StateError('Mount SdkConfirmHost above the requesting control.');
  }
  return scope.queue(options, signal);
}

class _ConfirmHost extends State<SdkConfirmHost> {
  final _localQueue = ConfirmQueue<ConfirmOptions>();
  ConfirmQueue<ConfirmOptions> get queue => widget.queue ?? _localQueue;
  @override
  Widget build(BuildContext context) {
    final controller = queue.controller;
    final dialog = ControllerView(
      controller: controller,
      builder: () {
        final options = controller.payload;
        return SdkDialog<ConfirmOptions, String>(
          controller: controller,
          // Only a person answers it, and only the queue opens it.
          observe: false,
          frame: widget.frame,
          title: options?.title ?? '',
          description: options?.description,
          closeLabel: options?.cancelLabel ?? 'Cancel',
          content: (question) => question == null
              ? const SizedBox.shrink()
              : SdkActionControl(
                  button: true,
                  activate: () => controller.close(
                    value: 'confirm',
                    reason: PopupReason.closePress,
                  ),
                  child: Text(question.confirmLabel),
                ),
        );
      },
    );
    return _ConfirmScope(
      queue,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned(width: 0, height: 0, child: dialog),
        ],
      ),
    );
  }
}
