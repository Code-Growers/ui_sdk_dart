import 'popup_back.dart';
import 'controller_view.dart';
import 'popup_layout.dart'
    show
        PopupFocusOrder,
        PopupReturnPath,
        returnPopupFocus,
        popupAnchorBox,
        popupArrowOffset,
        popupOverlayMedia,
        popupPresentsAsSheet;
import 'control.dart';
import 'shortcuts.dart';
import 'primitive.dart';

import 'dart:ui' show SemanticsRole, ViewFocusEvent, ViewFocusState;

import 'package:flutter/gestures.dart'
    show GestureBinding, HitTestResult, kPrimaryButton, PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderMetaData;
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A menu of actions, checkbox items, radio items and submenus that opens from
/// a trigger.
class SdkMenu extends StatefulWidget {
  const SdkMenu({
    super.key,
    required this.label,
    this.contentLabel,
    required this.controller,
    this.payload,
    this.backLabel = 'Back',
    this.triggerFocus,
    this.triggerShortcut,
    this.verticalBar = false,
    this.contextTrigger = false,
    this.keepMounted = false,
    this.disabled = false,
    this.focusableWhenDisabled = false,
    this.presentation = PopupPresentation.popover,
    this.pendingAnnouncement = 'Loading',
    this.modality,
    this.modalGroup,
    this.rootPanelKey,
    this.onOpenChangeComplete,
    this.skipTraversal = false,
    this.onTriggerFocus,
    this.onUnhandledKey,
    this.anchorKey,
    this.anchorBounds,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.start,
    this.gap = 0,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.arrowPadding = 6,
    this.arrowBuilder,
    this.itemBuilder,
    this.indicatorBuilder,
    this.keepIndicatorMounted = false,
    this.returnFocus = true,
    this.finalFocus,
    this.shouldRestoreFocus,
    this.observe = true,
    this.triggerChild,
  });

  /// Registers the menu for agent observation. A typed primitive that hosts
  /// the menu observes it instead.
  final bool observe;

  /// Authored content for the built-in trigger, in place of [label].
  final Widget? triggerChild;

  /// Builds a decorative indicator for checkbox and radio items.
  final Widget Function(MenuEntry item, bool checked)? indicatorBuilder;
  final bool keepIndicatorMounted;

  /// Keeps the root menu content mounted while closed.
  final bool keepMounted;
  final bool Function()? shouldRestoreFocus;
  final ValueChanged<bool>? onOpenChangeComplete;
  final Object? payload;

  /// Accessible name for the menu panel, with depth zero for the root.
  final String? Function(int depth)? contentLabel;
  final String label, backLabel, pendingAnnouncement;
  final SdkMenuController controller;
  final String? triggerShortcut;
  final FocusNode? triggerFocus;

  /// Whether the SDK restores focus after dismissal.
  final bool returnFocus;
  final FocusNode? finalFocus;
  final bool verticalBar,
      skipTraversal,
      contextTrigger,
      disabled,
      focusableWhenDisabled;

  /// Optional placement anchor for the root popover.
  final GlobalKey? anchorKey;

  /// Root menu bounds in the nearest overlay’s logical coordinates.
  final AnchorBox? Function()? anchorBounds;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset, collisionPadding, arrowPadding;
  final Widget? Function(int depth)? arrowBuilder;
  final Widget Function(MenuEntry item, bool active, bool checked)? itemBuilder;
  final PopupPresentation presentation;
  final MenuModality? modality;
  final GlobalKey? modalGroup;
  final GlobalKey? rootPanelKey;
  final VoidCallback? onTriggerFocus;
  final KeyEventResult Function(KeyEvent event)? onUnhandledKey;
  @override
  State<SdkMenu> createState() => _Menu();
}

bool _menuTriggerLayerActive(
  BuildContext context,
  SdkMenuController c,
  Object opener,
) => shortcutLayerActive(
  context,
  allowLayer: (layer) =>
      layer is _Menu &&
      (c.open && c.activeTrigger == opener && layer.c == c ||
          opener is _Menu &&
              opener.widget.modalGroup != null &&
              opener.widget.modalGroup == layer.widget.modalGroup),
);

void Function()? _bindMenuTrigger(
  SdkMenuController c,
  String? keys,
  BuildContext context,
  Object opener,
  bool Function() enabled,
  MenuTriggerTarget Function() target,
) {
  if (keys == null || keys.isEmpty) return null;
  return c.registerShortcutTrigger(
    keys,
    target: target,
    available: () => enabled() && _menuTriggerLayerActive(context, c, opener),
  );
}

class _Menu extends State<SdkMenu> with WidgetsBindingObserver {
  late MenuPointer pointer;
  late void Function() detachView;
  final shortcuts = SdkShortcutRegistry();
  late void Function() unregisterItems, unregisterKeyboard;
  void Function()? unregisterTriggerKey;
  void bindTriggerKey() {
    unregisterTriggerKey?.call();
    unregisterTriggerKey = _bindMenuTrigger(
      c,
      widget.triggerShortcut,
      context,
      this,
      () => !widget.disabled && trigger.canRequestFocus,
      () {
        contextPoint = null;
        return (key: this, payload: widget.payload);
      },
    );
  }

  MenuAgentTrigger? agentTrigger() {
    if (!mounted || widget.disabled || !trigger.canRequestFocus) return null;
    return (key: this, payload: widget.payload);
  }

  // A typed primitive that hosts the menu reads its trigger from the
  // controller.
  void Function()? unregisterTrigger;
  void bindTrigger() {
    unregisterTrigger?.call();
    unregisterTrigger = widget.observe
        ? null
        : c.registerAgentTrigger(agentTrigger);
  }

  bool shortcutsAvailable() {
    final panel = popupFocus.context;
    if (c.open && panel != null && shortcutLayerActive(panel)) return true;
    if (!widget.disabled &&
        trigger.canRequestFocus &&
        _menuTriggerLayerActive(context, c, this)) {
      return true;
    }
    return c.mountedTriggerAnchors().whereType<_MenuTriggerState>().any(
      (entry) => entry.resolve() != null && shortcutLayerActive(entry.context),
    );
  }

  final observation = ValueObservationBinding<bool>();

  SdkMenuController get c => widget.controller;
  MenuController get anchor => _anchorFor(c);
  final ownFocus = FocusNode(), popupFocus = FocusNode();
  FocusNode get trigger => widget.triggerFocus ?? ownFocus;
  bool closing = false;
  Offset? contextPoint;
  double dragDistance = 0;
  final panelKeys = <int, GlobalKey>{};
  final entryKeys = <String, GlobalKey>{};
  String panelLabel(int depth) {
    final name = widget.contentLabel?.call(depth);
    if (name != null) return name;
    if (depth > 0) {
      return c
          .itemsAt(depth - 1)
          .firstWhere((item) => item.id == c.path[depth - 1])
          .label;
    }
    final opener = c.activeTrigger;
    if (opener is _MenuTriggerState && opener.mounted) {
      final trigger = opener.widget;
      if (trigger.label case final label?) return label;
      if (trigger.child case final Text text) {
        return text.semanticsLabel ??
            text.data ??
            text.textSpan?.toPlainText() ??
            widget.label;
      }
    }
    return widget.label;
  }

  void openContext([Offset? local]) {
    contextPoint = local;
    if (!c.triggerFrom(
      this,
      payload: widget.payload,
      reason: MenuReason.contextTrigger,
      toggle: false,
    )) {
      setState(() {});
    }
  }

  final returnPath = PopupReturnPath();
  bool wasOpen = false, sheet = false;
  int revision = 0, focusRevision = -1;
  void update() {
    if (!mounted) return;
    if (wasOpen != c.open) {
      final version = ++revision, open = wasOpen = c.open;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && version == revision && c.open == open) {
          widget.onOpenChangeComplete?.call(open);
        }
      });
    }
    final opening = c.open && !anchor.isOpen;
    if (opening) {
      returnPath.open(preferBefore: c.activeTrigger == null);
      returnPath.bind(popupFocus);
    }
    if (c.open) {
      final owner = c.activeTrigger;
      returnPath.remember(owner is _MenuTriggerState ? owner.focus : trigger);
    }
    if (opening) {
      PopupFocusOrder.opened();
      PopupFocusOrder.mark(popupFocus, PopupFocusOrder.current);
      sheet =
          !widget.contextTrigger &&
          popupPresentsAsSheet(context, widget.presentation);
      anchor.open();
      if (widget.keepMounted) retainedOverlay.show();
    }
    final request = c.focusRevision;
    if (c.open &&
        (opening || request != focusRevision) &&
        c.openingFocus != MenuFocus.none) {
      if (widget.keepMounted && opening) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && c.open && request == c.focusRevision) {
            popupFocus.requestFocus();
          }
        });
      } else {
        popupFocus.requestFocus();
      }
    }
    focusRevision = request;
    if (!c.open && anchor.isOpen && !closing) {
      final active = c.activeTrigger;
      final opener = active is _MenuTriggerState && active.mounted
          ? active.focus
          : trigger;
      returnPath.close();
      void restoreFocus() {
        if (!widget.returnFocus) return;
        returnPopupFocus(
          [widget.finalFocus],
          path: returnPath,
          exclude: popupFocus,
          fallback: opener,
        );
      }

      bool canRestore() {
        final focused = FocusManager.instance.primaryFocus;
        return focused == null ||
            focused is FocusScopeNode ||
            popupFocus.hasFocus ||
            focused == opener;
      }

      final restore =
          c.restoreFocusOnClose &&
          (widget.shouldRestoreFocus?.call() ?? true) &&
          canRestore();
      anchor.close();
      final ownerClose = c.closeReason == null;
      if (restore && (ownerClose || c.closeReason == MenuReason.item)) {
        final order = PopupFocusOrder.current;
        final version = revision;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              c.open ||
              revision != version ||
              order != PopupFocusOrder.current) {
            return;
          }
          FocusManager.instance.applyFocusChangesIfNeeded();
          if (ownerClose || canRestore()) restoreFocus();
        });
      } else if (restore) {
        restoreFocus();
      }
    }
    setState(() {});
  }

  bool appActive = true, viewFocused = true;

  void updateWindowFocus({bool? app, bool? view}) {
    final wasActive = appActive && viewFocused;
    appActive = app ?? appActive;
    viewFocused = view ?? viewFocused;
    if (wasActive && !(appActive && viewFocused) && c.open) {
      c.setOpen(false, reason: MenuReason.windowBlur);
    }
  }

  @override
  void didChangeViewFocus(ViewFocusEvent event) {
    if (event.viewId == View.of(context).viewId) {
      updateWindowFocus(view: event.state == ViewFocusState.focused);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    updateWindowFocus(app: state == AppLifecycleState.resumed);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    detachView = c.attachView();
    pointer = MenuPointer(c);
    bindTriggerKey();
    bindTrigger();
    unregisterItems = c.registerShortcuts(shortcuts);
    unregisterKeyboard = registerTriggerShortcut(
      (event) =>
          event is KeyDownEvent &&
          dispatchShortcut(shortcuts, event, available: shortcutsAvailable),
    );
    c.addListener(update);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && c.open) update();
    });
  }

  @override
  void didUpdateWidget(SdkMenu old) {
    super.didUpdateWidget(old);
    if (old.controller != c || old.triggerShortcut != widget.triggerShortcut) {
      bindTriggerKey();
    }
    if (old.controller != c || old.observe != widget.observe) bindTrigger();
    if (old.controller != c) {
      detachView();
      detachView = c.attachView();
      pointer.dispose();
      pointer = MenuPointer(c);
      unregisterItems();
      unregisterItems = c.registerShortcuts(shortcuts);
      old.controller.removeListener(update);
      c.addListener(update);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) update();
      });
    }
  }

  @override
  void dispose() {
    if (c.open &&
        widget.returnFocus &&
        (widget.shouldRestoreFocus?.call() ?? true)) {
      returnPath.restoreOnUnmount(widget.finalFocus);
    }
    detachView();
    WidgetsBinding.instance.removeObserver(this);
    pointer.dispose();
    unregisterKeyboard();
    unregisterItems();
    unregisterTriggerKey?.call();
    unregisterTrigger?.call();
    observation.dispose();
    c.cancelHover();
    c.removeListener(update);
    ownFocus.dispose();
    returnPath.close();
    popupFocus.dispose();
    super.dispose();
  }

  Widget menuEntry(MenuEntry e, int depth) {
    if (e.kind == MenuEntryKind.separator) return const SizedBox(height: 1);
    if (e.kind == MenuEntryKind.group) {
      return Semantics(
        role: e is MenuRadioGroup ? SemanticsRole.radioGroup : null,
        container: true,
        explicitChildNodes: true,
        label: e.label.isEmpty ? null : e.label,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (e.label.isNotEmpty) ExcludeSemantics(child: Text(e.label)),
            for (final child in e.children) menuEntry(child, depth),
          ],
        ),
      );
    }
    return MouseRegion(
      key: entryKeys.putIfAbsent(e.id, GlobalKey.new),
      onHover: (event) {
        final box = pointer.crossing
            ? panelKeys[depth + 1]?.currentContext?.findRenderObject()
                  as RenderBox?
            : null;
        final rect = box == null || !box.attached || !box.hasSize
            ? null
            : MatrixUtils.transformRect(
                box.getTransformTo(null),
                Offset.zero & box.size,
              );
        pointer.move(
          depth,
          e.id,
          (x: event.position.dx, y: event.position.dy),
          sheet: sheet,
          childPanel: rect == null
              ? null
              : (
                  x: rect.left,
                  y: rect.top,
                  width: rect.width,
                  height: rect.height,
                ),
        );
      },
      onExit: (event) => pointer.leave(depth, e.id, (
        x: event.position.dx,
        y: event.position.dy,
      )),
      child: Semantics(
        role: switch (e.kind) {
          MenuEntryKind.checkbox => SemanticsRole.menuItemCheckbox,
          MenuEntryKind.radio => SemanticsRole.menuItemRadio,
          _ => SemanticsRole.menuItem,
        },
        focused: c.active == e.id,
        enabled: !e.disabled && !c.pending(e.id),
        checked:
            e.kind == MenuEntryKind.checkbox || e.kind == MenuEntryKind.radio
            ? c.checked(e)
            : null,
        child: GestureDetector(
          onTapUp: e.disabled
              ? null
              : (details) =>
                    withActivationSource(activationSource(details.kind), () {
                      if (c.address(depth, e.id)) {
                        c.choose(e.id, activationInput(details));
                      }
                    }),
          child: MetaData(
            metaData: _MenuHit(c, depth: depth, item: e.id),
            child: itemContent(e),
          ),
        ),
      ),
    );
  }

  Widget itemContent(MenuEntry item) {
    final checked = c.checked(item);
    final label =
        widget.itemBuilder?.call(item, c.active == item.id, checked) ??
        Text(item.label);
    final keys = item.shortcut;
    final hint = keys == null || keys.isEmpty
        ? null
        : formatShortcut(keys, apple: appleShortcuts);
    final builder =
        item.kind == MenuEntryKind.checkbox || item.kind == MenuEntryKind.radio
        ? widget.indicatorBuilder
        : null;
    if (hint == null && builder == null) return label;
    return Semantics(
      hint: hint,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: label),
          if (builder != null && (checked || widget.keepIndicatorMounted))
            ExcludeFocus(
              child: ExcludeSemantics(
                child: IgnorePointer(child: builder(item, checked)),
              ),
            ),
          if (hint != null) ...[
            const SizedBox(width: 8),
            ExcludeSemantics(child: Text(hint)),
          ],
        ],
      ),
    );
  }

  KeyEventResult key(FocusNode focus, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final k = event.logicalKey,
        rtl = Directionality.of(context) == TextDirection.rtl;
    if (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.arrowUp) {
      c.move(k == LogicalKeyboardKey.arrowDown ? 1 : -1);
    } else if (k == LogicalKeyboardKey.home || k == LogicalKeyboardKey.end) {
      c.edge(k == LogicalKeyboardKey.end);
    } else if (k == LogicalKeyboardKey.escape) {
      c.escape();
    } else if (k ==
        (rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight)) {
      if (!c.enter(c.active ?? '')) return KeyEventResult.ignored;
    } else if (k ==
        (rtl ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft)) {
      if (!c.back()) {
        // In a vertical menubar, the arrow back toward the bar closes the menu.
        if (!widget.verticalBar) return KeyEventResult.ignored;
        c.setOpen(false, reason: MenuReason.escape);
      }
    } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space) {
      if (k != LogicalKeyboardKey.space || !c.type(' ')) {
        c.choose(null, activationInput(event));
      }
    } else if (k == LogicalKeyboardKey.tab) {
      c.setOpen(false, reason: MenuReason.focusOut);
      return KeyEventResult.ignored;
    } else if (event.character case final String text
        when text.runes.length == 1) {
      final keyboard = HardwareKeyboard.instance;
      if (keyboard.isControlPressed ||
          keyboard.isMetaPressed ||
          keyboard.isAltPressed ||
          !c.type(text)) {
        return KeyEventResult.ignored;
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // RawMenuAnchor owns dismissal. A separate portal keeps the same element tree
  // attached to the overlay while the native menu is closed.
  late final retainedOverlay = OverlayPortalController()..show();
  Widget panelContent(int depth) => SingleChildScrollView(
    child: Semantics(
      key: depth == 0 ? widget.rootPanelKey : null,
      role: SemanticsRole.menu,
      container: true,
      label: panelLabel(depth),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (c.announcePending && widget.pendingAnnouncement.isNotEmpty)
            Semantics(
              liveRegion: true,
              label: widget.pendingAnnouncement,
              child: const SizedBox.shrink(),
            ),
          if (sheet && depth > 0)
            GestureDetector(onTap: c.back, child: Text(widget.backLabel)),
          for (final entry in c.entriesAt(depth)) menuEntry(entry, depth),
        ],
      ),
    ),
  );

  Widget buildOverlay(BuildContext context, Rect anchorRect, Object groupId) {
    final modal =
        widget.modality == MenuModality.modal ||
        widget.modality == null && sheet;
    final start = sheet ? c.path.length : 0;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final active = c.activeTrigger;
    final box =
        popupAnchorBox(widget.anchorKey?.currentContext) ??
        (active is _MenuTriggerState && active.mounted
            ? popupAnchorBox(active.context)
            : null);
    final point = active == this ? contextPoint : null;
    final bounds =
        c.anchor ?? (point == null ? widget.anchorBounds?.call() : null);
    final Rect root;
    if (bounds != null) {
      root = Rect.fromLTWH(bounds.x, bounds.y, bounds.width, bounds.height);
    } else if (point != null) {
      root = (anchorRect.topLeft + point) & Size.zero;
    } else if (box != null) {
      root = MatrixUtils.transformRect(
        box.getTransformTo(Overlay.of(context).context.findRenderObject()),
        Offset.zero & box.size,
      );
    } else {
      root = anchorRect;
    }
    final overlay = Stack(
      fit: StackFit.expand,
      children: [
        if (modal)
          TapRegion(
            groupId: groupId,
            child: _MenuBarrier(
              group: widget.modalGroup,
              label: widget.label,
              dismiss: () => c.setOpen(false, reason: MenuReason.outside),
            ),
          ),
        Focus(
          focusNode: popupFocus,
          onKeyEvent: (node, event) {
            final result = withActivationSource(
              ChangeSource.keyboard,
              () => key(node, event),
            );
            return result == KeyEventResult.ignored
                ? widget.onUnhandledKey?.call(event) ?? result
                : result;
          },
          child: CustomMultiChildLayout(
            delegate: _MenuLayout(
              root,
              c.path,
              entryKeys,
              panelKeys,
              rtl,
              sheet,
              widget,
              popupOverlayMedia(context).viewInsets.bottom,
            ),
            children: [
              for (var depth = 0; depth <= c.path.length; depth++)
                if (depth >= start || depth == 0 && widget.keepMounted)
                  LayoutId(
                    id: depth,
                    key: ValueKey(depth),
                    child: Visibility(
                      visible: depth >= start,
                      maintainState: true,
                      child: TapRegion(
                        key: panelKeys.putIfAbsent(depth, GlobalKey.new),
                        groupId: groupId,
                        child: MouseRegion(
                          onEnter: (_) => pointer.enterPanel(depth),
                          onHover: (event) => pointer.track((
                            x: event.position.dx,
                            y: event.position.dy,
                          )),
                          child: GestureDetector(
                            onVerticalDragStart: sheet
                                ? (_) {
                                    dragDistance = 0;
                                  }
                                : null,
                            onVerticalDragUpdate: sheet
                                ? (d) {
                                    dragDistance += d.delta.dy;
                                  }
                                : null,
                            onVerticalDragEnd: sheet
                                ? (d) {
                                    final panel =
                                        panelKeys[depth]?.currentContext?.size;
                                    if (panel != null &&
                                        dismissSheetDrag(
                                          dragDistance,
                                          panel.height,
                                          velocity: d.primaryVelocity ?? 0,
                                        )) {
                                      withChangeSource(
                                        ChangeSource.touch,
                                        () => c.setOpen(
                                          false,
                                          reason: MenuReason.swipe,
                                        ),
                                      );
                                    }
                                  }
                                : null,
                            child: MetaData(
                              metaData: _MenuHit(c),
                              child: panelContent(depth),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              if (!sheet)
                for (var depth = start; depth <= c.path.length; depth++)
                  if (widget.arrowBuilder?.call(depth) case final arrow?)
                    LayoutId(
                      id: (depth, 'arrow'),
                      child: ExcludeSemantics(
                        child: IgnorePointer(child: arrow),
                      ),
                    ),
            ],
          ),
        ),
      ],
    );
    return Positioned.fill(
      child: Visibility(
        visible: c.open,
        maintainState: true,
        child: ShortcutLayer(
          owner: modal
              ? this
              : context
                    .dependOnInheritedWidgetOfExactType<ShortcutLayer>()
                    ?.owner,
          child: overlay,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    c.bindObservation(
      observation,
      widget.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      label: widget.label,
      resolveRow: () {
        final active = c.activeTrigger;
        return SdkObservationRow.popupName(
          context,
          triggers: [
            context,
            for (final anchor
                in c.mountedTriggerAnchors().whereType<_MenuTriggerState>())
              if (anchor.mounted) anchor.context,
          ],
          active: !c.open
              ? null
              : active == this
              ? context
              : active is _MenuTriggerState && active.mounted
              ? active.context
              : null,
        );
      },
      primaryTrigger: agentTrigger,
      onAgentOpen: () => contextPoint = null,
    );
    return PopupBackScope(
      open: c.open,
      // Android's back closes the open submenu first, then the menu.
      onBack: () {
        if (!c.back()) c.setOpen(false, reason: MenuReason.back);
      },
      child: RawMenuAnchor(
        controller: anchor,
        consumeOutsideTaps:
            widget.modality != MenuModality.nonmodal &&
            !(widget.modality == MenuModality.modal &&
                widget.modalGroup != null),
        onCloseRequested: (hide) {
          if (c.open) {
            closing = true;
            try {
              if (!c.setOpen(false, reason: MenuReason.outside) || c.open) {
                return;
              }
            } finally {
              closing = false;
            }
          }
          hide();
        },
        overlayBuilder: (context, info) => widget.keepMounted
            ? const SizedBox.shrink()
            : buildOverlay(context, info.anchorRect, info.tapRegionGroupId),
        builder: widget.keepMounted
            ? (context, _, child) {
                final groupId = context
                    .findAncestorWidgetOfExactType<TapRegion>()!
                    .groupId!;
                return OverlayPortal.overlayChildLayoutBuilder(
                  controller: retainedOverlay,
                  overlayChildBuilder: (context, layout) => buildOverlay(
                    context,
                    MatrixUtils.transformRect(
                      layout.childPaintTransform,
                      Offset.zero & layout.childSize,
                    ),
                    groupId,
                  ),
                  child: child,
                );
              }
            : null,
        child: Semantics(
          button: true,
          enabled: !widget.disabled,
          hint: widget.triggerShortcut == null
              ? null
              : formatShortcut(widget.triggerShortcut!, apple: appleShortcuts),
          expanded:
              c.open && (c.activeTrigger == null || c.activeTrigger == this),
          child: ExcludeFocus(
            excluding: widget.disabled && !widget.focusableWhenDisabled,
            child: Focus(
              focusNode: trigger,
              skipTraversal: widget.skipTraversal,
              onFocusChange: (focused) {
                if (focused) widget.onTriggerFocus?.call();
              },
              onKeyEvent: (_, e) {
                if (widget.disabled) return KeyEventResult.ignored;
                if (widget.contextTrigger &&
                    e is KeyDownEvent &&
                    (e.logicalKey == LogicalKeyboardKey.contextMenu ||
                        e.logicalKey == LogicalKeyboardKey.f10 &&
                            HardwareKeyboard.instance.isShiftPressed ||
                        e.logicalKey == LogicalKeyboardKey.enter ||
                        e.logicalKey == LogicalKeyboardKey.space)) {
                  openContext();
                  return KeyEventResult.handled;
                }
                if (e is KeyDownEvent &&
                    [
                      if (widget.verticalBar) ...[
                        LogicalKeyboardKey.arrowLeft,
                        LogicalKeyboardKey.arrowRight,
                      ] else ...[
                        LogicalKeyboardKey.arrowUp,
                        LogicalKeyboardKey.arrowDown,
                      ],
                      LogicalKeyboardKey.space,
                      LogicalKeyboardKey.enter,
                    ].contains(e.logicalKey)) {
                  c.triggerFrom(
                    this,
                    payload: widget.payload,
                    reason: MenuReason.trigger,
                    last: e.logicalKey == LogicalKeyboardKey.arrowUp,
                  );
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: _MenuPressTarget(
                controller: c,
                trigger: this,
                payload: widget.payload,
                enabled: !widget.disabled && !widget.contextTrigger,
                child: GestureDetector(
                  onSecondaryTapDown: !widget.disabled && widget.contextTrigger
                      ? (d) => openContext(d.localPosition)
                      : null,
                  onLongPressStart: !widget.disabled && widget.contextTrigger
                      ? (d) => openContext(d.localPosition)
                      : null,
                  onTapUp: widget.disabled || widget.contextTrigger
                      ? null
                      : (details) {
                          if (_opensOnPress(details.kind)) return;
                          if (c.triggerFrom(
                                this,
                                payload: widget.payload,
                                keepHovered: widget.modalGroup != null,
                              ) &&
                              c.open &&
                              c.active == null) {
                            popupFocus.requestFocus();
                          }
                        },
                  child: widget.triggerChild ?? Text(widget.label),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

bool _opensOnPress(PointerDeviceKind? kind) =>
    kind == PointerDeviceKind.mouse ||
    kind == PointerDeviceKind.trackpad ||
    kind == PointerDeviceKind.stylus ||
    kind == PointerDeviceKind.invertedStylus;

class _MenuHit {
  const _MenuHit(this.menu, {this.depth, this.item, this.trigger});
  final SdkMenuController menu;
  final int? depth;
  final String? item;
  final Object? trigger;
}

class _MenuPressTarget extends StatefulWidget {
  const _MenuPressTarget({
    required this.controller,
    required this.trigger,
    required this.payload,
    required this.enabled,
    required this.child,
  });
  final SdkMenuController controller;
  final Object trigger;
  final Object? payload;
  final bool enabled;
  final Widget child;
  @override
  State<_MenuPressTarget> createState() => _MenuPressTargetState();
}

class _MenuPressTargetState extends State<_MenuPressTarget> {
  int? pointer;
  MenuTriggerPress? press;

  @override
  void didUpdateWidget(_MenuPressTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled || oldWidget.controller != widget.controller) {
      press = null;
    }
  }

  void release(PointerUpEvent event) {
    final gesture = press;
    if (gesture == null || event.pointer != pointer) return;
    press = null;
    // Flutter routes up to the original down target. Hit-test the release
    // position against the overlay that opened during the press.
    final result = HitTestResult();
    GestureBinding.instance.hitTestInView(result, event.position, event.viewId);
    final hit = result.path
        .map((entry) => entry.target)
        .whereType<RenderMetaData>()
        .map((node) => node.metaData)
        .whereType<_MenuHit>()
        .where((hit) => hit.menu == widget.controller)
        .firstOrNull;
    gesture.release(
      input: activationInput(event),
      time: event.timeStamp,
      point: (x: event.position.dx, y: event.position.dy),
      overTrigger: hit?.trigger == widget.trigger,
      insideMenu: hit != null,
      item: hit?.item == null ? null : (depth: hit!.depth!, id: hit.item!),
    );
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (event) {
      if (!widget.enabled ||
          event.buttons != kPrimaryButton ||
          !_opensOnPress(event.kind)) {
        return;
      }
      pointer = event.pointer;
      press = widget.controller.pressTrigger(
        widget.trigger,
        payload: widget.payload,
        source:
            event.kind == PointerDeviceKind.stylus ||
                event.kind == PointerDeviceKind.invertedStylus
            ? ChangeSource.pen
            : ChangeSource.mouse,
        time: event.timeStamp,
        point: (x: event.position.dx, y: event.position.dy),
      );
    },
    onPointerUp: release,
    onPointerCancel: (event) {
      if (pointer == event.pointer) press = null;
    },
    child: MetaData(
      metaData: _MenuHit(widget.controller, trigger: widget.trigger),
      child: widget.child,
    ),
  );
}

class _MenuBarrier extends StatelessWidget {
  const _MenuBarrier({
    required this.group,
    required this.label,
    required this.dismiss,
  });
  final GlobalKey? group;
  final String label;
  final VoidCallback dismiss;

  @override
  Widget build(BuildContext context) {
    final bar = group?.currentContext?.findRenderObject() as RenderBox?;
    if (bar == null || !bar.hasSize || !bar.attached) {
      return ModalBarrier(
        dismissible: true,
        semanticsLabel: label,
        onDismiss: dismiss,
      );
    }
    final rect = MatrixUtils.transformRect(
      bar.getTransformTo(Overlay.of(context).context.findRenderObject()),
      Offset.zero & bar.size,
    );
    return LayoutBuilder(
      builder: (_, limits) {
        final full = Offset.zero & limits.biggest;
        final bar = rect.intersect(full);
        return Stack(
          children: [
            for (final bounds in [
              Rect.fromLTRB(0, 0, full.right, bar.top),
              Rect.fromLTRB(0, bar.bottom, full.right, full.bottom),
              Rect.fromLTRB(0, bar.top, bar.left, bar.bottom),
              Rect.fromLTRB(bar.right, bar.top, full.right, bar.bottom),
            ])
              if (!bounds.isEmpty)
                Positioned.fromRect(
                  rect: bounds,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: dismiss,
                  ),
                ),
          ],
        );
      },
    );
  }
}

class _MenuLayout extends MultiChildLayoutDelegate {
  _MenuLayout(
    this.anchor,
    this.path,
    this.entries,
    this.panels,
    this.rtl,
    this.sheet,
    this.menu,
    this.bottomInset,
  );
  final Rect anchor;
  final List<String> path;
  final Map<String, GlobalKey> entries;
  final Map<int, GlobalKey> panels;
  final bool rtl, sheet;
  final SdkMenu menu;
  final double bottomInset;
  @override
  void performLayout(Size overlay) {
    final size = Size(
      overlay.width,
      (overlay.height - bottomInset).clamp(0, overlay.height),
    );
    var target = anchor, previous = Offset.zero, previousSize = Size.zero;
    if (sheet && path.isNotEmpty && hasChild(0)) {
      layoutChild(0, BoxConstraints.loose(size));
      positionChild(0, Offset.zero);
    }
    for (var depth = sheet ? path.length : 0; depth <= path.length; depth++) {
      final child = layoutChild(
        depth,
        BoxConstraints(
          minWidth: sheet ? size.width : 0,
          maxWidth: size.width,
          maxHeight: size.height,
        ),
      );
      if (sheet) {
        positionChild(depth, Offset(0, size.height - child.height));
        return;
      }
      if (depth > 0) {
        final item =
            entries[path[depth - 1]]?.currentContext?.findRenderObject()
                as RenderBox?;
        final parent =
            panels[depth - 1]?.currentContext?.findRenderObject() as RenderBox?;
        if (item != null && parent != null) {
          target =
              Offset(
                previous.dx,
                previous.dy +
                    item.localToGlobal(Offset.zero, ancestor: parent).dy,
              ) &
              Size(previousSize.width, 0);
        }
      }
      final bounds = (
        x: target.left,
        y: target.top,
        width: target.width,
        height: target.height,
      );
      final position = placePopup(
        bounds,
        width: child.width,
        height: child.height,
        viewport: (x: 0, y: 0, width: size.width, height: size.height),
        side: depth == 0 ? menu.side : PopupSide.end,
        align: depth == 0 ? menu.align : PopupAlign.start,
        alignOffset: depth == 0 ? menu.alignOffset : 0,
        rtl: rtl,
        padding: menu.collisionPadding,
        gap: depth == 0 ? menu.gap : 0,
      );
      previous = Offset(position.x, position.y);
      positionChild(depth, previous);
      previousSize = child;
      final arrowId = (depth, 'arrow');
      if (hasChild(arrowId)) {
        final arrow = layoutChild(arrowId, BoxConstraints.loose(size));
        positionChild(
          arrowId,
          popupArrowOffset(bounds, position, child, arrow, menu.arrowPadding),
        );
      }
    }
  }

  @override
  bool shouldRelayout(_MenuLayout old) =>
      old.anchor != anchor ||
      !listEquals(old.path, path) ||
      old.menu != menu ||
      old.bottomInset != bottomInset ||
      old.sheet != sheet ||
      old.rtl != rtl;
}

final _menuAnchors = Expando<MenuController>();
MenuController _anchorFor(SdkMenuController controller) =>
    _menuAnchors[controller] ??= MenuController();

/// The button that opens an [SdkMenu].
class SdkMenuTrigger extends StatefulWidget {
  const SdkMenuTrigger({
    super.key,
    required this.controller,
    required this.child,
    this.payload,
    this.shortcut,
    this.label,
    this.disabled = false,
    this.focusableWhenDisabled = false,
  });
  final SdkMenuController controller;
  final Widget child;
  final Object? payload;
  final String? shortcut;

  /// Accessible name of a custom trigger and the panel it opens.
  final String? label;
  final bool disabled, focusableWhenDisabled;
  @override
  State<SdkMenuTrigger> createState() => _MenuTriggerState();
}

class _MenuTriggerState extends State<SdkMenuTrigger> {
  final focus = FocusNode();
  void Function()? unregister, unregisterKey;
  void bindKey() {
    unregisterKey?.call();
    unregisterKey = _bindMenuTrigger(
      widget.controller,
      widget.shortcut,
      context,
      this,
      () => !widget.disabled && focus.canRequestFocus,
      () => (key: this, payload: widget.payload),
    );
  }

  MenuAgentTrigger? resolve() =>
      mounted && !widget.disabled && focus.canRequestFocus
      ? (key: this, payload: widget.payload)
      : null;

  @override
  void initState() {
    super.initState();
    bindKey();
    unregister = widget.controller.registerAgentTrigger(
      resolve,
      anchor: this,
      key: this,
    );
  }

  @override
  void didUpdateWidget(SdkMenuTrigger oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.shortcut != widget.shortcut) {
      bindKey();
    }
    if (oldWidget.controller == widget.controller) return;
    unregister?.call();
    unregister = widget.controller.registerAgentTrigger(
      resolve,
      anchor: this,
      key: this,
    );
  }

  @override
  void dispose() {
    unregister?.call();
    unregisterKey?.call();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ControllerView(
      controller: c,
      builder: () => TapRegion(
        groupId: _anchorFor(c),
        child: Focus(
          canRequestFocus: false,
          onKeyEvent: (_, e) {
            if (widget.disabled ||
                e is! KeyDownEvent ||
                ![
                  LogicalKeyboardKey.arrowUp,
                  LogicalKeyboardKey.arrowDown,
                ].contains(e.logicalKey)) {
              return KeyEventResult.ignored;
            }
            c.triggerFrom(
              this,
              payload: widget.payload,
              last: e.logicalKey == LogicalKeyboardKey.arrowUp,
              toggle: false,
            );
            return KeyEventResult.handled;
          },
          child: _MenuPressTarget(
            controller: c,
            trigger: this,
            payload: widget.payload,
            enabled: !widget.disabled,
            child: SdkActionControl(
              focusNode: focus,
              focusableWhenDisabled: widget.focusableWhenDisabled,
              label: widget.label,
              hint: widget.shortcut == null
                  ? null
                  : formatShortcut(widget.shortcut!, apple: appleShortcuts),
              button: true,
              expanded: c.open && c.activeTrigger == this,
              activate: widget.disabled
                  ? null
                  : () {
                      if (currentChangeSource != ChangeSource.mouse &&
                          currentChangeSource != ChangeSource.pen) {
                        c.triggerFrom(this, payload: widget.payload);
                      }
                    },
              child: widget.label == null
                  ? widget.child
                  : ExcludeSemantics(child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}
