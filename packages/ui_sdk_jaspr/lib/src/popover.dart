import 'input_event.dart' show isKeyEvent;
import 'scrollbar_press.dart';
import 'client_render.dart';

import 'dart:async' show scheduleMicrotask;

import 'pointer_position.dart';
import 'dialog_back.dart' show PopupBack;
import 'input_source.dart';
import 'dom_observation.dart'
    show nativeObservationSections, popupObservationRow;
import 'observation_names.dart'
    show observationRootName, primitiveObservationName;
import 'popup_geometry.dart';
import 'popup_focus.dart';
import 'keep_focus.dart';
import 'popup_focus_target.dart';
import 'popup_return_focus.dart';
import 'dialog_layer.dart';
import 'dom_tree.dart';
import 'portal.dart';
import 'document_scroll_lock.dart';
import 'part_styles.dart' show ensureHiddenPartsStyle, ensurePopoverResetStyle;
import 'viewport.dart'
    show PopupKeyboardViewport, focusSheetFieldOnTouch, isIOS;
import 'primitive.dart' show SdkObservationScope;
import 'disclosure_panel.dart' show waitForExitMotion, waitForElementMotion;

import 'package:jaspr/dom.dart';

import 'controller_view.dart';
import 'shortcuts.dart' show appleShortcuts, shortcutPress;

import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

class SdkPopover<P, R> extends StatefulComponent {
  const SdkPopover({
    super.key,
    required this.id,
    this.container,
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
    this.anchorElement,
    this.padding = 4,
    bool? modal,
    this.presentation = PopupPresentation.popover,
    this.trapFocus = false,
    this.disabled = false,
    this.focusableWhenDisabled = false,
    this.initialFocus = PopoverFocus.auto,
    this.initialFocusSelector,
    this.finalFocusSelector,
    this.initialFocusTarget,
    this.finalFocusTarget,
    this.returnFocus = true,
    this.keepMounted = false,
    this.onOpenChangeComplete,
    this.authored = false,
    this.primaryTrigger,
    this.labelledBy,
    this.describedBy,
    this.externalTrigger,
  }) : modalOverride = modal;
  final String? container, initialFocusSelector, finalFocusSelector;

  /// Whether a typed popup renders the triggers and reports to agents, so
  /// this component renders only the content.
  final bool authored;

  /// The DOM id of the trigger used while no trigger is active.
  final String? Function()? primaryTrigger;

  /// Override the ids that name and describe the content.
  final String? labelledBy, describedBy;

  /// The DOM id of an element the app renders, like an [SdkButton]'s, that
  /// opens the popup in place of a trigger of its own. One element can
  /// trigger a tooltip and a menu and be a Button, and an agent sees it as
  /// that one Button.
  final String? externalTrigger;

  /// Element targets take precedence over their corresponding CSS selectors.
  final PopupFocusTarget? initialFocusTarget, finalFocusTarget;
  final String id, trigger, label;
  final String? title, description;
  final String closeLabel;
  final bool showClose;
  final PopoverController<P, R> controller;
  final String? triggerShortcut;
  final bool showShortcut;
  final P? payload;
  final Component Function(P?) content;
  final PopupSide side;
  final PopupAlign align;
  final web.HTMLElement? Function()? anchorElement;
  final double gap, alignOffset, padding, arrowPadding;
  final Component? arrow;
  final bool? modalOverride;
  bool get modal => modalOverride ?? false;
  final void Function(bool)? onOpenChangeComplete;
  final PopupPresentation presentation;
  final bool trapFocus, disabled, focusableWhenDisabled, returnFocus;
  final bool keepMounted;
  final PopoverFocus initialFocus;
  bool get _isTooltip => false;
  String? get _href => null;
  String? get _shortcut => triggerShortcut;
  bool get _namesTrigger => false;
  void Function()? get _activation => null;
  @override
  State<SdkPopover<P, R>> createState() => _PopoverState<P, R>();
}

class SdkTooltip<P> extends SdkPopover<P, String> {
  SdkTooltip({
    super.key,
    required super.id,
    super.container,
    required TooltipController<P> controller,
    required super.trigger,
    required this.message,
    this.onActivate,
    this.namesTrigger = false,
    this.shortcut,
    super.showShortcut,
    super.disabled,
    Component Function(P?)? messageBuilder,
    super.payload,
    super.side = PopupSide.top,
    super.align,
    super.gap,
    super.alignOffset,
    super.arrow,
    super.arrowPadding,
    super.anchorElement,
    super.padding,
    super.onOpenChangeComplete,
    super.authored,
    super.primaryTrigger,
    super.labelledBy,
    super.describedBy,
    super.externalTrigger,
  }) : super(
         controller: controller,
         label: message,
         content: messageBuilder ?? ((_) => Component.text(message)),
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
  bool get _namesTrigger => namesTrigger;
  @override
  String? get _shortcut =>
      shortcut ?? (controller as TooltipController<P>).shortcutHint;
  @override
  void Function()? get _activation => onActivate;
}

class SdkHoverCard<P> extends SdkPopover<P, String> {
  const SdkHoverCard({
    super.key,
    required super.id,
    super.container,
    required HoverCardController<P> controller,
    required super.trigger,
    required this.href,
    required super.content,
    super.payload,
    super.side,
    super.align,
    super.gap,
    super.alignOffset,
    super.arrow,
    super.arrowPadding,
    super.anchorElement,
    super.padding,
    super.disabled,
    super.keepMounted,
    super.onOpenChangeComplete,
    super.authored,
    super.primaryTrigger,
    super.labelledBy,
    super.describedBy,
  }) : super(
         controller: controller,
         label: '',
         initialFocus: PopoverFocus.none,
         returnFocus: false,
       );
  final String href;

  @override
  String get _href => href;
}

final _openPopovers = <Object>[];

typedef _HoveredAnchor = ({
  Object owner,
  void Function() enter,
  void Function() cover,
});
final _hoveredAnchors = Expando<_HoveredAnchor>();

void _enterHoverAnchor(
  web.PointerEvent event,
  Object owner, {
  required void Function() enter,
  required void Function() cover,
}) {
  final anchor = event.currentTarget as web.Element;
  _hoveredAnchors[anchor] = (owner: owner, enter: enter, cover: cover);
  for (
    var parent = composedParent(anchor);
    parent != null;
    parent = composedParent(parent)
  ) {
    final ancestor = _hoveredAnchors[parent];
    if (ancestor != null && ancestor.owner != owner) ancestor.cover();
  }
  enter();
}

void _leaveHoverAnchor(web.PointerEvent event) {
  final anchor = event.currentTarget as web.Element;
  final leaving = _hoveredAnchors[anchor];
  _hoveredAnchors[anchor] = null;
  final into = event.relatedTarget;
  if (leaving == null || into == null || !into.isA<web.Element>()) return;
  for (
    var parent = composedParent(anchor);
    parent != null;
    parent = composedParent(parent)
  ) {
    final ancestor = _hoveredAnchors[parent];
    if (ancestor != null &&
        ancestor.owner != leaving.owner &&
        parent.contains(into as web.Element)) {
      ancestor.enter();
      return;
    }
  }
}

final _hoverPeers = PopupHoverPeers<web.HTMLElement>();

class _PopoverState<P, R> extends State<SdkPopover<P, R>> {
  final observationRoot = GlobalNodeKey<web.HTMLElement>();
  final observationTitle = GlobalNodeKey<web.HTMLElement>();
  final modalLayer = DialogLayer();
  final scrollLock = DocumentScrollLock();
  final focusTrap = PopupFocusTrap();
  late final keyboard = PopupKeyboardViewport(
    () => setState(() {}),
    sheet: () => sheet && c.isOpen ? panel : null,
  );
  final observation = ValueObservationBinding<bool>();

  PopoverController<P, R> get c => component.controller;
  web.HTMLElement? get panel =>
      web.document.getElementById(component.id) as web.HTMLElement?;
  String get primaryTrigger =>
      component.primaryTrigger?.call() ??
      component.externalTrigger ??
      '${component.id}-trigger';
  web.HTMLElement? get trigger => web.document.getElementById(
    c.activeTrigger is String ? c.activeTrigger as String : primaryTrigger,
  ) as web.HTMLElement?;
  bool shown = false, restore = false, exiting = false, desiredOpen = false;
  int revision = 0;
  int? focusOrder;

  /// When it last opened, by [PopupFocusOrder].
  int openOrder = 0;
  bool tabbing = false;
  PopupFocusOrigin? focusOrigin;
  final returnPath = PopupReturnPath();
  Object? openingOwner;

  Future<void> completed(bool open, int version, Future<void>? motion) async {
    await motion;
    if (!mounted || version != revision || c.isOpen != open) return;
    if (!open) {
      final el = panel;
      if (exiting && !modal && el != null && el.matches(':popover-open')) {
        // The rebuild renders `hidden` a frame later, and until then a class
        // that sets display shows the content out of the top layer.
        el.toggleAttribute('hidden', true);
        el.hidePopover();
      }
      exiting = false;
      apply();
      setState(() {});
    }
    component.onOpenChangeComplete?.call(open);
  }

  late bool sheet = component.presentation == PopupPresentation.sheet;
  bool get modal => component.modalOverride ?? sheet;
  double? dragStart;
  double dragOffset = 0;
  void resolvePresentation() {
    sheet = component.presentation.resolvesToSheet;
  }

  web.ResizeObserver? resize;
  // Content that grows inside a popup capped by its room leaves its box the
  // same size, so it's placed again as the content changes.
  web.MutationObserver? grow;
  late final focusRecovery = PopupFocusRecovery(
    () => c.isOpen && top,
    (_) => firstStop,
  );
  final openingScroll = <web.Element, (double, double)>{};

  void rememberOpeningScroll(web.Element? start) {
    for (var node = start; node != null; node = composedParent(node)) {
      final box = node;
      openingScroll.putIfAbsent(box, () => (box.scrollLeft, box.scrollTop));
    }
  }

  late final anchorWatch = PopupAnchorWatch(
    position,
    () => c.close(reason: PopupReason.anchorHidden),
  );
  web.HTMLElement? observedAnchor;
  void Function()? releaseNestedLayer;
  web.HTMLElement? get authoredAnchor => trigger ?? observationRoot.currentNode;

  void syncNestedLayer(web.HTMLElement panel) {
    final anchor = authoredAnchor;
    final wantsLayer =
        c.isOpen &&
        !modal &&
        anchor != null &&
        DialogLayer.allowsInteraction(anchor) &&
        !DialogLayer.allowsInteraction(panel);
    if (wantsLayer) {
      releaseNestedLayer ??= DialogLayer.keepPersistent(panel);
    } else if (releaseNestedLayer != null &&
        (!c.isOpen || !DialogLayer.allowsInteraction(anchor))) {
      releaseNestedLayer?.call();
      releaseNestedLayer = null;
    }
  }

  bool get top => _openPopovers.lastOrNull == this && usable;
  bool get usable =>
      c.isOpen &&
      (modal ? modalLayer.top : DialogLayer.allowsInteraction(authoredAnchor));

  /// Whether a press on [target] reaches this popover. A tooltip or hover card
  /// above it holds only presses on its own content, not those on its trigger.
  bool hearsPress(web.EventTarget? target) {
    for (final above in _openPopovers.reversed) {
      if (above == this) return usable;
      if (above is! _PopoverState ||
          above.c is! HoverPopupController ||
          target != null && above.panel?.contains(target as web.Node) == true) {
        return false;
      }
    }
    return false;
  }

  bool inside(web.EventTarget? target) =>
      target != null &&
      (panel?.contains(target as web.Node) == true ||
          trigger?.contains(target as web.Node) == true ||
          target.isA<web.Element>() &&
              (target as web.Element)
                      .closest('[data-popover-owner]')
                      ?.getAttribute('data-popover-owner') ==
                  component.id);
  web.HTMLElement? get firstStop {
    final el = panel;
    return el == null ? null : popupTabStops(el).firstOrNull;
  }

  final input = InputSource();
  final bridge = PopupHoverBridge();
  web.HTMLElement? bridgeTarget;
  late final crossing = ((web.PointerEvent e) => InputSource.run(e, () {
    final rect = bridgeTarget?.getBoundingClientRect();
    if (rect == null ||
        !bridge.move(
          (x: e.viewportX, y: e.viewportY),
          (x: rect.left, y: rect.top, width: rect.width, height: rect.height),
          horizontal:
              component.side == PopupSide.left ||
              component.side == PopupSide.right,
          onRest: leaveBridge,
        )) {
      leaveBridge();
    }
  })).toJS;
  void stopBridge() {
    bridge.stop();
    bridgeTarget = null;
    if (kIsWeb) {
      web.document.removeEventListener('pointermove', crossing, true.toJS);
    }
  }

  void leaveBridge() {
    stopBridge();
    c.leave();
  }

  void startBridge(web.PointerEvent event, web.HTMLElement? target) {
    stopBridge();
    if (!c.openOnHover ||
        !shown ||
        target == null ||
        event.pointerType == 'touch') {
      c.leave();
      return;
    }
    bridgeTarget = target;
    // The box the pointer left lets it cross by any edge toward the other.
    final left = (event.currentTarget as web.Element?)?.getBoundingClientRect();
    bridge.start(
      (x: event.viewportX, y: event.viewportY),
      leaveBridge,
      left == null
          ? null
          : (x: left.left, y: left.top, width: left.width, height: left.height),
    );
    web.document.addEventListener('pointermove', crossing, true.toJS);
  }

  void position() {
    final el = panel, anchor = component.anchorElement?.call() ?? trigger;
    if (!shown || el == null) return;
    if (sheet) {
      el.style.left = '0';
      el.style.top = 'auto';
      el.style.bottom = '0';
      el.setAttribute('data-side', 'bottom');
      return;
    }
    final virtual = c.anchor;
    if (virtual != null) anchorWatch.clear();
    final bounds = virtual ?? anchorWatch.read(anchor);
    if (bounds == null) return;
    final result = positionPopup(
      el,
      bounds,
      side: component.side,
      align: component.align,
      gap: component.gap,
      alignOffset: component.alignOffset,
      padding: component.padding,
      rtl: web.window.getComputedStyle(anchor ?? el).direction == 'rtl',
    );
    applyPopupArrow(
      el,
      anchor: bounds,
      placement: result,
      selector: '[data-popup-arrow]',
      padding: component.arrowPadding,
      align: component.align,
    );
  }

  void _portalMoved() {
    if (!mounted || !c.isOpen) return;
    if (panel?.matches(
          modal && !modalLayer.managed ? ':modal' : ':popover-open',
        ) !=
        true) {
      shown = false;
      resize?.disconnect();
      grow?.disconnect();
      anchorWatch.clear();
      _openPopovers.remove(this);
    }
    apply();
  }

  bool _warnedNestedForm = false;

  /// In development (with asserts on), warns once when the content renders
  /// inside a form and holds a form of its own, which nests forms, as
  /// upstream does.
  void _warnNestedForm(web.HTMLElement el) {
    assert(() {
      if (!_warnedNestedForm &&
          el.parentElement?.closest('form') != null &&
          el.querySelector('form') != null) {
        _warnedNestedForm = true;
        // ignore: avoid_print
        print(
          'popover "${component.id}": The content renders inside a form, '
          'which nests forms. Pass `container` to render it elsewhere.',
        );
      }
      return true;
    }());
  }

  // The open popup's triggers. Escape on one closes the popup before the
  // trigger's ancestors hear it, so they see it as handled.
  var escapeTriggers = <web.HTMLElement>[];
  late final triggerEscape = ((web.KeyboardEvent e) {
    if (!isKeyEvent(e)) return;
    if (e.key != 'Escape' || e.defaultPrevented || e.isComposing || !top) {
      return;
    }
    e.preventDefault();
    InputSource.run(e, () => c.close(reason: PopupReason.escapeKey));
  }).toJS;
  void watchTriggers(bool open) {
    final next = <web.HTMLElement>[];
    if (open) {
      final owned = popupTriggers('data-popover-owner', component.id);
      for (var i = 0; i < owned.length; i++) {
        next.add(owned.item(i) as web.HTMLElement);
      }
      if (trigger case final active? when !next.contains(active)) {
        next.add(active);
      }
    }
    for (final el in escapeTriggers) {
      if (!next.contains(el)) el.removeEventListener('keydown', triggerEscape);
    }
    for (final el in next) {
      el.addEventListener('keydown', triggerEscape);
    }
    escapeTriggers = next;
  }

  // Android's back gesture closes an open popover, not a tooltip or a
  // preview card.
  final back = PopupBack();

  void apply() {
    if (!mounted || !kIsWeb) return;
    final el = panel;
    focusRecovery.update(c.isOpen && !component._isTooltip ? el : null);
    watchTriggers(c.isOpen);
    ensureHiddenPartsStyle(el);
    focusTrap.update(c.isOpen && (modal || component.trapFocus) ? el : null);
    back.update(
      c.isOpen && !component._isTooltip && component._href == null ? el : null,
      (e) => InputSource.run(e, () => c.close(reason: PopupReason.back)),
    );
    if (el == null) return;
    _warnNestedForm(el);
    ensurePopoverResetStyle(el);
    scrollLock.update(modal && (c.isOpen || exiting), modal: el);
    syncNestedLayer(el);
    if (!exiting) modalLayer.finishExit();
    if (c.isOpen) {
      returnPath.bind(el);
      returnPath.remember(trigger);
    }
    if (c.isOpen && !shown) {
      shown = true;
      // A close may have hidden it ahead of the render that would.
      el.removeAttribute('hidden');
      _openPopovers.add(this);
      PopupFocusOrder.mark(el, openOrder);
      if (modal) {
        modalLayer.show(el as web.HTMLDialogElement, const []);
      } else if (!el.matches(':popover-open')) {
        el.showPopover();
      }
      resize = web.ResizeObserver(
        (() {
          position();
        }).toJS,
      );
      resize!.observe(el);
      grow =
          web.MutationObserver(
            ((JSArray<web.MutationRecord> _) {
              if (el.scrollHeight > el.clientHeight ||
                  el.scrollWidth > el.clientWidth) {
                position();
              }
            }).toJS,
          )..observe(
            el,
            web.MutationObserverInit(
              childList: true,
              subtree: true,
              characterData: true,
            ),
          );
      observedAnchor = trigger;
      position();
      final selector = component.initialFocusSelector;
      final initialTarget = component.initialFocusTarget;
      final focus = c.resolveInitialFocus(
        component.initialFocus,
        hasTarget: selector != null || initialTarget != null,
      );
      if (focus == PopoverFocus.auto) {
        final target =
            initialTarget?.call() ??
            (selector == null
                ? firstStop
                : el.querySelector(selector) as web.HTMLElement?);
        (target ?? el).focus(web.FocusOptions(preventScroll: true));
        final active = el.ownerDocument!.activeElement;
        if (c.isOpen &&
            active != null &&
            !el.contains(active) &&
            deepFocusedElement(active) != target) {
          el.focus(web.FocusOptions(preventScroll: true));
        }
      } else if (focus == PopoverFocus.content) {
        el.focus(web.FocusOptions(preventScroll: true));
      }
      final active = el.ownerDocument?.activeElement;
      if (active != null && el.contains(active)) {
        for (final entry in openingScroll.entries) {
          final (left, top) = entry.value;
          final box = entry.key;
          if (box.scrollLeft != left || box.scrollTop != top) {
            box.scrollTo(
              web.ScrollToOptions(left: left, top: top, behavior: 'instant'),
            );
          }
        }
      }
      openingScroll.clear();
    } else if (!c.isOpen && shown) {
      stopBridge();
      shown = false;
      _openPopovers.remove(this);
      resize?.disconnect();
      grow?.disconnect();
      resize = null;
      anchorWatch.clear();
      final shouldRestore = restore;
      if (modal) {
        modalLayer.close(el as web.HTMLDialogElement, animate: exiting);
      } else if (!exiting) {
        el.toggleAttribute('hidden', true);
        el.hidePopover();
      }
      final version = revision, owner = c;
      final path = returnPath, origin = focusOrigin;
      final anchor = path.anchor ?? observedAnchor ?? trigger;
      focusOrigin = null;
      PopupFocusOrder.restore(context, focusOrder, () {
        if (!mounted || owner != c || revision != version || c.isOpen) return;
        if (!component.returnFocus || !shouldRestore) return;
        final selector = component.finalFocusSelector;
        final finalTarget = component.finalFocusTarget;
        final target = selector == null
            ? null
            : web.document.querySelector(selector) as web.HTMLElement?;
        final order = PopupFocusOrder.current;
        void returnFocus() => PopupFocusOrigin.restore(
          chosen: target,
          resolveChosen: finalTarget?.call,
          origin: origin,
          trigger: anchor,
          path: path,
          panel: el,
          fallback:
              web.document.getElementById(primaryTrigger) as web.HTMLElement?,
        );
        returnFocus();
        // Native dialog focus restoration may run after close().
        void retry() {
          if (mounted &&
              PopupFocusOrder.current == order &&
              owner == c &&
              revision == version &&
              !c.isOpen &&
              web.document.activeElement == web.document.body) {
            returnFocus();
          }
        }

        if (focusOrder == null) {
          context.binding.addPostFrameCallback(retry);
        } else {
          scheduleMicrotask(retry);
        }
      });
      restore = false;
    } else if (shown) {
      if (c.isOpen) observedAnchor = trigger;
      position();
    }
  }

  int? capturedSession;
  void captureOpeningFocus() {
    capturedSession = c.sessionNumber;
    openingOwner = c.activeTrigger;
    openingScroll.clear();
    if (!component._isTooltip && !shown) {
      final doc = trigger?.ownerDocument ?? web.document;
      rememberOpeningScroll(trigger ?? observationRoot.currentNode);
      rememberOpeningScroll(doc.scrollingElement);
      if (component.container case final selector?) {
        rememberOpeningScroll(doc.querySelector(selector));
      }
    }
    final reason = c.openingReason;
    final imperative = reason == null || reason == PopupReason.imperative;
    focusOrigin = imperative || reason == PopupReason.shortcut
        ? PopupFocusOrigin.capture(shortcut: reason == PopupReason.shortcut)
        : null;
    returnPath.open(preferBefore: imperative || focusOrigin != null);
  }

  void update() {
    if (kIsWeb && !component._isTooltip && c.openOnHover) {
      _hoverPeers.update(
        c,
        anchor: trigger,
        containsAnchorOrFocus: (next) {
          final content = panel;
          return content != null &&
              (content.contains(next) ||
                  content.contains(activeElementInTree(content)));
        },
      );
    }

    if (c.isOpen && c.activeTrigger != openingOwner) focusOrigin = null;
    if (desiredOpen != c.isOpen) {
      desiredOpen = c.isOpen;
      tabbing = false;
      final version = ++revision;
      if (desiredOpen) {
        if (kIsWeb) {
          PopupFocusOrder.opened();
          openOrder = PopupFocusOrder.current;
          if (capturedSession != c.sessionNumber) captureOpeningFocus();
        }
        exiting = false;
        resolvePresentation();
        if (kIsWeb) {
          context.binding.addPostFrameCallback(() {
            if (!mounted || revision != version) return;
            apply();
            if (panel case final el?) {
              completed(true, version, waitForElementMotion(el));
            }
          });
        }
      } else {
        if (kIsWeb) returnPath.close();
        openingScroll.clear();
        focusTrap.update(null);
        focusOrder = c.closedByOwner ? PopupFocusOrder.current : null;
        dragStart = null;
        dragOffset = 0;
        stopBridge();
        if ((kIsWeb && shown ? panel : null) case final el?) {
          final doc = el.ownerDocument!;
          final active = doc.activeElement;
          restore =
              el.contains(active) ||
              modal && (active == null || active == doc.body);
          el.removeAttribute('data-open');
          el.setAttribute('data-closed', '');
          var motion = waitForExitMotion(el);
          exiting = motion != null;
          if (exiting) el.setAttribute('inert', '');
          apply();
          if (modalLayer.showingExit) motion = waitForExitMotion(el) ?? motion;
          completed(false, version, motion);
        }
      }
    }
    setState(() {});
    if (kIsWeb) context.binding.addPostFrameCallback(apply);
  }

  late final outside = ((web.Event event) {
    tabbing = false;
    final target = event.target;
    // Dragging a scrollbar beside the popup isn't a press on the page.
    if (event.isA<web.PointerEvent>() &&
        (event as web.PointerEvent).pointerType != 'touch' &&
        pressedScrollbar(event)) {
      return;
    }
    if (hearsPress(target) &&
        !inside(target) &&
        !(target != null &&
            target.isA<web.Element>() &&
            DialogLayer.isPersistent(target))) {
      InputSource.run(event, () => c.close(reason: PopupReason.outsidePress));
    }
  }).toJS;
  late final focusOut = ((web.Event event) {
    tabbing = false;
    if (!top) return;
    if (inside(event.target)) {
      final target = event.target;
      if (target != null &&
          target.isA<web.HTMLElement>() &&
          panel?.contains(target as web.HTMLElement) == true) {
        if (c case final HoverPopupController<P> hover) hover.focusContent();
      }
      return;
    }
    if (DialogLayer.isPersistent(event.target)) return;
    if (modal || component.trapFocus) {
      (firstStop ?? panel)?.focus();
    } else {
      InputSource.run(event, () => c.close(reason: PopupReason.focusOut));
    }
  }).toJS;
  late final key = ((web.KeyboardEvent e) {
    if (!isKeyEvent(e)) return;
    tabbing = false;
    if (e.defaultPrevented || e.isComposing) return;
    final binding = component.triggerShortcut;
    final anchor = trigger;
    if (binding != null &&
        !component.disabled &&
        !e.repeat &&
        anchor != null &&
        !anchor.matches(':disabled') &&
        anchor.closest('[inert],[hidden]') == null) {
      final press = shortcutPress(e);
      final modalLayer = web.document.activeElement?.closest(':modal');
      if ((modalLayer == null ||
              modalLayer == panel ||
              modalLayer.contains(anchor)) &&
          (!press.inInput || press.meta || press.control || press.alt) &&
          matchesShortcut(press, binding, apple: appleShortcuts)) {
        e.preventDefault();
        InputSource.run(
          e,
          () => c.pressFrom(
            primaryTrigger,
            payload: component.payload,
            shortcut: true,
          ),
        );
        return;
      }
    }
    if (!top) return;
    if (e.key == 'Escape') {
      e.preventDefault();
      e.stopImmediatePropagation();
      InputSource.run(e, () => c.close(reason: PopupReason.escapeKey));
    }
    if (e.key == 'Tab') {
      final el = panel;
      if (el == null) return;
      if (modal || component.trapFocus) {
        focusTrap.tab(e);
      } else if (!component._isTooltip) {
        tabbing = flowPopupTab(e, el, anchor);
      }
    }
  }).toJS;
  late final layout = ((web.Event _) {
    position();
  }).toJS;
  late final blur = ((web.Event event) {
    if (!top) return;
    if (component._isTooltip || component._href != null) {
      InputSource.run(event, () => c.close(reason: PopupReason.windowBlur));
      return;
    }
    checkFocusAfter(event, outsideFrameOnly: true);
  }).toJS;

  // Window blur and Tab leaving the document can fire before the browser
  // updates activeElement. A close and reopen in that interval starts a new session.
  void checkFocusAfter(web.Event event, {bool outsideFrameOnly = false}) {
    final version = revision, owner = c;
    Future<void>.delayed(Duration.zero, () {
      if (!mounted || !top || version != revision || owner != c) return;
      final doc = web.document;
      if (inside(doc.activeElement)) return;
      if (outsideFrameOnly &&
          deepFocusedElement(doc.activeElement)?.tagName != 'IFRAME') {
        return;
      }
      InputSource.run(event, () => c.close(reason: PopupReason.focusOut));
    });
  }

  @override
  void initState() {
    super.initState();
    if (c.isOpen) {
      resolvePresentation();
      if (kIsWeb) captureOpeningFocus();
    }
    if (c case final TooltipController<P> tip when kIsWeb) tip.joinGroup();
    if (rendersOnClient(context)) c.addListener(update);
    if (kIsWeb) {
      input.attach();
      web.document.addEventListener('pointerdown', outside, true.toJS);
      web.document.addEventListener('focusin', focusOut, true.toJS);
      web.document.addEventListener('keydown', key);
      web.document.addEventListener('scroll', layout, true.toJS);
      web.window.addEventListener('resize', layout);
      watchPopupViewport(layout, active: true);
      web.window.addEventListener('blur', blur);
      context.binding.addPostFrameCallback(() {
        if (mounted && c.isOpen) update();
      });
    }
  }

  @override
  void didUpdateComponent(SdkPopover<P, R> old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      focusOrigin = null;
      openingOwner = null;
      capturedSession = null;
      if (kIsWeb) {
        returnPath.close();
        if (c.isOpen) captureOpeningFocus();
      }
      stopBridge();
      old.controller.removeListener(update);
      _hoverPeers.remove(old.controller);
      unmountPopupController(old.controller);
      if (c case final TooltipController<P> tip when kIsWeb) tip.joinGroup();
      if (rendersOnClient(context)) c.addListener(update);
    }
    final wasModal = old.modalOverride ?? sheet;
    String? focused;
    if (kIsWeb && c.isOpen && shown && wasModal != modal) {
      // The panel changes element, so it shows again, and focus inside it
      // follows to the new one.
      focused = focusedIdInside(panel);
      if (wasModal) modalLayer.release();
      shown = false;
      resize?.disconnect();
      grow?.disconnect();
      resize = null;
      _openPopovers.remove(this);
    }
    if (kIsWeb) context.binding.addPostFrameCallback(apply);
    if (focused != null) {
      context.binding.addPostFrameCallback(() => refocusById(focused));
    }
  }

  @override
  void dispose() {
    focusRecovery.update(null);
    back.update(null, (_) {});
    if (kIsWeb && c.isOpen && shown && component.returnFocus) {
      PopupFocusOrder.restoreOnUnmount(
        panel,
        observedAnchor ?? trigger,
        component.finalFocusSelector,
        resolveChosen: component.finalFocusTarget?.call,
        origin: focusOrigin,
        path: returnPath,
      );
    }
    focusTrap.update(null);
    returnPath.close();
    keyboard.dispose();
    anchorWatch.clear();
    scrollLock.release();
    if (kIsWeb) modalLayer.release();
    observation.dispose();
    if (externalElement != null) {
      externalListeners.forEach(
        (type, listener) =>
            externalElement!.removeEventListener(type, listener),
      );
      externalElement = null;
    }
    stopBridge();
    _openPopovers.remove(this);
    resize?.disconnect();
    grow?.disconnect();
    releaseNestedLayer?.call();
    c.removeListener(update);
    _hoverPeers.remove(c);
    unmountPopupController(c);
    if (kIsWeb) {
      input.dispose();
      watchTriggers(false);
      web.document.removeEventListener('pointerdown', outside, true.toJS);
      web.document.removeEventListener('focusin', focusOut, true.toJS);
      web.document.removeEventListener('keydown', key);
      web.document.removeEventListener('scroll', layout, true.toJS);
      web.window.removeEventListener('resize', layout);
      watchPopupViewport(layout, active: false);
      web.window.removeEventListener('blur', blur);
    }
    super.dispose();
  }

  /// What a trigger with the DOM id [id] does: the popup's own or the app's.
  Map<String, EventCallback> triggerEvents(String id) {
    final w = component;
    return {
      agentOpenPopupEvent: (event) => handleAgentPopupOpen(event, () {
        if (!w.disabled) c.pressFrom(id, payload: w.payload);
      }),
      'click': (event) => InputSource.run(event, () {
        if (!w.disabled) {
          c.pressFrom(id, payload: w.payload);
          w._activation?.call();
        }
      }),
      'focus': (event) {
        if (c case final HoverPopupController<P> hover
            when (event.currentTarget as web.Element).matches(
              ':focus-visible',
            )) {
          InputSource.run(event, () => hover.focusFrom(id, payload: w.payload));
        }
      },
      'blur': (event) {
        if (c case final HoverPopupController<P> hover
            when !inside((event as web.FocusEvent).relatedTarget)) {
          InputSource.run(event, hover.blur);
        }
      },
      'pointerenter': (e) {
        // An app that canceled the hover keeps the popup closed.
        if (e.defaultPrevented) return;
        stopBridge();
        final pointer = e as web.PointerEvent;
        if (!w.disabled && pointer.pointerType != 'touch') {
          InputSource.run(e, () {
            if (c is HoverPopupController<P>) {
              _enterHoverAnchor(
                pointer,
                c,
                enter: () => c.enterFrom(id, payload: w.payload),
                cover: () => c.close(reason: PopupReason.triggerHover),
              );
            } else {
              c.enterFrom(id, payload: w.payload);
            }
          });
        }
      },
      'pointerleave': (e) => InputSource.run(e, () {
        final pointer = e as web.PointerEvent;
        startBridge(pointer, panel);
        if (c is HoverPopupController<P>) _leaveHoverAnchor(pointer);
      }),
      if (w._href != null)
        'keydown': (event) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(event)) return;
          final e = event as web.KeyboardEvent;
          if (c.isOpen && e.key == 'Tab' && !e.shiftKey) {
            final target = firstStop;
            if (target != null) {
              e.preventDefault();
              target.focus();
            }
          }
        },
    };
  }

  web.HTMLElement? externalElement;
  final externalListeners = <String, JSFunction>{};

  /// Wires [SdkPopover.externalTrigger]'s element like a trigger of its own.
  void bindExternalTrigger() {
    final id = mounted ? component.externalTrigger : null;
    final el = id == null
        ? null
        : web.document.getElementById(id) as web.HTMLElement?;
    if (el != externalElement) {
      final old = externalElement;
      if (old != null) {
        externalListeners.forEach(
          (type, listener) => old.removeEventListener(type, listener),
        );
        old.removeAttribute('data-popover-owner');
        final described = (old.getAttribute('aria-describedby') ?? '')
            .split(' ')
            .where((token) => token.isNotEmpty && token != component.id);
        if (described.isEmpty) {
          old.removeAttribute('aria-describedby');
        } else {
          old.setAttribute('aria-describedby', described.join(' '));
        }
      }
      externalListeners.clear();
      externalElement = el;
      if (el == null) return;
      for (final type in triggerEvents(id!).keys) {
        final listener = ((web.Event event) {
          if (component.externalTrigger case final current?) {
            triggerEvents(current)[type]?.call(event);
          }
        }).toJS;
        externalListeners[type] = listener;
        el.addEventListener(type, listener);
      }
    }
    if (el == null) return;
    el.setAttribute('data-popover-owner', component.id);
    if (component._isTooltip && !component._namesTrigger) {
      final described = (el.getAttribute('aria-describedby') ?? '')
          .split(' ')
          .where((token) => token.isNotEmpty)
          .toSet();
      if (described.add(component.id)) {
        el.setAttribute('aria-describedby', described.join(' '));
      }
    }
  }

  @override
  Component build(BuildContext context) {
    if (kIsWeb) {
      keyboard.update(sheet && (c.isOpen || exiting || component.keepMounted));
    }
    final w = component;
    web.Element? agentTrigger() {
      final primary = web.document.getElementById(
        w.externalTrigger ?? '${w.id}-trigger',
      );
      return canUsePopupTrigger(primary)
          ? primary
          : availablePopupTrigger(popupTriggers('data-popover-owner', w.id));
    }

    List<web.HTMLElement> mountedTriggers() {
      final nodes = popupTriggers('data-popover-owner', w.id);
      return [
        for (var index = 0; index < nodes.length; index++)
          nodes.item(index) as web.HTMLElement,
      ];
    }

    // The trigger an agent's Button shares, so it counts as one button.
    observation.trigger = () => trigger;
    if (kIsWeb) context.binding.addPostFrameCallback(bindExternalTrigger);
    if (!w.authored) {
      c.bindObservation(
        observation,
        SdkObservationScope.of(context, placement: observation),
        label: component.label,
        resolveLabel: !kIsWeb || w._isTooltip
            ? null
            : () {
                final root = observationRoot.currentNode;
                if (root == null) return w.label;
                final content = panel;
                if (w.label.isNotEmpty && w.title == null) {
                  final label = observationRootName(content, null);
                  if (label != null) return label;
                }
                final title = observationTitle.currentNode;
                final buttons = mountedTriggers().toSet();
                return primitiveObservationName({
                  'root': {root},
                  if (content != null) 'content': {content},
                  if (title != null) 'title': {title},
                  if (buttons.isNotEmpty) 'trigger': buttons,
                });
              },
        resolveRow: () {
          if (!kIsWeb) return null;
          return popupObservationRow(
            observationRoot.currentNode,
            mountedTriggers(),
            active: c.isOpen && c.activeTrigger != null ? trigger : null,
            contents: [?panel],
          );
        },
        resolveSections: () =>
            nativeObservationSections(observationRoot.currentNode),
        payload: component.payload,
        disabled: () =>
            !c.isOpen && (kIsWeb ? agentTrigger() == null : w.disabled),
        triggerInReach: () => !modal && kIsWeb && agentTrigger() != null,
        openFromTrigger: !kIsWeb
            ? null
            : () {
                dispatchAgentPopupOpen(agentTrigger());
                return c.isOpen;
              },
      );
    }
    return div(key: observationRoot, [
      if (!w.authored && w.externalTrigger == null)
        Component.element(
          tag: w._href == null ? 'button' : 'a',
          id: '${w.id}-trigger',
          attributes: {
            'data-popover-owner': w.id,
            // Open state as presence attributes, on the trigger it's open
            // from. A tooltip's trigger leaves them to what it's composed with.
            if (w._isTooltip)
              ...{}
            else if (c.isOpen &&
                (c.activeTrigger == null ||
                    c.activeTrigger == '${w.id}-trigger'))
              'data-open': ''
            else
              'data-closed': '',
            if (w._href == null)
              'type': 'button'
            else
              'href': ?safeHref(w._href),
            if (w.disabled && !w.focusableWhenDisabled) 'disabled': '',
            if (w.disabled) 'aria-disabled': 'true',
            if (!w._isTooltip && w._href == null) ...{
              'aria-haspopup': 'dialog',
              'aria-expanded':
                  '${c.isOpen && (c.activeTrigger == null || c.activeTrigger == '${w.id}-trigger')}',
              // Only while its panel is in the page, as upstream's.
              if (c.isOpen || w.keepMounted) 'aria-controls': w.id,
            },
            if (w._isTooltip && w._namesTrigger) 'aria-labelledby': w.id,
            if (w._isTooltip && !w._namesTrigger) 'aria-describedby': w.id,
            if (w._shortcut != null)
              'aria-keyshortcuts': ariaKeyshortcuts(
                w._shortcut!,
                apple: appleShortcuts,
              ),
          },
          events: triggerEvents('${w.id}-trigger'),
          children: [
            .text(w.trigger),
            if (!w._isTooltip && w.showShortcut && w._shortcut != null)
              span(
                attributes: {
                  'data-slot': 'popover-shortcut',
                  'aria-hidden': 'true',
                },
                [.text(formatShortcut(w._shortcut!, apple: appleShortcuts))],
              ),
          ],
        ),
      SdkPortal(
        container: component.container,
        onMount: _portalMoved,
        child: Component.element(
          tag: modal ? 'dialog' : 'div',
          id: w.id,
          attributes: {
            if (w._href == null) 'role': w._isTooltip ? 'tooltip' : 'dialog',
            if (w.labelledBy != null)
              'aria-labelledby': w.labelledBy!
            else if (w.title != null)
              'aria-labelledby': '${w.id}-title'
            else if (!w._isTooltip && w.label.isNotEmpty)
              'aria-label': w.label,
            if (w.describedBy != null)
              'aria-describedby': w.describedBy!
            else if (w.description != null)
              'aria-describedby': '${w.id}-description',
            if (w._isTooltip &&
                c is TooltipController &&
                (c as TooltipController).pressedOpen)
              'aria-live': 'polite',
            if (c case TooltipController(instant: true) when w._isTooltip)
              'data-instant': '',
            if (modal) 'aria-modal': 'true',
            if (modal && (shown || modalLayer.showingExit)) 'open': '',
            if (c.isOpen) 'data-open': '' else 'data-closed': '',
            // Closed content stays hidden when a class sets its display.
            if (!c.isOpen && !exiting && !shown) 'hidden': '',
            if (exiting) 'inert': '',
            if (!modal || modalLayer.usesPopover) 'popover': 'manual',
            'tabindex': '-1',
            'data-slot': w._isTooltip
                ? 'tooltip-content'
                : w._href != null
                ? 'hover-card-content'
                : 'popover-content',
            'data-presentation': sheet ? 'sheet' : 'popover',
            if (keyboard.covered) 'data-keyboard': '',
            'style': sheet
                ? '${keyboard.sheetCss}position:fixed;inset:auto 0 var(--keyboard-inset,0px);margin:0;width:100%;box-sizing:border-box;max-height:var(--visual-viewport-height,100dvh);max-width:none;overflow:auto'
                : 'position:fixed;inset:auto;margin:0',
          },
          events: {
            if (c.isOpen && !modal && !w.trapFocus && !w._isTooltip)
              'focusout': (event) {
                if (tabbing &&
                    (event as web.FocusEvent).relatedTarget == null) {
                  tabbing = false;
                  checkFocusAfter(event);
                }
              },
            if (kIsWeb && c.isOpen && sheet && isIOS)
              'touchend': (event) {
                if (dragStart == null) focusSheetFieldOnTouch(event);
              },
            if (c.isOpen)
              'submit': (e) => submitPopupForm<R>(
                e,
                (value) => InputSource.run(
                  e,
                  () => c.close(value: value, reason: PopupReason.closePress),
                ),
              ),
            'pointerenter': (_) {
              stopBridge();
              c.enterContent();
            },
            'pointerleave': (e) => InputSource.run(
              e,
              () => startBridge(e as web.PointerEvent, trigger),
            ),
            'cancel': (e) {
              e.preventDefault();
              InputSource.run(e, () => c.close(reason: PopupReason.escapeKey));
            },
            if (modal)
              'pointerdown': (event) {
                final e = event as web.PointerEvent,
                    b = panel!.getBoundingClientRect();
                if (e.target == panel &&
                    (e.viewportX < b.left ||
                        e.viewportX > b.right ||
                        e.viewportY < b.top ||
                        e.viewportY > b.bottom)) {
                  InputSource.run(
                    event,
                    () => c.close(reason: PopupReason.outsidePress),
                  );
                }
              },
          },
          children: [
            if (sheet && c.isOpen)
              button(
                type: ButtonType.button,
                attributes: {
                  'aria-label': 'Dismiss',
                  'data-slot': 'sheet-handle',
                  'style': 'touch-action:none',
                },
                events: {
                  'pointerdown': (e) {
                    final p = e as web.PointerEvent;
                    if (!p.isPrimary || p.button != 0) return;
                    dragStart = p.viewportY;
                    dragOffset = 0;
                    capturePointer(
                      (p.currentTarget as web.Element),
                      p.pointerId,
                    );
                  },
                  'pointermove': (e) {
                    final start = dragStart;
                    if (start == null) return;
                    dragOffset = ((e as web.PointerEvent).viewportY - start)
                        .clamp(0, double.infinity);
                    panel?.style.transform = 'translateY(${dragOffset}px)';
                  },
                  'pointerup': (e) {
                    final start = dragStart;
                    if (start == null) return;
                    dragStart = null;
                    final delta = (e as web.PointerEvent).viewportY - start;
                    panel?.style.removeProperty('transform');
                    if (dismissSheetDrag(
                      delta,
                      panel?.getBoundingClientRect().height ?? 0,
                    )) {
                      InputSource.run(
                        e,
                        () => c.close(reason: PopupReason.swipe),
                      );
                    }
                  },
                  'pointercancel': (_) {
                    dragStart = null;
                    panel?.style.removeProperty('transform');
                  },
                  'click': (e) {
                    if (dragOffset < 4) {
                      InputSource.run(
                        e,
                        () => c.close(reason: PopupReason.closePress),
                      );
                    }
                    dragOffset = 0;
                  },
                },
                [.text(w.closeLabel)],
              ),
            if (!sheet && w.arrow != null)
              span(
                attributes: {
                  'data-popup-arrow': '',
                  'data-slot': w._isTooltip
                      ? 'tooltip-arrow'
                      : w._href != null
                      ? 'hover-card-arrow'
                      : 'popover-arrow',
                  'aria-hidden': 'true',
                  'style': 'position:absolute;pointer-events:none',
                },
                [w.arrow!],
              ),
            if (w.title case final title?)
              h2(
                key: observationTitle,
                id: '${w.id}-title',
                attributes: {'data-slot': 'popover-title'},
                [.text(title)],
              ),
            if (w.description case final text?)
              p(
                id: '${w.id}-description',
                attributes: {'data-slot': 'popover-description'},
                [.text(text)],
              ),
            if (c.isOpen || exiting || w._isTooltip || w.keepMounted)
              w.content(c.payload),
            if (w.showClose)
              button(
                type: ButtonType.button,
                attributes: {'data-slot': 'popover-close'},
                events: {
                  'click': (event) => InputSource.run(
                    event,
                    () => c.close(reason: PopupReason.closePress),
                  ),
                },
                [.text(w.closeLabel)],
              ),
            if (w._isTooltip && w.showShortcut && w._shortcut != null)
              span(
                attributes: {
                  'data-slot': 'tooltip-shortcut',
                  'aria-hidden': 'true',
                },
                [.text(formatShortcut(w._shortcut!, apple: appleShortcuts))],
              ),
          ],
        ),
      ),
    ]);
  }
}

/// A separately mounted anchor for a shared popover.
class SdkPopoverTrigger<P, R> extends StatelessComponent {
  const SdkPopoverTrigger({
    super.key,
    required this.id,
    required this.popoverId,
    required this.controller,
    required this.child,
    this.payload,
    this.disabled = false,
    this.href,
    this.onActivate,
    this.tooltipLabel,
    this.shortcutHint,
  });
  final String id, popoverId;
  final String? href, tooltipLabel, shortcutHint;
  final void Function()? onActivate;
  final PopoverController<P, R> controller;
  final Component child;
  final P? payload;
  final bool disabled;
  @override
  Component build(BuildContext context) => ControllerView(
    controller: controller,
    builder: () => Component.element(
      tag: href == null ? 'button' : 'a',
      id: id,
      attributes: {
        if (href == null) 'type': 'button' else 'href': ?safeHref(href),
        if (disabled && href == null) 'disabled': '',
        if (disabled) 'aria-disabled': 'true',
        if ((shortcutHint ??
                (controller is TooltipController
                    ? (controller as TooltipController).shortcutHint
                    : null))
            case final keys?)
          'aria-keyshortcuts': ariaKeyshortcuts(keys, apple: appleShortcuts),
        if (controller is TooltipController) ...{
          if (tooltipLabel == null)
            'aria-describedby': popoverId
          else
            'aria-label': tooltipLabel!,
        } else if (href == null) ...{
          'aria-haspopup': 'dialog',
          if (controller.isOpen && controller.activeTrigger == id)
            'aria-controls': popoverId,
          'aria-expanded': (controller.isOpen && controller.activeTrigger == id)
              .toString(),
        },
        'data-popover-owner': popoverId,
        if (controller is TooltipController)
          ...{}
        else if (controller.isOpen &&
            (controller.activeTrigger == null ||
                controller.activeTrigger == id))
          'data-open': ''
        else
          'data-closed': '',
      },
      events: {
        agentOpenPopupEvent: (event) => handleAgentPopupOpen(event, () {
          if (!disabled) controller.pressFrom(id, payload: payload);
        }),
        'click': (event) {
          if (disabled) {
            event.preventDefault();
            return;
          }
          InputSource.run(event, () {
            controller.pressFrom(id, payload: payload);
            onActivate?.call();
          });
        },
        'pointerenter': (event) {
          if (!disabled &&
              !event.defaultPrevented &&
              (event as web.PointerEvent).pointerType != 'touch') {
            InputSource.run(event, () {
              if (controller is HoverPopupController<P>) {
                _enterHoverAnchor(
                  event,
                  controller,
                  enter: () => controller.enterFrom(id, payload: payload),
                  cover: () =>
                      controller.close(reason: PopupReason.triggerHover),
                );
              } else {
                controller.enterFrom(id, payload: payload);
              }
            });
          }
        },
        'pointerleave': (event) {
          InputSource.run(event, () {
            if (controller.activeTrigger == id) controller.leave();
            if (controller is HoverPopupController<P>) {
              _leaveHoverAnchor(event as web.PointerEvent);
            }
          });
        },
        'focus': (event) {
          if (controller case final HoverPopupController<P> hover
              when !disabled &&
                  (event.currentTarget as web.Element).matches(
                    ':focus-visible',
                  )) {
            InputSource.run(event, () => hover.focusFrom(id, payload: payload));
          }
        },
        'blur': (event) {
          final next = (event as web.FocusEvent).relatedTarget;
          if (next != null && next.isA<web.Element>()) {
            final el = next as web.Element;
            if (el
                        .closest('[data-popover-owner]')
                        ?.getAttribute('data-popover-owner') ==
                    popoverId ||
                web.document.getElementById(popoverId)?.contains(el) == true) {
              return;
            }
          }
          if (controller case final HoverPopupController<P> hover
              when controller.activeTrigger == id) {
            InputSource.run(event, hover.blur);
          }
        },
      },
      children: [child],
    ),
  );
}
