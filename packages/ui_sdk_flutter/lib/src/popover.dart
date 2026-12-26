import 'popup_back.dart';
import 'control.dart';

import 'field.dart' show SdkFieldSet;
import 'primitive.dart' show SdkObservationScope, SdkObservationRow;
import 'popup_layout.dart';
import 'shortcuts.dart';

import 'package:flutter/gestures.dart';

import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Content in a popup anchored to a trigger.
class SdkPopover<P, R> extends StatefulWidget {
  const SdkPopover({
    super.key,
    required this.controller,
    required this.trigger,
    this.triggerShortcut,
    this.showShortcut = false,
    required this.label,
    this.title,
    this.description,
    this.closeLabel = 'Close',
    this.showClose = false,
    required this.content,
    this.payload,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.center,
    this.gap = 4,
    this.alignOffset = 0,
    this.arrowPadding = 6,
    this.arrow,
    this.anchorKey,
    this.padding = 4,
    bool? modal,
    this.presentation = PopupPresentation.popover,
    this.trapFocus = false,
    this.disabled = false,
    this.focusableWhenDisabled = false,
    this.initialFocus = PopoverFocus.auto,
    this.initialFocusNode,
    this.finalFocusNode,
    this.returnFocus = true,
    this.onOpenChangeComplete,
    this.transitionDuration = Duration.zero,
    this.authored = false,
  }) : modalOverride = modal;

  /// Whether a typed popup renders the triggers and reports to agents, so
  /// this widget renders only the content.
  final bool authored;
  final PopoverController<P, R> controller;
  final String? triggerShortcut;
  final bool showShortcut;
  final P? payload;
  final String trigger, label;
  final String? title, description;
  final String closeLabel;
  final bool showClose;
  final Widget Function(P?) content;
  final PopupSide side;
  final PopupAlign align;
  final GlobalKey? anchorKey;
  final double gap, alignOffset, padding, arrowPadding;
  final Widget? arrow;
  final bool? modalOverride;
  bool get modal => modalOverride ?? false;
  final void Function(bool)? onOpenChangeComplete;
  final Duration transitionDuration;
  final PopupPresentation presentation;
  final bool trapFocus, disabled, focusableWhenDisabled, returnFocus;
  final PopoverFocus initialFocus;
  final FocusNode? initialFocusNode, finalFocusNode;
  String? get _shortcut => triggerShortcut;
  bool get _isTooltip => false;
  String? get _href => null;

  bool get _namesTrigger => false;
  void Function()? get _activation => null;
  @override
  State<SdkPopover<P, R>> createState() => _PopoverState<P, R>();
}

/// A short description shown when its trigger is hovered or focused.
class SdkTooltip<P> extends SdkPopover<P, String> {
  SdkTooltip({
    super.key,
    required TooltipController<P> controller,
    required super.trigger,
    required this.message,
    this.onActivate,
    this.namesTrigger = false,
    this.shortcut,
    super.showShortcut,
    super.disabled,
    Widget Function(P?)? messageBuilder,
    super.payload,
    super.side = PopupSide.top,
    super.align,
    super.gap,
    super.alignOffset,
    super.arrow,
    super.arrowPadding,
    super.anchorKey,
    super.padding,
    super.onOpenChangeComplete,
    super.transitionDuration,
    super.authored,
  }) : super(
         controller: controller,
         label: message,
         content: messageBuilder ?? ((_) => Text(message)),
         initialFocus: PopoverFocus.none,
         returnFocus: false,
       );
  final String message;
  final bool namesTrigger;
  final String? shortcut;
  final void Function()? onActivate;
  @override
  bool get _isTooltip => true;
  @override
  String? get _shortcut =>
      shortcut ?? (controller as TooltipController<P>).shortcutHint;
  @override
  bool get _namesTrigger => namesTrigger;

  @override
  void Function()? get _activation => onActivate;
}

/// A preview card shown when a link is hovered or focused.
class SdkHoverCard<P> extends SdkPopover<P, String> {
  const SdkHoverCard({
    super.key,
    required HoverCardController<P> controller,
    required super.trigger,
    required this.href,
    this.onNavigate,
    required super.content,
    super.payload,
    super.side,
    super.align,
    super.gap,
    super.alignOffset,
    super.arrow,
    super.arrowPadding,
    super.anchorKey,
    super.padding,
    super.disabled,
    super.onOpenChangeComplete,
    super.transitionDuration,
    super.authored,
  }) : super(
         controller: controller,
         label: '',
         initialFocus: PopoverFocus.none,
         returnFocus: false,
       );
  final String href;
  final void Function(String href)? onNavigate;
  @override
  void Function()? get _activation =>
      () => onNavigate?.call(href);
  @override
  String get _href => href;
}

final _hoverPeers = PopupHoverPeers<BuildContext>();

class _PopoverState<P, R> extends State<SdkPopover<P, R>>
    with SingleTickerProviderStateMixin {
  late void Function() detachTrigger;
  final observation = ValueObservationBinding<bool>();

  late final animation = AnimationController(vsync: this);
  int revision = 0;
  Object? exitAnchor;
  final returnPath = PopupReturnPath();
  void animate(bool open) {
    final version = ++revision;
    animation.duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : widget.transitionDuration;
    final motion = open ? animation.forward() : animation.reverse();
    motion.whenCompleteOrCancel(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || version != revision || open != c.isOpen) return;
        if (!open) portal.hide();
        widget.onOpenChangeComplete?.call(open);
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    });
  }

  PopoverController<P, R> get c => widget.controller;
  final portal = OverlayPortalController(),
      button = FocusNode(),
      content = FocusScopeNode();
  bool shown = false, pointerFocus = false;
  bool triggerFocused = false, sheet = false;
  double dragOffset = 0;
  bool get modal => widget.modalOverride ?? sheet;

  bool containsAnchorOrFocus(BuildContext? next) {
    if (content.hasFocus) return true;
    final panel = panelKey.currentContext;
    if (panel == null || next == null) return false;
    if (identical(next, panel)) return true;
    bool inside = false;
    next.visitAncestorElements((element) {
      inside = identical(element, panel);
      return !inside;
    });
    return inside;
  }

  bool opening = false;

  /// Whether content with autofocus, or a popup nested in this one, took
  /// focus while it opened.
  bool focusTaken(PopoverFocus focus, int order) {
    // Focus still on its way into the popover isn't focus leaving it.
    opening = true;
    try {
      FocusManager.instance.applyFocusChangesIfNeeded();
    } finally {
      opening = false;
    }
    return PopupFocusOrder.heldAbove(order, null) ||
        focus == PopoverFocus.auto &&
            content.hasFocus &&
            !content.hasPrimaryFocus;
  }

  void update() {
    if (!widget._isTooltip && c.openOnHover) {
      final anchor = c.activeTrigger;
      _hoverPeers.update(
        c,
        anchor: anchor is PopupTriggerAnchor
            ? anchor.context()
            : anchorKey.currentContext,
        containsAnchorOrFocus: containsAnchorOrFocus,
      );
    }

    if (!c.isOpen) stopBridge();
    if (!mounted) return;
    if (c.isOpen) {
      final active = c.activeTrigger;
      if (!shown) {
        final reason = c.openingReason;
        returnPath.open(
          preferBefore: reason == null || reason == PopupReason.imperative,
          shortcut: reason == PopupReason.shortcut,
        );
        returnPath.bind(content);
      }
      returnPath.remember(
        active is PopupTriggerAnchor ? active.focus() ?? button : button,
      );
    }
    if (shown != c.isOpen) {
      shown = c.isOpen;
      if (shown) {
        PopupFocusOrder.opened();
        final order = PopupFocusOrder.current;
        PopupFocusOrder.mark(content, order);
        sheet = popupPresentsAsSheet(context, widget.presentation);
        dragOffset = 0;
        portal.show();
        animate(true);
        final controller = c, session = c.sessionNumber;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              !shown ||
              c != controller ||
              c.sessionNumber != session) {
            return;
          }
          final target = widget.initialFocusNode;
          final focus = c.resolveInitialFocus(
            widget.initialFocus,
            hasTarget: target != null,
          );
          if (focus == PopoverFocus.auto && target != null) {
            target.requestFocus();
          } else if (focus != PopoverFocus.none && !focusTaken(focus, order)) {
            content.requestScopeFocus();
            if (focus == PopoverFocus.auto) content.nextFocus();
          }
        });
      } else {
        final hadFocus = content.hasFocus;
        returnPath.close();
        exitAnchor = c.activeTrigger;
        animate(false);
        void restore() {
          if (widget.returnFocus && hadFocus) {
            returnPopupFocus(
              [widget.finalFocusNode],
              path: returnPath,
              exclude: content,
              fallback: button,
            );
          }
        }

        if (c.closedByOwner) {
          final order = PopupFocusOrder.current, version = revision, owner = c;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                owner == c &&
                revision == version &&
                !c.isOpen &&
                order == PopupFocusOrder.current) {
              restore();
            }
          });
        } else {
          restore();
        }
      }
    }
    setState(() {});
  }

  void Function()? unregisterShortcut;
  void bindShortcut() {
    unregisterShortcut?.call();
    unregisterShortcut = widget.triggerShortcut == null
        ? null
        : registerTriggerShortcut(triggerKey);
  }

  bool triggerKey(KeyEvent e) {
    final keys = widget.triggerShortcut;
    if (keys == null ||
        widget.disabled ||
        e is! KeyDownEvent ||
        !shortcutLayerActive(context)) {
      return false;
    }
    final press = shortcutPress(e);
    if (press.inInput && !press.meta && !press.control && !press.alt ||
        !matchesShortcut(press, keys, apple: appleShortcuts)) {
      return false;
    }
    withActivationSource(
      ChangeSource.keyboard,
      () => c.pressFrom(anchorKey, payload: widget.payload, shortcut: true),
    );
    return true;
  }

  void focusChanged() {
    if (c case final HoverPopupController<P> preview) {
      if (button.hasFocus != triggerFocused) {
        triggerFocused = button.hasFocus;
        if (triggerFocused && !pointerFocus) {
          preview.focusFrom(anchorKey, payload: widget.payload);
        }
        if (!triggerFocused &&
            !content.hasFocus &&
            c.activeTrigger == anchorKey) {
          preview.blur();
        }
      }
      if (content.hasFocus) preview.focusContent();
    }
    if (!shown || opening) return;
    if (!content.hasFocus &&
        !button.hasFocus &&
        !(c.activeTrigger is PopupTriggerAnchor &&
            (c.activeTrigger as PopupTriggerAnchor).focus()?.hasFocus ==
                true)) {
      if (modal || widget.trapFocus) {
        content.requestFocus();
      } else {
        c.close(reason: PopupReason.focusOut);
      }
    }
  }

  // The parts of a typed popup are its triggers, not this widget.
  void attachTrigger() => detachTrigger = widget.authored
      ? () {}
      : c.registerTrigger(
          anchorKey,
          enabled: () =>
              mounted && !widget.disabled && !SdkFieldSet.disabledOf(context),
        );

  @override
  void initState() {
    super.initState();
    attachTrigger();
    if (c case final TooltipController<P> tip) tip.joinGroup();
    c.addListener(update);
    bindShortcut();
    FocusManager.instance.addListener(focusChanged);
    if (c.isOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) update();
      });
    }
  }

  @override
  void didUpdateWidget(SdkPopover<P, R> old) {
    super.didUpdateWidget(old);
    if (old.triggerShortcut != widget.triggerShortcut) bindShortcut();
    if (old.controller != c) {
      returnPath.close();
      detachTrigger();
      attachTrigger();
      stopBridge();
      PopupTabFlow.bind(old.controller, content, open: false);
      old.controller.removeListener(update);
      _hoverPeers.remove(old.controller);
      old.controller.unmount();
      if (c case final TooltipController<P> tip) tip.joinGroup();
      c.addListener(update);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) update();
      });
    }
  }

  final bridge = PopupHoverBridge();
  final anchorKey = GlobalKey(), panelKey = GlobalKey();
  BuildContext? Function()? bridgeTarget;
  static Rect? globalRect(BuildContext? context) {
    final box = context?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
  }

  void crossing(PointerEvent event) {
    if (event is! PointerHoverEvent) return;
    final rect = globalRect(bridgeTarget?.call());
    if (rect == null) {
      leaveBridge();
      return;
    }
    if (!bridge.move(
      (x: event.position.dx, y: event.position.dy),
      (x: rect.left, y: rect.top, width: rect.width, height: rect.height),
      horizontal:
          widget.side == PopupSide.left || widget.side == PopupSide.right,
      onRest: leaveBridge,
    )) {
      leaveBridge();
    }
  }

  void stopBridge() {
    bridge.stop();
    if (bridgeTarget != null) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(crossing);
    }
    bridgeTarget = null;
  }

  void leaveBridge() {
    stopBridge();
    c.leave();
  }

  void startBridge(
    PointerExitEvent event,
    BuildContext? Function() target,
    BuildContext? left,
  ) {
    stopBridge();
    if (!c.isOpen || !c.openOnHover) {
      c.leave();
      return;
    }
    bridgeTarget = target;
    // The box the pointer left lets it cross by any edge toward the other.
    final from = globalRect(left);
    bridge.start(
      (x: event.position.dx, y: event.position.dy),
      leaveBridge,
      from == null
          ? null
          : (x: from.left, y: from.top, width: from.width, height: from.height),
    );
    GestureBinding.instance.pointerRouter.addGlobalRoute(crossing);
  }

  @override
  void dispose() {
    if (c.isOpen && widget.returnFocus) {
      returnPath.restoreOnUnmount(widget.finalFocusNode);
    }
    returnPath.close();
    detachTrigger();
    observation.dispose();
    revision++;
    animation.dispose();
    stopBridge();
    unregisterShortcut?.call();
    FocusManager.instance.removeListener(focusChanged);
    c.removeListener(update);
    _hoverPeers.remove(c);
    c.unmount();
    PopupTabFlow.bind(c, content, open: false);
    content.dispose();
    button.dispose();
    super.dispose();
  }

  KeyEventResult escape(FocusNode _, KeyEvent event) {
    if (c.isOpen &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      withActivationSource(
        ChangeSource.keyboard,
        () => c.close(reason: PopupReason.escapeKey),
      );
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void press() {
    if (!widget.disabled) {
      button.requestFocus();
      c.pressFrom(anchorKey, payload: widget.payload);
      widget._activation?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.authored) {
      c.bindObservation(
        observation,
        SdkObservationScope.of(context, placement: observation),
        label: widget.label,
        payload: widget.payload,
        resolveRow: () {
          final active = c.isOpen ? c.activeTrigger : null;
          final key = active is _ExternalAnchor ? active.key : active;
          return SdkObservationRow.popupName(
            context,
            triggers: c.mountedTriggers
                .whereType<GlobalKey>()
                .map((key) => key.currentContext)
                .nonNulls,
            active: key is GlobalKey ? key.currentContext : null,
          );
        },
        disabled: () => widget.disabled || SdkFieldSet.disabledOf(context),
        triggerInReach: () =>
            !modal && c.mountedTriggers.isNotEmpty && !c.triggersDisabled,
      );
    }
    final w = widget;
    Widget panelContent() {
      final child = w.content(c.payload);
      if (w.title == null && w.description == null && !w.showClose) {
        return child;
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (w.title case final title?)
            Semantics(header: true, child: Text(title)),
          if (w.description case final description?) Text(description),
          child,
          if (w.showClose)
            SdkActionControl(
              button: true,
              activate: () => c.close(reason: PopupReason.closePress),
              child: Text(w.closeLabel),
            ),
        ],
      );
    }

    PopupTabFlow.bind(
      c,
      content,
      open: c.isOpen && !modal && !w.trapFocus && !w._isTooltip,
    );
    content.traversalEdgeBehavior = modal || w.trapFocus
        ? TraversalEdgeBehavior.closedLoop
        : TraversalEdgeBehavior.parentScope;
    return PopupBackScope(
      open: c.isOpen,
      onBack: () => c.close(reason: PopupReason.back),
      child: OverlayPortal.overlayChildLayoutBuilder(
        controller: portal,
        overlayChildBuilder: (context, info) {
          final active = c.isOpen ? c.activeTrigger : exitAnchor;
          final box = popupAnchorBox(
            w.anchorKey?.currentContext ??
                (active is PopupTriggerAnchor ? active.context() : null),
          );
          final bounds = c.anchor;
          final Rect anchor;
          if (bounds != null) {
            anchor = Rect.fromLTWH(
              bounds.x,
              bounds.y,
              bounds.width,
              bounds.height,
            );
          } else if (box != null) {
            anchor = MatrixUtils.transformRect(
              box.getTransformTo(
                Overlay.of(context).context.findRenderObject(),
              ),
              Offset.zero & box.size,
            );
          } else {
            anchor = MatrixUtils.transformRect(
              info.childPaintTransform,
              Offset.zero & info.childSize,
            );
          }
          final overlay = Stack(
            children: [
              if (modal)
                ModalBarrier(
                  dismissible: true,
                  onDismiss: () => c.close(reason: PopupReason.outsidePress),
                ),
              Positioned.fill(
                child: PopupSurfaceLayout(
                  arrow: sheet ? null : w.arrow,
                  arrowPadding: w.arrowPadding,
                  layout: PopupLayoutDelegate(
                    anchor,
                    w.side,
                    w.align,
                    w.gap,
                    w.alignOffset,
                    w.padding,
                    Directionality.of(context) == TextDirection.rtl,
                    sheet,
                  ),
                  child: TapRegion(
                    groupId: c,
                    onTapOutside: modal
                        ? null
                        : (event) => withActivationSource(
                            activationSource(event.kind),
                            () => c.close(reason: PopupReason.outsidePress),
                          ),
                    child: MouseRegion(
                      key: panelKey,
                      onEnter: (_) {
                        stopBridge();
                        c.enterContent();
                      },
                      onExit: (e) => startBridge(
                        e,
                        c.activeTrigger is PopupTriggerAnchor
                            ? (c.activeTrigger as PopupTriggerAnchor).context
                            : () => anchorKey.currentContext,
                        panelKey.currentContext,
                      ),
                      child: FocusScope(
                        node: content,
                        onKeyEvent: (node, event) {
                          final anchor = c.activeTrigger;
                          if (c.isOpen &&
                              PopupTabFlow.leave(
                                c,
                                event,
                                anchor is PopupTriggerAnchor
                                    ? anchor.focus() ?? button
                                    : button,
                              )) {
                            return KeyEventResult.handled;
                          }
                          return escape(node, event);
                        },
                        child: Semantics(
                          container: true,
                          role: w._isTooltip || w._href != null
                              ? null
                              : SemanticsRole.dialog,
                          label: w._isTooltip ? null : w.label,
                          liveRegion:
                              w._isTooltip &&
                              c is TooltipController &&
                              (c as TooltipController).pressedOpen,
                          explicitChildNodes: true,
                          child: sheet
                              ? Transform.translate(
                                  offset: Offset(0, dragOffset),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Semantics(
                                        button: true,
                                        label: 'Dismiss',
                                        onTap: () => c.close(
                                          reason: PopupReason.closePress,
                                        ),
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          excludeFromSemantics: true,
                                          onTap: () => c.close(
                                            reason: PopupReason.closePress,
                                          ),
                                          onVerticalDragUpdate: (e) => setState(
                                            () => dragOffset =
                                                (dragOffset + e.delta.dy).clamp(
                                                  0,
                                                  double.infinity,
                                                ),
                                          ),
                                          onVerticalDragCancel: () =>
                                              setState(() => dragOffset = 0),
                                          onVerticalDragEnd: (e) {
                                            final h =
                                                panelKey
                                                    .currentContext
                                                    ?.size
                                                    ?.height ??
                                                0;
                                            if (dismissSheetDrag(
                                              dragOffset,
                                              h,
                                              velocity: e.primaryVelocity ?? 0,
                                            )) {
                                              c.close(
                                                reason: PopupReason.swipe,
                                              );
                                            }
                                            setState(() => dragOffset = 0);
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.all(8),
                                            child: Text(w.closeLabel),
                                          ),
                                        ),
                                      ),
                                      Flexible(
                                        child: SingleChildScrollView(
                                          child: panelContent(),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : w._isTooltip &&
                                    w.showShortcut &&
                                    w._shortcut != null
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    w.content(c.payload),
                                    ExcludeSemantics(
                                      child: Text(
                                        formatShortcut(
                                          w._shortcut!,
                                          apple: appleShortcuts,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : panelContent(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
          final surface = modal
              ? ShortcutLayer(owner: this, child: overlay)
              : overlay;
          return IgnorePointer(
            ignoring: !shown,
            child: ExcludeFocus(
              excluding: !shown,
              child: ExcludeSemantics(
                excluding: !shown,
                child: FadeTransition(opacity: animation, child: surface),
              ),
            ),
          );
        },
        child: w.authored
            ? const SizedBox.shrink()
            : TapRegion(
                groupId: c,
                child: MouseRegion(
                  key: anchorKey,
                  onEnter: (_) {
                    stopBridge();
                    if (!w.disabled) c.enterFrom(anchorKey, payload: w.payload);
                  },
                  onExit: (e) => startBridge(
                    e,
                    () => panelKey.currentContext,
                    anchorKey.currentContext,
                  ),
                  child: Semantics(
                    button: w._href == null,
                    link: w._href != null,
                    tooltip: w._isTooltip && !w._namesTrigger ? w.label : null,
                    label: w._isTooltip && w._namesTrigger ? w.label : null,
                    expanded: w._isTooltip || w._href != null
                        ? null
                        : c.isOpen &&
                              (c.activeTrigger == null ||
                                  c.activeTrigger == anchorKey),
                    enabled: !w.disabled,
                    onTap: w.disabled
                        ? null
                        : () =>
                              withActivationSource(ChangeSource.virtual, press),
                    child: Focus(
                      focusNode: button,
                      canRequestFocus: !w.disabled || w.focusableWhenDisabled,
                      onKeyEvent: (n, e) {
                        if (c.isOpen && PopupTabFlow.enter(c, e)) {
                          return KeyEventResult.handled;
                        }
                        if (e is KeyDownEvent &&
                            (w._href == null &&
                                    e.logicalKey == LogicalKeyboardKey.space ||
                                e.logicalKey == LogicalKeyboardKey.enter)) {
                          withActivationSource(ChangeSource.keyboard, press);
                          return KeyEventResult.handled;
                        }
                        return escape(n, e);
                      },
                      child: GestureDetector(
                        excludeFromSemantics: true,
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (event) {
                          pointerFocus = true;
                          withActivationSource(
                            activationSource(event.kind),
                            press,
                          );
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            pointerFocus = false;
                          });
                        },
                        child: w._isTooltip && w._namesTrigger
                            ? ExcludeSemantics(child: Text(w.trigger))
                            : w.showShortcut && w.triggerShortcut != null
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(w.trigger),
                                  ExcludeSemantics(
                                    child: Text(
                                      formatShortcut(
                                        w.triggerShortcut!,
                                        apple: appleShortcuts,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : Text(w.trigger),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Where a popup anchors, and where it returns focus, for a trigger that
/// the popover widget does not render itself.
class PopupTriggerAnchor {
  PopupTriggerAnchor({required this.context, required this.focus});
  final BuildContext? Function() context;
  final FocusNode? Function() focus;
}

class _ExternalAnchor extends PopupTriggerAnchor {
  factory _ExternalAnchor() => _ExternalAnchor._(GlobalKey(), FocusNode());
  _ExternalAnchor._(this.key, this.focusNode)
    : super(context: () => key.currentContext, focus: () => focusNode);
  final GlobalKey key;
  final FocusNode focusNode;
}

/// The widget that opens an [SdkPopover], [SdkTooltip] or [SdkHoverCard].
class SdkPopoverTrigger<P, R> extends StatefulWidget {
  const SdkPopoverTrigger({
    super.key,
    required this.controller,
    required this.child,
    this.payload,
    this.disabled = false,
    this.href,
    this.onActivate,
    this.tooltip,
  });
  final PopoverController<P, R> controller;
  final Widget child;
  final P? payload;
  final bool disabled;
  final String? href, tooltip;
  final VoidCallback? onActivate;
  @override
  State<SdkPopoverTrigger<P, R>> createState() => _ExternalTrigger<P, R>();
}

class _ExternalTrigger<P, R> extends State<SdkPopoverTrigger<P, R>> {
  final anchor = _ExternalAnchor();
  late void Function() detachTrigger;
  void attachTrigger() => detachTrigger = widget.controller.registerTrigger(
    anchor.key,
    enabled: () =>
        mounted && !widget.disabled && !SdkFieldSet.disabledOf(context),
  );
  void refresh() => setState(() {});
  void press() {
    if (widget.disabled) return;
    widget.controller.pressFrom(anchor, payload: widget.payload);
    widget.onActivate?.call();
    if (!widget.controller.isOpen) anchor.focusNode.requestFocus();
  }

  @override
  void initState() {
    super.initState();
    attachTrigger();
    widget.controller.addListener(refresh);
  }

  @override
  void didUpdateWidget(SdkPopoverTrigger<P, R> old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      detachTrigger();
      attachTrigger();
      old.controller.removeListener(refresh);
      widget.controller.addListener(refresh);
    }
  }

  @override
  void dispose() {
    detachTrigger();
    widget.controller.removeListener(refresh);
    anchor.focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TapRegion(
    groupId: widget.controller,
    key: anchor.key,
    child: MouseRegion(
      onEnter: (_) {
        if (!widget.disabled) {
          widget.controller.enterFrom(anchor, payload: widget.payload);
        }
      },
      onExit: (_) {
        if (widget.controller.activeTrigger == anchor) {
          widget.controller.leave();
        }
      },
      child: Semantics(
        button: widget.href == null,
        link: widget.href != null,
        linkUrl: semanticLinkUrl(widget.href),
        tooltip: widget.tooltip,
        enabled: !widget.disabled,
        expanded: widget.controller is HoverPopupController
            ? null
            : widget.controller.isOpen &&
                  widget.controller.activeTrigger == anchor,
        onTap: widget.disabled
            ? null
            : () => withActivationSource(ChangeSource.virtual, press),
        child: Focus(
          focusNode: anchor.focusNode,
          canRequestFocus: !widget.disabled,
          onFocusChange: (focused) {
            if (widget.controller case final HoverPopupController<P> hover
                when focused &&
                    !widget.disabled &&
                    FocusManager.instance.highlightMode ==
                        FocusHighlightMode.traditional) {
              hover.focusFrom(anchor, payload: widget.payload);
            }
          },
          onKeyEvent: (_, e) {
            if (widget.controller.isOpen &&
                PopupTabFlow.enter(widget.controller, e)) {
              return KeyEventResult.handled;
            }
            if (e is KeyDownEvent &&
                e.logicalKey == LogicalKeyboardKey.escape &&
                widget.controller.isOpen) {
              withActivationSource(
                ChangeSource.keyboard,
                () => widget.controller.close(reason: PopupReason.escapeKey),
              );
              return KeyEventResult.handled;
            }
            if (e is KeyDownEvent &&
                (e.logicalKey == LogicalKeyboardKey.enter ||
                    widget.href == null &&
                        e.logicalKey == LogicalKeyboardKey.space)) {
              withActivationSource(ChangeSource.keyboard, press);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: GestureDetector(
            excludeFromSemantics: true,
            onTapUp: widget.disabled
                ? null
                : (event) =>
                      withActivationSource(activationSource(event.kind), press),
            child: widget.child,
          ),
        ),
      ),
    ),
  );
}
