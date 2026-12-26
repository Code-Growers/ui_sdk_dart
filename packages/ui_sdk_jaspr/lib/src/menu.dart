// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';
import 'popup_return_focus.dart';
import 'popup_focus_target.dart';
import 'keep_focus.dart';
import 'focusable_descendants.dart';
import 'input_source.dart';
import 'dialog_back.dart' show PopupBack;
import 'choice_indicator.dart';
import 'item_marks.dart';
import 'dom_observation.dart'
    show nativeObservationSections, popupObservationRow;
import 'popup_geometry.dart';
import 'hold.dart' show bindHold;
import 'dialog_layer.dart';
import 'dialog.dart' show escapesDialogAbove, insideDialogAbove;
import 'portal.dart';
import 'shortcuts.dart'
    show SdkShortcutHost, appleShortcuts, shortcutAnchorActive;
import 'disclosure_panel.dart' show waitForExitMotion, waitForElementMotion;
import 'document_scroll_lock.dart';
import 'viewport.dart'
    show PopupKeyboardViewport, focusSheetFieldOnTouch, isIOS;
import 'controller_view.dart';
import 'dom_tree.dart'
    show
        canUsePopupTrigger,
        composedClosest,
        isPopupFormSubmitter,
        submitPopupForm;
import 'primitive.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

class SdkMenu extends StatefulComponent {
  const SdkMenu({
    super.key,
    required this.id,
    this.container,
    required this.label,
    this.contentLabel,
    required this.controller,
    this.payload,
    this.backLabel = 'Back',
    this.triggerShortcut,
    this.triggerTabIndex = 0,
    this.verticalBar = false,
    this.contextTrigger = false,
    this.disabled = false,
    this.focusableWhenDisabled = false,
    this.keepMounted = false,
    this.presentation = PopupPresentation.popover,
    this.pendingAnnouncement = 'Loading',
    this.modality,
    this.modalGroupId,
    this.onOpenChangeComplete,
    this.triggerAttributes = const {},
    this.anchorElement,
    this.anchorSelector,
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
    this.finalFocusSelector,
    this.finalFocusTarget,
    this.shouldRestoreFocus,
    this.observe = true,
    this.triggerChild,
    this.externalTrigger,
  });

  /// The DOM id of an element the app renders, like an [SdkButton]'s, that
  /// opens the menu in place of the built-in trigger. One element can trigger
  /// a menu and a tooltip and be a Button, and an agent sees it as that one
  /// Button.
  final String? externalTrigger;

  /// Registers the menu for agent observation. A typed primitive that hosts
  /// the menu observes it instead.
  final bool observe;

  /// Authored content for the built-in trigger, in place of [label].
  final Component? triggerChild;

  /// Builds a decorative indicator for checkbox and radio items.
  final Component Function(MenuEntry item, bool checked)? indicatorBuilder;
  final bool keepIndicatorMounted;

  /// Keeps the root menu content mounted while closed.
  final bool keepMounted;
  final bool Function()? shouldRestoreFocus;
  final void Function(bool open)? onOpenChangeComplete;
  final String? container;
  final Object? payload;

  /// Accessible name for the menu panel, with depth zero for the root.
  final String? Function(int depth)? contentLabel;
  final String id, label, backLabel, pendingAnnouncement;
  final String? triggerShortcut;
  final int triggerTabIndex;
  final bool verticalBar, contextTrigger, disabled, focusableWhenDisabled;
  final PopupPresentation presentation;
  final MenuModality? modality;
  final String? modalGroupId;
  final Map<String, String> triggerAttributes;

  /// Optional placement anchor for the root popover.
  final web.HTMLElement? Function()? anchorElement;
  final String? anchorSelector;

  /// Root menu bounds in browser viewport coordinates (CSS pixels).
  final AnchorBox? Function()? anchorBounds;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset, collisionPadding, arrowPadding;
  final Component? Function(int depth)? arrowBuilder;
  final Component Function(MenuEntry item, bool active, bool checked)?
  itemBuilder;

  /// Whether the SDK restores focus after dismissal.
  final bool returnFocus;
  final String? finalFocusSelector;
  final PopupFocusTarget? finalFocusTarget;
  final SdkMenuController controller;
  @override
  State<SdkMenu> createState() => _Menu();
}

void Function()? _bindMenuTrigger(
  SdkMenuController c,
  String? keys,
  String menuId,
  web.Element? Function() element,
  MenuTriggerTarget Function() target,
) {
  if (!kIsWeb || keys == null || keys.isEmpty) return null;
  return c.registerShortcutTrigger(
    keys,
    owner: menuId,
    target: target,
    available: () {
      final node = element();
      if (node == null || !canUsePopupTrigger(node)) return false;
      if (shortcutAnchorActive(node)) return true;
      final layer = web.document.getElementById('$menuId-layer');
      return c.open &&
          c.activeTrigger == node.id &&
          layer != null &&
          shortcutAnchorActive(layer);
    },
  );
}

class _MenuTriggerPressBinding {
  void Function()? _detach;
  bool _suppressClick = false;

  void dispose() {
    _detach?.call();
    _detach = null;
    _suppressClick = false;
  }

  Map<String, void Function(web.Event)> events(
    SdkMenuController c, {
    required String menuId,
    required String triggerId,
    Object? payload,
    bool keepHovered = false,
  }) => {
    'click': (event) {
      final mouse = event as web.MouseEvent;
      final consumed = _suppressClick && mouse.detail != 0;
      _suppressClick = false;
      if (!consumed) {
        InputSource.run(
          event,
          () => c.triggerFrom(
            triggerId,
            payload: payload,
            keepHovered: keepHovered,
          ),
        );
      }
    },
    'pointerdown': (event) {
      final down = event as web.PointerEvent;
      if (down.button != 0 || !down.isPrimary) return;
      dispose();
      if (down.pointerType != 'mouse' && down.pointerType != 'pen') return;
      final trigger = down.currentTarget as web.HTMLElement;
      if (!canUsePopupTrigger(trigger)) return;
      final press = c.pressTrigger(
        triggerId,
        payload: payload,
        source: InputSource.ofEvent(down),
        time: Duration(microseconds: (down.timeStamp * 1000).round()),
        point: popupPointerPosition(down),
      );
      // The browser's default mousedown would move focus back to the button.
      if (c.open && c.activeTrigger == triggerId) down.preventDefault();
      final window = trigger.ownerDocument!.defaultView!;
      final cancel = ((web.PointerEvent event) {
        if (event.pointerId == down.pointerId) dispose();
      }).toJS;
      final up = ((web.PointerEvent event) {
        if (event.pointerId != down.pointerId || event.button != 0) return;
        dispose();
        final path = event.composedPath().toDart;
        final target = path.isNotEmpty && path.first.isA<web.Element>()
            ? path.first as web.Element
            : null;
        final overTrigger = target != null && trigger.contains(target);
        _suppressClick = overTrigger;
        final panel = target == null
            ? null
            : composedClosest(target, '[data-slot=menu-content]');
        final ownPanel = panel?.getAttribute('data-menu-owner') == menuId;
        final row = target == null || !ownPanel
            ? null
            : composedClosest(target, '[data-menu-item]');
        final id = row?.getAttribute('data-menu-item');
        final depth = int.tryParse(
          panel?.getAttribute('data-menu-depth') ?? '',
        );
        final inside =
            target != null &&
            (ownPanel ||
                composedClosest(
                      target,
                      '[data-menu-owner]',
                    )?.getAttribute('data-menu-owner') ==
                    menuId ||
                composedClosest(target, '[data-slot=menu-root]')?.id == menuId);
        press?.release(
          input: InputSource.actionInput(event),
          time: Duration(microseconds: (event.timeStamp * 1000).round()),
          point: popupPointerPosition(event),
          overTrigger: overTrigger,
          insideMenu: inside,
          item: id == null || depth == null ? null : (depth: depth, id: id),
        );
      }).toJS;
      window.addEventListener('pointerup', up, true.toJS);
      window.addEventListener('pointercancel', cancel, true.toJS);
      _detach = () {
        window.removeEventListener('pointerup', up, true.toJS);
        window.removeEventListener('pointercancel', cancel, true.toJS);
      };
      // Pen input can capture the pointer implicitly on the trigger.
      if (trigger.hasPointerCapture(down.pointerId)) {
        trigger.releasePointerCapture(down.pointerId);
      }
    },
  };
}

class _Menu extends State<SdkMenu> {
  late final focusRecovery = PopupFocusRecovery(
    () => c.open,
    (panel) =>
        panel.querySelector('[role^=menuitem]:not([aria-disabled=true])')
            as web.HTMLElement?,
  );
  final input = InputSource();
  final triggerPress = _MenuTriggerPressBinding();
  late MenuPointer pointer;
  late void Function() detachView;
  final shortcuts = SdkShortcutRegistry();
  void Function()? unregisterShortcuts, unregisterTriggerKey;
  void bindTriggerKey() {
    unregisterTriggerKey?.call();
    unregisterTriggerKey = _bindMenuTrigger(
      c,
      component.triggerShortcut,
      component.id,
      () => component.disabled ? null : web.document.getElementById(triggerId),
      () {
        point = null;
        return (key: triggerId, payload: component.payload);
      },
    );
  }

  // A typed primitive that hosts the menu reads its trigger from the
  // controller.
  void Function()? unregisterTrigger;
  void bindTrigger() {
    unregisterTrigger?.call();
    unregisterTrigger = component.observe
        ? null
        : c.registerAgentTrigger(agentTrigger, owner: component.id);
  }

  Iterable<web.Element> shortcutAnchors() sync* {
    if (c.open) yield* panels.where(canUsePopupTrigger);
    final primary = web.document.getElementById(triggerId);
    if (primary != null && !component.disabled && canUsePopupTrigger(primary)) {
      yield primary;
    }
    for (final key
        in c
            .mountedTriggerAnchors(owner: component.id)
            .whereType<GlobalNodeKey<web.HTMLElement>>()) {
      final node = key.currentNode;
      if (node != null && canUsePopupTrigger(node)) yield node;
    }
  }

  final observationRoot = GlobalNodeKey<web.HTMLElement>();
  final observation = ValueObservationBinding<bool>();
  final marks = ItemMarks();

  // The marks of the entries an agent presses, with those of the submenus
  // each is in and of the radio item it takes the place of.
  Future<AgentItemMarks> readMarks(Set<String> values, String? region) =>
      marks.read({
        for (final value in values)
          value: [
            for (final entry in c.agentPressed(value))
              if (entry.kind != MenuEntryKind.group)
                (
                  element: web.document.getElementById(entryId(entry.id)),
                  build: () => entryCopy(entry),
                ),
          ],
      }, region: region);

  Component? entryCopy(MenuEntry entry) {
    final checked = c.checked(entry);
    final item = component.itemBuilder?.call(entry, false, checked);
    final indicator =
        const {MenuEntryKind.checkbox, MenuEntryKind.radio}.contains(entry.kind)
        ? component.indicatorBuilder?.call(entry, checked)
        : null;
    return item == null && indicator == null
        ? null
        : Component.fragment([?item, ?indicator]);
  }

  SdkMenuController get c => component.controller;
  String get activeId =>
      c.activeTrigger is String ? c.activeTrigger as String : triggerId;

  /// When it last opened, by [PopupFocusOrder].
  int openOrder = 0;

  /// Focus moving into a dialog an item's running action opened, like one
  /// asking to confirm, stays in the menu's layer: the menu waits for the
  /// answer.
  bool intoDialogAbove(web.EventTarget? target) =>
      c.acting && insideDialogAbove(openOrder, target);

  bool belongs(web.EventTarget? target) =>
      target != null &&
      target.isA<web.Element>() &&
      (target as web.Element)
              .closest('[data-menu-owner]')
              ?.getAttribute('data-menu-owner') ==
          component.id;
  String get triggerId =>
      component.externalTrigger ?? '${component.id}-trigger';
  MenuAgentTrigger? agentTrigger() {
    if (!kIsWeb ||
        component.disabled ||
        !canUsePopupTrigger(web.document.getElementById(triggerId))) {
      return null;
    }
    return (key: triggerId, payload: component.payload);
  }

  String entryId(String id) =>
      '${component.id}-entry-${Uri.encodeComponent(id)}';

  bool canRestoreFocus(String opener) {
    final active = web.document.activeElement;
    if (active == null || active == web.document.body || active.id == opener) {
      return true;
    }
    final panel = composedClosest(active, '[data-slot=menu-content]');
    return panel?.getAttribute('data-menu-owner') == component.id;
  }

  final returnPath = PopupReturnPath();
  void restoreMenuFocus(String id) {
    if (!component.returnFocus) return;
    final selector = component.finalFocusSelector;
    final chosen = selector == null
        ? null
        : web.document.querySelector(selector) as web.HTMLElement?;
    PopupFocusOrigin.restore(
      chosen: chosen,
      resolveChosen: component.finalFocusTarget?.call,
      path: returnPath,
      fallback: web.document.getElementById(id) as web.HTMLElement?,
    );
  }

  final modalLayer = DialogLayer();
  web.Element? get modalGroup => component.modalGroupId == null
      ? null
      : web.document.getElementById(component.modalGroupId!);
  bool get groupHasOpenMenu =>
      modalGroup?.querySelector('[data-slot=menu-root][data-open]') != null;
  final scrollLock = DocumentScrollLock();
  late final keyboard = PopupKeyboardViewport(
    () => setState(() {}),
    sheet: () => sheet && c.open
        ? web.document.getElementById(popupId(c.path.length))
        : null,
  );
  final rootPanelKey = GlobalKey();
  List<Component> visiblePanels = const [];
  bool exiting = false;
  int revision = 0;
  // Android's back gesture closes the open submenu, then the menu, like
  // Escape.
  final back = PopupBack();
  void syncBack() {
    if (!mounted) return;
    back.update(
      c.open ? panels.firstOrNull : null,
      (e) => InputSource.run(e, () {
        if (!c.back()) c.setOpen(false, reason: MenuReason.back);
      }),
    );
  }

  List<web.HTMLElement> get panels {
    final nodes = web.document.querySelectorAll('[data-slot="menu-content"]');
    return [
      for (var i = 0; i < nodes.length; i++)
        if (nodes.item(i) case final web.HTMLElement panel
            when panel.getAttribute('data-menu-owner') == component.id)
          panel,
    ];
  }

  void beginTransition(bool open, {String? restoreId}) {
    if (!open) focusRecovery.update(null);
    final version = ++revision;
    final preserveMovedFocus = c.closeReason == MenuReason.item;
    exiting = false;
    if (open) {
      PopupFocusOrder.opened();
      openOrder = PopupFocusOrder.current;
      modalLayer.finishExit();
      for (final panel in panels) {
        panel.removeAttribute('inert');
        panel.removeAttribute('data-closed');
        panel.setAttribute('data-open', '');
      }
      context.binding.addPostFrameCallback(() async {
        if (!mounted || revision != version || !c.open) return;
        returnPath.remember(
          web.document.getElementById(activeId) as web.HTMLElement?,
        );
        position();
        await Future.wait(panels.map(waitForElementMotion));
        if (mounted && revision == version && c.open) {
          component.onOpenChangeComplete?.call(true);
        }
      });
    } else {
      final owner = c;
      final focusOrder = PopupFocusOrder.current;
      final closing = panels;
      for (final panel in closing) {
        panel.removeAttribute('data-open');
        panel.setAttribute('data-closed', '');
        panel.setAttribute('inert', '');
      }
      final motions = closing.map(waitForExitMotion).nonNulls.toList();
      exiting = motions.isNotEmpty;
      final layer =
          web.document.getElementById(layerId) as web.HTMLDialogElement?;
      if (layer != null && layer.open) {
        modalLayer.close(layer, animate: exiting);
        if (modalLayer.showingExit) {
          motions.addAll(closing.map(waitForExitMotion).nonNulls);
        }
      }
      if (restoreId != null) {
        PopupFocusOrder.restore(context, focusOrder, () {
          if (mounted &&
              owner == c &&
              revision == version &&
              !c.open &&
              !groupHasOpenMenu &&
              (!preserveMovedFocus || canRestoreFocus(restoreId))) {
            restoreMenuFocus(restoreId);
          }
        });
      }
      Future.wait(motions).then((_) {
        if (!mounted || revision != version || c.open) return;
        scrollLock.release();
        modalLayer.release();
        setState(() {
          exiting = false;
          visiblePanels = const [];
        });
        component.onOpenChangeComplete?.call(false);
      });
    }
  }

  bool wasOpen = false, returnFocus = true;
  late final outside = ((web.Event e) {
    final target = e.target;
    if (!c.open ||
        belongs(target) ||
        (target != null &&
            target.isA<web.Element>() &&
            (modalGroup?.contains(target as web.Element) == true ||
                DialogLayer.isPersistent(target)))) {
      return;
    }
    final el = web.document.getElementById(component.id);
    if (el != null && !el.contains(e.target as web.Node)) {
      if (modality != MenuModality.nonmodal) {
        e.preventDefault();
        e.stopPropagation();
      }
      // Pressing a focusable control leaves focus there; pressing blank space
      // returns focus to the menu's trigger.
      final pressedFocusable =
          target != null &&
          target.isA<web.Element>() &&
          (target as web.Element).closest(FocusableDescendants.focusables) !=
              null;
      InputSource.run(
        e,
        () => dismiss(MenuReason.outside, restore: !pressedFocusable),
      );
    }
  }).toJS;
  AnchorBox? point;
  final _anchors = <int, PopupAnchorWatch>{};

  void _clearAnchors({int from = 0}) {
    for (final depth
        in _anchors.keys.where((depth) => depth >= from).toList()) {
      _anchors.remove(depth)!.clear();
    }
  }

  PopupAnchorWatch _watchAnchor(int depth) => _anchors.putIfAbsent(
    depth,
    () => PopupAnchorWatch(position, () {
      if (!c.open) return;
      if (depth == 0) {
        dismiss(MenuReason.anchorHidden);
      } else {
        while (c.path.length >= depth) {
          c.back();
        }
      }
    }),
  );
  double? touchY;
  bool sheet = false;
  void resolvePresentation() {
    sheet = !component.contextTrigger && component.presentation.resolvesToSheet;
  }

  MenuModality get modality =>
      component.modality ?? (sheet ? MenuModality.modal : MenuModality.pointer);
  String get layerId => '${component.id}-layer';
  String popupId(int depth) =>
      depth == 0 ? '${component.id}-popup' : '${component.id}-popup-$depth';

  web.Element? rootAnchor(web.Element panel) {
    final element = component.anchorElement?.call();
    if (element != null) return element;
    final selector = component.anchorSelector;
    if (selector == null) return web.document.getElementById(activeId);
    return popupContentAnchor(panel, selector);
  }

  void position() {
    if (!mounted || !c.open) return;
    focusRecovery.update(
      web.document.getElementById(popupId(c.path.length)) as web.HTMLElement?,
    );
    for (final panel in panels) {
      returnPath.bind(panel);
      PopupFocusOrder.mark(panel, openOrder);
    }
    final layer =
        web.document.getElementById(layerId) as web.HTMLDialogElement?;
    scrollLock.update(layer != null, modal: layer);
    if (layer != null && !layer.open) {
      modalLayer.show(layer, [?modalGroup]);
    }
    _clearAnchors(from: sheet ? 0 : c.path.length + 1);
    if (sheet) return;
    final viewport = popupViewport();
    for (var depth = 0; depth <= c.path.length; depth++) {
      final el =
          web.document.getElementById(popupId(depth)) as web.HTMLElement?;
      if (el == null) continue;
      final virtual = depth == 0
          ? c.anchor ??
                (c.activeTrigger == triggerId ? point : null) ??
                component.anchorBounds?.call()
          : null;
      final anchor = depth == 0
          ? rootAnchor(el)
          : web.document.getElementById(entryId(c.path[depth - 1]));
      final watch = _watchAnchor(depth);
      if (virtual != null) watch.clear();
      final bounds = virtual ?? watch.read(anchor);
      if (bounds == null) continue;
      final rtl = web.window.getComputedStyle(anchor ?? el).direction == 'rtl';
      final align = depth == 0 ? component.align : PopupAlign.start;
      final placement = positionPopup(
        el,
        bounds,
        viewport: viewport,
        side: depth == 0 ? component.side : PopupSide.end,
        align: align,
        gap: depth == 0 ? component.gap : 0,
        alignOffset: depth == 0 ? component.alignOffset : 0,
        padding: component.collisionPadding,
        rtl: rtl,
      );
      if (component.arrowBuilder != null) {
        applyPopupArrow(
          el,
          anchor: bounds,
          placement: placement,
          selector: '[data-slot=menu-arrow]',
          padding: component.arrowPadding,
          align: align,
        );
      }
    }
  }

  late final scroll = ((web.Event _) => position()).toJS;
  late final blur = ((web.Event event) {
    if (c.open) {
      InputSource.run(
        event,
        () => c.setOpen(false, reason: MenuReason.windowBlur),
      );
    }
  }).toJS;
  late final resize = ((web.Event _) {
    if (c.open) {
      setState(() {});
      context.binding.addPostFrameCallback(position);
    }
  }).toJS;
  // iOS fires no contextmenu event, so a long touch press opens a context
  // trigger's menu too. A mouse press is left to right-click.
  web.HTMLElement? holdElement;
  void Function()? unbindHold;
  void bindContextHold() {
    if (!mounted) return;
    final el = component.contextTrigger
        ? web.document.getElementById(triggerId) as web.HTMLElement?
        : null;
    if (identical(el, holdElement)) return;
    unbindHold?.call();
    unbindHold = null;
    holdElement = el;
    if (el == null) return;
    unbindHold = bindHold(
      el,
      keys: const [],
      disabled: () => component.disabled || !component.contextTrigger,
      onPress: (details) => details.input == HoldInput.touch,
      onHold: (details, _) {
        final event = details.event as web.PointerEvent;
        InputSource.run(event, () => openContext(event));
        return false;
      },
    );
  }

  void openContext([web.MouseEvent? event]) {
    final at = event == null ? null : popupPointerPosition(event);
    point = at == null ? null : (x: at.x, y: at.y, width: 0, height: 0);
    if (!c.triggerFrom(
      triggerId,
      payload: component.payload,
      toggle: false,
      reason: MenuReason.contextTrigger,
    )) {
      position();
    }
  }

  void dismiss(MenuReason reason, {bool restore = false}) {
    returnFocus = restore;
    c.setOpen(false, reason: reason);
    returnFocus = true;
  }

  int focusRevision = -1;
  ({String? entry, int depth, Object? opener, int request})? previousAddress;
  void update() {
    final request = c.focusRevision;
    final target = request != focusRevision ? c.openingFocus : null;
    focusRevision = request;
    if (!wasOpen && c.open) {
      resolvePresentation();
      if (kIsWeb) returnPath.open(preferBefore: c.activeTrigger == null);
    }
    if (kIsWeb && c.open) {
      returnPath.remember(
        web.document.getElementById(activeId) as web.HTMLElement?,
      );
    }
    if (kIsWeb && wasOpen && !c.open) returnPath.close();
    final address = c.open
        ? (
            entry: c.active,
            depth: c.path.length,
            opener: c.activeTrigger,
            request: request,
          )
        : null;
    final moveFocus = address != previousAddress;
    previousAddress = address;
    final restore =
        wasOpen &&
        !c.open &&
        c.restoreFocusOnClose &&
        (!kIsWeb || canRestoreFocus(activeId)) &&
        returnFocus &&
        (component.shouldRestoreFocus?.call() ?? true);
    final opener = activeId;
    if (!c.open) _clearAnchors();
    if (kIsWeb && wasOpen != c.open) {
      beginTransition(c.open, restoreId: restore ? opener : null);
    }
    wasOpen = c.open;
    setState(() {});
    if (kIsWeb) {
      context.binding.addPostFrameCallback(() {
        if (!mounted || !c.open || request != c.focusRevision) return;
        position();
        if (!moveFocus ||
            target == MenuFocus.none ||
            c.active == null && c.openingFocus == MenuFocus.none) {
          return;
        }
        final id = c.active == null || target == MenuFocus.popup
            ? popupId(c.path.length)
            : entryId(c.active!);
        (web.document.getElementById(id) as web.HTMLElement?)?.focus();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    detachView = c.attachView();
    pointer = MenuPointer(c);
    wasOpen = c.open;
    if (wasOpen || component.keepMounted) resolvePresentation();
    if (rendersOnClient(context)) c.addListener(update);
    if (kIsWeb) {
      input.attach();
      bindTriggerKey();
      bindTrigger();
      unregisterShortcuts = c.registerShortcuts(shortcuts, owner: component.id);
      web.document.addEventListener('pointerdown', outside, true.toJS);
      web.document.addEventListener('scroll', scroll, true.toJS);
      web.window.addEventListener('resize', resize);
      web.window.addEventListener('blur', blur);
      watchPopupViewport(resize, active: true);
      if (c.open) {
        returnPath.open(preferBefore: true);
        beginTransition(true);
      }
    }
  }

  @override
  void didUpdateComponent(SdkMenu old) {
    super.didUpdateComponent(old);
    if (kIsWeb && c.open) context.binding.addPostFrameCallback(position);
    if (old.controller != c ||
        old.id != component.id ||
        old.triggerShortcut != component.triggerShortcut) {
      bindTriggerKey();
    }
    if (kIsWeb &&
        (old.controller != c ||
            old.id != component.id ||
            old.observe != component.observe)) {
      bindTrigger();
    }
    if (kIsWeb && (old.controller != c || old.id != component.id)) {
      unregisterShortcuts?.call();
      unregisterShortcuts = c.registerShortcuts(shortcuts, owner: component.id);
    }
    if (old.controller != c ||
        old.id != component.id ||
        old.disabled != component.disabled ||
        old.contextTrigger != component.contextTrigger) {
      triggerPress.dispose();
    }
    if (old.controller != c) {
      detachView();
      detachView = c.attachView();
      pointer.dispose();
      pointer = MenuPointer(c);
      old.controller.removeListener(update);
      if (rendersOnClient(context)) c.addListener(update);
      wasOpen = c.open;
      if (wasOpen) {
        if (kIsWeb) {
          PopupFocusOrder.opened();
          openOrder = PopupFocusOrder.current;
        }
        resolvePresentation();
      }
    }
  }

  @override
  void dispose() {
    focusRecovery.update(null);
    back.update(null, (_) {});
    if (kIsWeb &&
        c.open &&
        component.returnFocus &&
        (component.shouldRestoreFocus?.call() ?? true)) {
      returnPath.restoreOnUnmount(
        selector: component.finalFocusSelector,
        resolveChosen: component.finalFocusTarget?.call,
      );
    }
    returnPath.close();
    keyboard.dispose();
    detachView();
    triggerPress.dispose();
    pointer.dispose();
    unbindHold?.call();
    unregisterShortcuts?.call();
    unregisterTriggerKey?.call();
    unregisterTrigger?.call();
    _clearAnchors();
    scrollLock.release();
    if (kIsWeb) modalLayer.release();
    observation.dispose();
    if (kIsWeb) unbindExternalTrigger();
    c.removeListener(update);
    c.cancelHover();
    if (kIsWeb) {
      input.dispose();
      web.document.removeEventListener('pointerdown', outside, true.toJS);
      web.document.removeEventListener('scroll', scroll, true.toJS);
      web.window.removeEventListener('resize', resize);
      web.window.removeEventListener('blur', blur);
      watchPopupViewport(resize, active: false);
    }
    super.dispose();
  }

  // Items activate through a click, as buttons and links do for Enter and
  // Space, so the item's own click handlers run for keys too and one that
  // prevents the default skips its action. The click reports the key.
  void activateItem(web.KeyboardEvent event) {
    final id = c.active;
    final el = id == null
        ? null
        : web.document.getElementById(entryId(id)) as web.HTMLElement?;
    if (el == null || el.getAttribute('aria-haspopup') == 'menu') {
      c.choose(null, InputSource.actionInput(event));
      return;
    }
    if (el.getAttribute('aria-disabled') == 'true') return;
    InputSource.run(event, () => el.click());
  }

  void key(web.Event event) {
    // A keydown with no key, like the one autofill sends, isn't a key.
    if (!isKeyEvent(event)) return;
    final e = event as web.KeyboardEvent;
    if (e.metaKey || e.ctrlKey || e.altKey || e.isComposing) return;
    if ((e.key == 'Enter' || e.key == ' ') && isPopupFormSubmitter(e)) return;
    final rtl =
        web.window.getComputedStyle(e.currentTarget as web.Element).direction ==
        'rtl';
    switch (e.key) {
      case 'ArrowDown':
      case 'ArrowUp':
        c.move(e.key == 'ArrowDown' ? 1 : -1);
      case 'Home':
      case 'End':
        c.edge(e.key == 'End');
      case 'Escape':
        // A dialog opened above, like an alert an item opened before focus
        // moved into it, takes the key once it reaches the window.
        if (escapesDialogAbove(openOrder, e.target)) return;
        c.escape();
      case 'ArrowLeft':
      case 'ArrowRight':
        if ((e.key == 'ArrowLeft') == rtl) {
          if (!c.enter(c.active ?? '')) return;
        } else if (!c.back()) {
          // In a vertical menubar, the arrow back toward the bar closes the menu.
          if (!component.verticalBar) return;
          c.setOpen(false, reason: MenuReason.escape);
        }
      case 'Enter':
      case ' ':
        if (e.key != ' ' || !c.type(' ')) activateItem(e);
      case 'Tab':
        dismiss(MenuReason.focusOut);
        return;
      default:
        if (!c.type(e.key)) return;
    }
    e.preventDefault();
    e.stopPropagation();
  }

  /// What the trigger does: the built-in one's or the app's element's.
  Map<String, void Function(web.Event)> triggerEvents() {
    return {
      if (!component.disabled && !component.contextTrigger)
        ...triggerPress.events(
          c,
          menuId: component.id,
          triggerId: triggerId,
          payload: component.payload,
          keepHovered: component.modalGroupId != null,
        ),
      if (!component.disabled && component.contextTrigger)
        'contextmenu': (event) {
          event.preventDefault();
          InputSource.run(event, () => openContext(event as web.MouseEvent));
        },
      'keydown': (event) {
        if (component.disabled) return;
        // A keydown with no key, like the one autofill sends, isn't a key.
        if (!isKeyEvent(event)) return;
        final e = event as web.KeyboardEvent;
        if (component.contextTrigger &&
            (e.key == 'ContextMenu' ||
                e.key == 'F10' && e.shiftKey ||
                e.key == 'Enter' ||
                e.key == ' ')) {
          e.preventDefault();
          InputSource.run(e, () => openContext());
          return;
        }
        if (component.verticalBar
            ? ['ArrowRight', 'ArrowLeft'].contains(e.key)
            : ['ArrowDown', 'ArrowUp'].contains(e.key)) {
          e.preventDefault();
          e.stopPropagation();
          InputSource.run(
            e,
            () => c.triggerFrom(
              triggerId,
              payload: component.payload,
              toggle: false,
              reason: MenuReason.trigger,
              last: e.key == 'ArrowUp',
            ),
          );
        }
      },
    };
  }

  web.HTMLElement? externalElement;
  final externalListeners = <String, JSFunction>{};

  /// Whether the menu, and not the app, said that the element is disabled.
  bool externalDisabled = false;

  /// The built-in trigger's state on [SdkMenu.externalTrigger]'s element.
  Map<String, String?> externalAttributes() => {
    if (externalDisabled) 'aria-disabled': component.disabled ? 'true' : null,
    'aria-haspopup': 'menu',
    'aria-expanded': (c.open && activeId == triggerId).toString(),
    'aria-controls': c.open || exiting
        ? popupId(sheet ? c.path.length : 0)
        : null,
    'data-menu-trigger': component.id,
  };

  /// Wires [SdkMenu.externalTrigger]'s element like the built-in trigger.
  void bindExternalTrigger() {
    final id = mounted ? component.externalTrigger : null;
    final el = id == null
        ? null
        : web.document.getElementById(id) as web.HTMLElement?;
    if (el != externalElement) {
      unbindExternalTrigger();
      externalElement = el;
      if (el == null) return;
      for (final type in [
        ...triggerEvents().keys,
        'click',
        'pointerdown',
        'keydown',
        'contextmenu',
      ].toSet()) {
        final listener = ((web.Event event) {
          if (mounted && component.externalTrigger != null) {
            triggerEvents()[type]?.call(event);
          }
        }).toJS;
        externalListeners[type] = listener;
        el.addEventListener(type, listener);
      }
    }
    if (el == null) return;
    if (component.disabled && el.getAttribute('aria-disabled') != 'true') {
      externalDisabled = true;
    }
    for (final MapEntry(:key, :value) in externalAttributes().entries) {
      if (value == null) {
        el.removeAttribute(key);
      } else {
        el.setAttribute(key, value);
      }
    }
    if (!component.disabled) externalDisabled = false;
  }

  void unbindExternalTrigger() {
    final old = externalElement;
    if (old == null) return;
    externalListeners.forEach(
      (type, listener) => old.removeEventListener(type, listener),
    );
    externalListeners.clear();
    for (final key in externalAttributes().keys) {
      old.removeAttribute(key);
    }
    externalDisabled = false;
    externalElement = null;
  }

  @override
  Component build(BuildContext context) {
    if (kIsWeb) {
      keyboard.update(sheet && (c.open || exiting || component.keepMounted));
      context.binding.addPostFrameCallback(syncBack);
      context.binding.addPostFrameCallback(bindContextHold);
      context.binding.addPostFrameCallback(bindExternalTrigger);
    }
    // The trigger an agent's Button shares, so it counts as one button.
    observation.trigger = () =>
        kIsWeb ? web.document.getElementById(triggerId) : null;
    if (kIsWeb) {
      // A typed primitive that hosts the menu reads the marks here too.
      final host = component.observe ? null : menuPrimitive.maybeOf(context);
      final ObservationPlacement? reader = component.observe
          ? observation
          : host != null && identical(host.api.controller, c)
          ? host
          : null;
      reader?.readItemMarks = (values) =>
          readMarks(values, reader.surroundingConfirm?.call());
    }
    c.bindObservation(
      observation,
      component.observe
          ? SdkObservationScope.of(
              context,
              placement: observation,
              attributes: component.triggerAttributes,
            )
          : null,
      label: component.label,
      resolveRow: () {
        if (!kIsWeb) return null;
        final triggers = [
          ?web.document.getElementById(triggerId),
          ...c
              .mountedTriggerAnchors(owner: component.id)
              .whereType<GlobalNodeKey<web.HTMLElement>>()
              .map((key) => key.currentNode)
              .nonNulls,
        ];
        return popupObservationRow(
          observationRoot.currentNode,
          triggers,
          active: c.open && c.activeTrigger is String
              ? triggers.where((node) => node.id == c.activeTrigger).firstOrNull
              : null,
          contents: panels,
        );
      },
      resolveSections: () =>
          nativeObservationSections(observationRoot.currentNode),
      primaryTrigger: agentTrigger,
      triggerOwner: component.id,
      onAgentOpen: () => point = null,
    );
    if (c.open || component.keepMounted && !exiting) visiblePanels = contents();
    return div(
      key: observationRoot,
      id: component.id,
      attributes: {
        'data-slot': 'menu-root',
        if (c.open) 'data-open': '',
        'style': 'position:relative;display:inline-block',
      },
      events: {
        'focusout': (event) {
          final next = (event as web.FocusEvent).relatedTarget;
          if (c.open &&
              next != null &&
              !belongs(next) &&
              !intoDialogAbove(next) &&
              !DialogLayer.isPersistent(next) &&
              !(event.currentTarget as web.Element).contains(
                next as web.Node,
              )) {
            InputSource.run(event, () => dismiss(MenuReason.focusOut));
          }
        },
      },
      [
        marks.copies,
        SdkShortcutHost(registry: shortcuts, anchors: shortcutAnchors),
        if (component.externalTrigger == null)
          button(
            id: triggerId,
            type: ButtonType.button,
            disabled: component.disabled && !component.focusableWhenDisabled,
            attributes: {
              'aria-haspopup': 'menu',
              if (component.triggerShortcut case final keys?
                  when keys.isNotEmpty)
                'aria-keyshortcuts': ariaKeyshortcuts(
                  keys,
                  apple: appleShortcuts,
                ),
              'aria-expanded': (c.open && activeId == triggerId).toString(),
              // Still the content's controller while an animated close
              // keeps it in the page, as upstream's mounted content.
              if (c.open || exiting)
                'aria-controls': popupId(sheet ? c.path.length : 0),
              // A native button is a tab stop of its own.
              if (component.triggerTabIndex != 0)
                'tabindex': '${component.triggerTabIndex}',
              ...component.triggerAttributes,
              if (component.disabled) ...{
                'aria-disabled': 'true',
                'data-disabled': '',
              },
            },
            events: triggerEvents(),
            [component.triggerChild ?? .text(component.label)],
          ),
        SdkPortal(
          container: component.container,
          onMount: position,
          child: Component.fragment([
            if (c.open || exiting || component.keepMounted)
              if (modality == MenuModality.modal)
                Component.element(
                  tag: 'dialog',
                  id: layerId,
                  attributes: {
                    'aria-label': component.label,
                    if (modalLayer.usesPopover) 'popover': 'manual',
                    if (modalLayer.showingExit) 'inert': '',
                    if (kIsWeb &&
                        web.document
                                .getElementById(layerId)
                                ?.hasAttribute('open') ==
                            true)
                      'open': '',
                    'style':
                        'position:fixed;inset:0;width:100%;height:100%;max-width:none;max-height:none;box-sizing:border-box;border:0;padding:0;background:transparent;${component.modalGroupId == null ? '' : 'pointer-events:none'}',
                  },
                  events: {
                    'cancel': (e) {
                      e.preventDefault();
                      if (!c.back()) {
                        InputSource.run(
                          e,
                          () => c.setOpen(false, reason: MenuReason.escape),
                        );
                      }
                    },
                    'pointerdown': (e) {
                      if (e.target == e.currentTarget) {
                        InputSource.run(
                          e,
                          () => c.setOpen(false, reason: MenuReason.outside),
                        );
                      }
                    },
                  },
                  children: visiblePanels,
                )
              else
                ...visiblePanels,
          ]),
        ),
      ],
    );
  }

  List<Component> contents() => [
    for (var depth = 0; depth <= c.path.length; depth++)
      if (!sheet ||
          depth == c.path.length ||
          depth == 0 && component.keepMounted)
        _MenuPanelName(
          key: depth == 0 ? rootPanelKey : ValueKey(popupId(depth)),
          label: component.contentLabel?.call(depth),
          trigger: depth == 0
              ? (component.contextTrigger && activeId == triggerId
                    ? null
                    : activeId)
              : (sheet ? null : entryId(c.path[depth - 1])),
          fallback: depth == 0
              ? component.label
              : c
                    .itemsAt(depth - 1)
                    .firstWhere((item) => item.id == c.path[depth - 1])
                    .label,
          builder: (node, name) => panel(depth, node, name),
        ),
    if (c.open)
      span(
        attributes: {
          'role': 'status',
          'style': 'position:absolute;clip-path:inset(50%);width:1px;height:1px;overflow:hidden',
        },
        [.text(c.announcePending ? component.pendingAnnouncement : '')],
      ),
  ];

  Component panel(
    int depth,
    GlobalNodeKey<web.HTMLElement> node,
    Map<String, String> name,
  ) => div(
    key: node,
    id: popupId(depth),
    attributes: {
      'role': 'menu',
      ...name,
      if (keyboard.covered) 'data-keyboard': '',
      'style': sheet
          ? '${keyboard.sheetCss}position:fixed;bottom:var(--keyboard-inset,0px);left:0;right:0;max-height:var(--visual-viewport-height,100dvh);overflow:auto'
          : 'position:fixed;max-height:calc(100dvh - 8px);overflow:auto;pointer-events:auto',
      'data-presentation': sheet ? 'sheet' : 'popover',
      'tabindex': '-1',
      'data-slot': 'menu-content',
      'data-menu-depth': '$depth',
      'data-menu-owner': component.id,
      if (c.open && (!sheet || depth == c.path.length))
        'data-open': ''
      else ...{
        'data-closed': '',
        'inert': '',
        if (!exiting) 'hidden': '',
      },
    },
    events: {
      if (c.open)
        'submit': (event) => InputSource.run(
          event,
          () => submitPopupForm<String>(event, (value) {
            if (depth == 0) {
              c.close(value: value, reason: MenuReason.closePress);
            } else if (depth <= c.path.length) {
              c.address(depth - 1, c.path[depth - 1], focusOnly: true);
            }
          }),
        ),
      if (component.container != null)
        'focusout': (event) {
          final next = (event as web.FocusEvent).relatedTarget;
          if (c.open &&
              next != null &&
              !belongs(next) &&
              !intoDialogAbove(next) &&
              !DialogLayer.isPersistent(next) &&
              web.document
                      .getElementById(component.id)
                      ?.contains(next as web.Node) !=
                  true) {
            InputSource.run(event, () => dismiss(MenuReason.focusOut));
          }
        },
      'keydown': (event) => InputSource.run(event, () => key(event)),
      'pointerenter': (event) {
        if ((event as web.PointerEvent).pointerType != 'touch') {
          pointer.enterPanel(depth);
        }
      },
      'pointermove': (event) {
        final e = event as web.PointerEvent;
        if (e.pointerType != 'touch') pointer.track(popupPointerPosition(e));
      },
      'pointerleave': (event) {
        final position = popupPointerPosition(event as web.PointerEvent);
        if (!pointer.stationary(position)) c.cancelHover();
      },
      if (sheet)
        'touchstart': (event) {
          final e = event as web.TouchEvent;
          touchY = e.touches.item(0)?.clientY.toDouble();
        },
      if (sheet)
        'touchend': (event) {
          final e = event as web.TouchEvent;
          final start = touchY, end = e.changedTouches.item(0)?.clientY;
          touchY = null;
          if (start != null &&
              end != null &&
              dismissSheetDrag(
                end - start,
                (e.currentTarget as web.Element).getBoundingClientRect().height,
              )) {
            InputSource.run(
              event,
              () => c.setOpen(false, reason: MenuReason.swipe),
            );
          } else if (c.open && isIOS) {
            focusSheetFieldOnTouch(event);
          }
        },
    },
    [
      if (!sheet)
        if (component.arrowBuilder?.call(depth) case final arrow?)
          span(
            attributes: {
              'data-slot': 'menu-arrow',
              'aria-hidden': 'true',
              'style': 'position:absolute;pointer-events:none',
            },
            [arrow],
          ),
      if (sheet && depth > 0)
        button(
          type: ButtonType.button,
          attributes: {'role': 'menuitem', 'tabindex': '-1'},
          onClick: c.back,
          [.text(component.backLabel)],
        ),
      for (final entry in c.entriesAt(depth)) menuEntry(entry, depth),
    ],
  );
  Component menuEntry(MenuEntry e, int depth) {
    if (e.kind == MenuEntryKind.separator) {
      return div(
        attributes: {'role': 'separator', 'aria-orientation': 'horizontal'},
        [],
      );
    }
    if (e.kind == MenuEntryKind.group) {
      final labelId = '${component.id}-label-${Uri.encodeComponent(e.id)}';
      return div(
        attributes: {
          'data-slot': e is MenuRadioGroup ? 'menu-radio-group' : 'menu-group',
          'role': 'group',
          if (e.label.isNotEmpty) 'aria-labelledby': labelId,
        },
        [
          if (e.label.isNotEmpty)
            div(
              id: labelId,
              attributes: {'data-slot': 'menu-group-label'},
              [.text(e.label)],
            ),
          for (final child in e.children) menuEntry(child, depth),
        ],
      );
    }
    final id = e.id;
    final checkable =
        e.kind == MenuEntryKind.checkbox || e.kind == MenuEntryKind.radio;
    final checked = c.checked(e);
    return div(
      id: entryId(id),
      attributes: {
        'data-slot': 'menu-item',
        'data-menu-item': e.id,
        if (e.shortcut case final keys? when keys.isNotEmpty)
          'aria-keyshortcuts': ariaKeyshortcuts(keys, apple: appleShortcuts),
        if (component.itemBuilder != null) 'aria-label': e.label,
        'role': switch (e.kind) {
          MenuEntryKind.radio => 'menuitemradio',
          MenuEntryKind.checkbox => 'menuitemcheckbox',
          _ => 'menuitem',
        },
        'tabindex': '-1',
        'aria-disabled': (e.disabled || c.pending(e.id)).toString(),
        if (e.disabled) 'data-disabled': '',
        if (checkable) ...{
          'aria-checked': checked.toString(),
          if (checked) 'data-checked': '' else 'data-unchecked': '',
        },
        if (e.kind == MenuEntryKind.submenu) 'aria-haspopup': 'menu',
        if (e.kind == MenuEntryKind.submenu)
          'aria-expanded': c.path.contains(e.id).toString(),
        if (c.path.contains(e.id)) 'aria-controls': popupId(depth + 1),
        if (c.active == e.id || c.path.contains(e.id)) 'data-highlighted': '',
        if (c.pending(e.id)) ...{'aria-busy': 'true', 'data-pending': ''},
        if (e.destructive) 'data-destructive': '',
        if (c.error(e.id) != null) 'data-error': '',
      },
      events: {
        'pointermove': (event) {
          final e = event as web.PointerEvent;
          // An app that canceled the move keeps the highlight where it was.
          if (e.pointerType == 'touch' || e.defaultPrevented) return;
          final child = pointer.crossing
              ? web.document
                    .getElementById(popupId(depth + 1))
                    ?.getBoundingClientRect()
              : null;
          pointer.move(
            depth,
            id,
            popupPointerPosition(e),
            childPanel: child == null
                ? null
                : (
                    x: child.left,
                    y: child.top,
                    width: child.width,
                    height: child.height,
                  ),
            sheet: sheet,
          );
        },
        'pointerleave': (event) {
          final e = event as web.PointerEvent;
          if (e.pointerType != 'touch') {
            pointer.leave(depth, id, popupPointerPosition(e));
          }
        },
        'click': (event) => InputSource.run(event, () {
          // A click handler of the app's that prevents the default skips it.
          if (event.defaultPrevented) return;
          if (!isPopupFormSubmitter(event) && c.address(depth, e.id)) {
            c.choose(e.id, InputSource.actionInput(event));
          }
        }),
      },
      [
        component.itemBuilder?.call(e, c.active == e.id, checked) ??
            Component.text(e.label),
        if (component.indicatorBuilder case final builder? when checkable)
          ChoiceIndicator(
            slot: 'menu-item-indicator',
            checked: checked,
            disabled: e.disabled,
            child: checked || component.keepIndicatorMounted
                ? builder(e, checked)
                : null,
          ),
        if (e.shortcut case final keys? when keys.isNotEmpty)
          span(
            attributes: {'data-slot': 'menu-shortcut', 'aria-hidden': 'true'},
            [Component.text(formatShortcut(keys, apple: appleShortcuts))],
          ),
      ],
    );
  }
}

// Keep the panel's name in sync when an author edits its DOM while open.
class _MenuPanelName extends StatefulComponent {
  const _MenuPanelName({
    super.key,
    required this.label,
    required this.trigger,
    required this.fallback,
    required this.builder,
  });
  final String? label, trigger;
  final String fallback;
  final Component Function(GlobalNodeKey<web.HTMLElement>, Map<String, String>)
  builder;

  @override
  State<_MenuPanelName> createState() => _MenuPanelNameState();
}

class _MenuPanelNameState extends State<_MenuPanelName> {
  final node = GlobalNodeKey<web.HTMLElement>();
  web.MutationObserver? observer;
  String? externalLabel, renderedLabel;

  void readLabel() {
    final el = node.currentNode;
    if (el == null) return;
    final live = el.getAttribute('aria-label');
    if (live != renderedLabel) externalLabel = live;
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      context.binding.addPostFrameCallback(() {
        final el = node.currentNode;
        if (!mounted || el == null) return;
        observer =
            web.MutationObserver(
              (() {
                if (!mounted ||
                    el.getAttribute('aria-label') == renderedLabel) {
                  return;
                }
                readLabel();
                renderedLabel = resolvedLabel;
                if (renderedLabel case final name?) {
                  el.removeAttribute('aria-labelledby');
                  if (el.getAttribute('aria-label') != name) {
                    el.setAttribute('aria-label', name);
                  }
                } else if (component.trigger case final id?) {
                  el.setAttribute('aria-labelledby', id);
                }
              }).toJS,
            )..observe(
              el,
              web.MutationObserverInit(
                attributeFilter: ['aria-label'.toJS].toJS,
              ),
            );
      });
    }
  }

  @override
  void dispose() {
    observer?.disconnect();
    super.dispose();
  }

  String? get resolvedLabel =>
      component.label ??
      externalLabel ??
      (component.trigger == null ? component.fallback : null);

  @override
  Component build(BuildContext context) {
    if (kIsWeb) readLabel();
    renderedLabel = resolvedLabel;
    return component.builder(node, {
      if (renderedLabel case final name?)
        'aria-label': name
      else if (component.trigger case final id?)
        'aria-labelledby': id,
    });
  }
}

class SdkMenuTrigger extends StatefulComponent {
  const SdkMenuTrigger({
    super.key,
    required this.id,
    required this.menuId,
    required this.controller,
    required this.child,
    this.payload,
    this.shortcut,
    this.disabled = false,
    this.focusableWhenDisabled = false,
    this.tag = 'button',
    this.href,
  });
  final String id, menuId;
  final Object? payload;
  final String? shortcut;
  final bool disabled, focusableWhenDisabled;
  final SdkMenuController controller;
  final Component child;

  /// The element the trigger renders as. A native `button` or a link (`a`
  /// with [href]) keeps its own role and tab stop. Any other element, like a
  /// `span`, becomes a button people can tab to and press with Enter or
  /// Space, and leaves the tab order while [disabled].
  final String tag;
  final String? href;
  @override
  State<SdkMenuTrigger> createState() => _MenuTriggerState();
}

class _MenuTriggerState extends State<SdkMenuTrigger> {
  final triggerPress = _MenuTriggerPressBinding();
  final node = GlobalNodeKey<web.HTMLElement>();
  void Function()? unregister, unregisterKey;
  void bindKey() {
    unregisterKey?.call();
    unregisterKey = _bindMenuTrigger(
      component.controller,
      component.shortcut,
      component.menuId,
      () => node.currentNode,
      () => (key: component.id, payload: component.payload),
    );
  }

  MenuAgentTrigger? resolve() =>
      kIsWeb && !component.disabled && canUsePopupTrigger(node.currentNode)
      ? (key: component.id, payload: component.payload)
      : null;

  @override
  void initState() {
    super.initState();
    bindKey();
    unregister = component.controller.registerAgentTrigger(
      resolve,
      owner: component.menuId,
      anchor: node,
      key: component.id,
    );
  }

  @override
  void didUpdateComponent(SdkMenuTrigger old) {
    super.didUpdateComponent(old);
    if (old.controller != component.controller ||
        old.menuId != component.menuId ||
        old.id != component.id ||
        old.disabled != component.disabled) {
      triggerPress.dispose();
    }
    if (old.controller != component.controller ||
        old.menuId != component.menuId ||
        old.shortcut != component.shortcut) {
      bindKey();
    }
    if (old.controller == component.controller &&
        old.menuId == component.menuId &&
        old.id == component.id) {
      return;
    }
    unregister?.call();
    unregister = component.controller.registerAgentTrigger(
      resolve,
      owner: component.menuId,
      anchor: node,
      key: component.id,
    );
  }

  @override
  void dispose() {
    triggerPress.dispose();
    unregister?.call();
    unregisterKey?.call();
    super.dispose();
  }

  @override
  Component build(BuildContext context) => ControllerView(
    controller: component.controller,
    builder: () {
      final w = component;
      final expanded = w.controller.open && w.controller.activeTrigger == w.id;
      final native = w.tag == 'button',
          href = w.tag == 'a' ? safeHref(w.href) : null,
          link = href != null,
          custom = !native && !link;
      return Component.element(
        tag: w.tag,
        key: node,
        id: w.id,
        attributes: {
          if (native) 'type': 'button',
          if (native && w.disabled && !w.focusableWhenDisabled) 'disabled': '',
          'href': ?href,
          if (custom) ...{
            'role': 'button',
            'tabindex': w.disabled && !w.focusableWhenDisabled ? '-1' : '0',
          },
          'data-menu-owner': w.menuId,
          if (w.disabled) ...{'aria-disabled': 'true', 'data-disabled': ''},
          'aria-haspopup': 'menu',
          if (w.shortcut case final keys? when keys.isNotEmpty)
            'aria-keyshortcuts': ariaKeyshortcuts(keys, apple: appleShortcuts),
          'aria-expanded': '$expanded',
          if (expanded) 'aria-controls': '${w.menuId}-popup',
        },
        events: {
          if (!w.disabled)
            ...triggerPress.events(
              w.controller,
              menuId: w.menuId,
              triggerId: w.id,
              payload: w.payload,
            ),
          'keydown': (e) {
            if (w.disabled) return;
            // A keydown with no key, like the one autofill sends, isn't a key.
            if (!isKeyEvent(e)) return;
            final key = e as web.KeyboardEvent;
            // Enter and Space press an element that isn't a native button.
            if (custom &&
                e.target == e.currentTarget &&
                (key.key == 'Enter' || key.key == ' ')) {
              key.preventDefault();
              if (key.key == 'Enter' && !key.repeat) {
                (e.currentTarget as web.HTMLElement).click();
              }
              return;
            }
            if (key.key != 'ArrowDown' && key.key != 'ArrowUp') return;
            key.preventDefault();
            InputSource.run(
              e,
              () => w.controller.triggerFrom(
                w.id,
                payload: w.payload,
                last: key.key == 'ArrowUp',
                toggle: false,
              ),
            );
          },
          if (custom)
            'keyup': (e) {
              // A keydown with no key, like the one autofill sends, isn't a key.
              if (!isKeyEvent(e)) return;
              final key = e as web.KeyboardEvent;
              if (w.disabled || key.key != ' ' || e.target != e.currentTarget) {
                return;
              }
              key.preventDefault();
              (e.currentTarget as web.HTMLElement).click();
            },
        },
        children: [w.child],
      );
    },
  );
}
