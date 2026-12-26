// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'input_event.dart' show isKeyEvent;
import 'scrollbar_press.dart';
import 'client_render.dart';
import 'pointer_position.dart';
import 'input_source.dart';
import 'dom_observation.dart'
    show nativeObservationSections, popupObservationRow;
import 'observation_names.dart' show primitiveObservationName;
import 'portal.dart';
import 'dialog_layer.dart';
import 'dialog_back.dart';
import 'popup_focus.dart';
import 'keep_focus.dart';
import 'popup_focus_target.dart';
import 'popup_return_focus.dart';
import 'dom_tree.dart';
import 'document_scroll_lock.dart';
import 'viewport.dart'
    show
        PopupKeyboardViewport,
        focusSheetFieldOnTouch,
        measureOpeningViewport,
        isIOS;
import 'primitive.dart' show SdkObservationScope;

import 'dart:async';

import 'controller_view.dart';
import 'disclosure_panel.dart' show waitForExitMotion, waitForElementMotion;
import 'shortcuts.dart';

import 'package:universal_web/js_interop.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Native modal dialog, including top-layer placement and browser focus containment.
class SdkDialog<P, R> extends StatefulComponent {
  const SdkDialog({
    super.key,
    required this.id,
    this.container,
    required this.title,
    this.trigger,
    this.triggerShortcut,
    bool? modal,
    this.trapFocus = false,
    this.presentation = PopupPresentation.popover,
    this.finalFocusSelector,
    this.finalFocusTarget,
    this.keepMounted = false,
    this.onOpenChangeComplete,
    required this.controller,
    required this.content,
    this.payload,
    this.description,
    this.closeLabel = 'Close',
    this.closeAction,
    this.closeValue,
    this.pendingAnnouncement = 'Loading',
    this.dialogAttributes = const {},
    this.panelBuilder,
    this.initialFocusSelector,
    this.initialFocusTarget,
    this.focusPanelOnOpen = false,
    this.returnFocus = true,
    this.persistentElements = const [],
    this.resolvePersistentElements,
    this.defaultParts = true,
    this.scrollViewport = false,
    this.placedViewport = false,
    this.viewportAttributes = const {},
    this.observe = true,
    this.describedBy,
  }) : modal = modal ?? !trapFocus;

  /// Whether the panel renders its own title, description and close button.
  /// A typed dialog renders authored parts instead.
  final bool defaultParts;

  /// Scrolls tall content in a viewport that covers the available window.
  final bool scrollViewport;

  /// Uses the authored viewport in dialog and sheet presentations.
  final bool placedViewport;

  /// Attributes for the full-window scroll viewport.
  final Map<String, String> viewportAttributes;

  /// Whether this component reports the dialog to agents itself.
  final bool observe;

  /// Overrides the id of the element that describes the panel.
  final String? describedBy;

  /// CSS selectors evaluated on opening. Use [resolvePersistentElements] for
  /// elements held by another component or returned by an integration.
  final List<String> persistentElements;
  final Iterable<web.Element> Function()? resolvePersistentElements;
  final List<Component> Function(List<Component> children)? panelBuilder;
  final Map<String, String> dialogAttributes;
  final String? container;
  final String id, title, closeLabel;
  final String? trigger, triggerShortcut;

  /// Keep Tab and Shift+Tab inside the dialog while the page remains interactive.
  /// Passing [modal] as true still requests full modal behavior.
  final bool trapFocus;
  final bool modal, keepMounted;
  final void Function(bool open)? onOpenChangeComplete;
  final PopupPresentation presentation;
  final String? finalFocusSelector;
  final String? description, initialFocusSelector;
  final PopupFocusTarget? initialFocusTarget, finalFocusTarget;

  /// Focus the panel itself when no initial focus target or selector is supplied.
  final bool focusPanelOnOpen;

  /// Whether the SDK restores focus after dismissal or removal.
  final bool returnFocus;
  final P? payload;
  final R? closeValue;
  final String pendingAnnouncement;
  final FutureOr<void> Function()? closeAction;
  final DialogController<P, R> controller;
  final Component Function(P? payload) content;
  @override
  State<SdkDialog<P, R>> createState() => _DialogState<P, R>();
}

class _ParentDialog extends InheritedComponent {
  const _ParentDialog({required this.controller, required super.child});
  final DialogController<dynamic, dynamic> controller;
  @override
  bool updateShouldNotify(_ParentDialog old) => controller != old.controller;
}

class _DialogState<P, R> extends State<SdkDialog<P, R>> {
  final observationRoot = GlobalNodeKey<web.HTMLElement>();
  final observationTitle = GlobalNodeKey<web.HTMLElement>();
  final layer = DialogLayer();
  final input = InputSource();
  final scrollLock = DocumentScrollLock();
  final focusTrap = PopupFocusTrap();
  late final focusRecovery = PopupFocusRecovery(
    () => c.isOpen && (!(component.modal || c.alert) || layer.top),
    (panel) => popupTabStops(panel).firstOrNull,
  );
  late final keyboard = PopupKeyboardViewport(
    () => setState(() {}),
    sheet: () => sheet && c.isOpen ? element : null,
  );
  final observation = ValueObservationBinding<bool>();

  DialogController<P, R> get c => component.controller;
  web.HTMLDialogElement? get element =>
      web.document.getElementById(component.id) as web.HTMLDialogElement?;
  web.HTMLElement? opener;
  PopupFocusOrigin? focusOrigin;
  final returnPath = PopupReturnPath();
  bool wasOpen = false, backdropDown = false, exiting = false;
  int transition = 0;
  int? focusOrder;
  Object? lastOwner;

  web.Animation? drawerFade;

  Future<void> fadeScrollDrawer(
    web.HTMLDialogElement el, {
    required bool open,
  }) async {
    drawerFade?.cancel();
    final fade = drawerFade = el.animate(
      {
            'opacity': open ? [0, 1] : [1, 0],
          }.jsify()!
          as JSObject,
      {'duration': 150, 'fill': 'both', 'easing': 'ease-out'}.jsify()!,
    );
    try {
      if (open) {
        fade.pause();
        fade.currentTime = 0.toJS;
        final firstFrame = Completer<void>();
        web.window.requestAnimationFrame(
          ((num _) {
            if (identical(drawerFade, fade)) fade.play();
            firstFrame.complete();
          }).toJS,
        );
        await firstFrame.future;
      }
      if (identical(drawerFade, fade)) await fade.finished.toDart;
    } catch (_) {
      // Reopening, closing, or removing the drawer cancels the previous fade.
    } finally {
      if (open && identical(drawerFade, fade)) {
        fade.cancel();
        drawerFade = null;
      }
    }
  }

  bool get fadeDrawer =>
      component.dialogAttributes['data-driver'] == 'scroll-snap' &&
      web.window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  Future<void> opened(int revision) async {
    if (!mounted || transition != revision || !c.isOpen) return;
    applyNative();
    final el = element;
    if (el != null) {
      if (fadeDrawer) {
        await fadeScrollDrawer(el, open: true);
      } else {
        drawerFade?.cancel();
        drawerFade = null;
        await waitForElementMotion(el);
      }
    }
    if (mounted && transition == revision && c.isOpen) {
      component.onOpenChangeComplete?.call(true);
    }
  }

  void closing(int revision) {
    focusTrap.update(null);
    focusRecovery.update(null);
    final el = element;
    final active = web.document.activeElement;
    final returnFocus =
        component.modal ||
        c.alert ||
        active == null ||
        active == web.document.body ||
        el?.contains(active) == true;
    Future<void>? motion;
    final fade = el != null && fadeDrawer;
    if (el != null) {
      el.removeAttribute('data-open');
      el.setAttribute('data-closed', '');
      el.setAttribute('data-ending-style', '');
      motion = fade ? fadeScrollDrawer(el, open: false) : waitForExitMotion(el);
      exiting = motion != null;
    }
    void finish() {
      if (!mounted || transition != revision || c.isOpen) return;
      disarmBackdropGuard();
      exiting = false;
      el?.removeAttribute('data-ending-style');
      applyNative(returnFocus: returnFocus);
      setState(() {});
      component.onOpenChangeComplete?.call(false);
    }

    if (motion != null && el != null) {
      el.setAttribute('inert', '');
      applyNative(returnFocus: returnFocus);
      // Changing the native open state can restart CSS animations.
      if (!fade) motion = waitForExitMotion(el) ?? motion;
      motion.then((_) => finish());
    } else {
      finish();
    }
  }

  // An alert dialog has no presentation of its own.
  late bool sheet =
      !component.controller.alert &&
      component.presentation == PopupPresentation.sheet;
  double? drag;
  static final _openDialogs = <_DialogState<dynamic, dynamic>>[];

  /// When it last opened, by [PopupFocusOrder].
  int openOrder = 0;

  static bool _escapesAbove(int order, web.EventTarget? target) {
    for (final dialog in _openDialogs.reversed) {
      if (dialog.takesEscape(target)) return dialog.openOrder > order;
    }
    return false;
  }

  static bool _holdsAbove(int order, web.EventTarget? target) =>
      target != null &&
      target.isA<web.Node>() &&
      _openDialogs.any(
        (dialog) =>
            dialog.openOrder > order &&
            dialog.element?.contains(target as web.Node) == true,
      );
  static final _back = DialogBack();

  static void syncBack() {
    final top = _openDialogs.lastOrNull;
    _back.update(top?.element, (event) => top?.requestBack(event));
  }

  void requestBack(web.Event event) {
    if (_openDialogs.lastOrNull != this || _back.handledEscape) return;
    // A native close request may reach several watchers in one browser task,
    // a popup's above this dialog too.
    if (!claimBackGesture()) return;
    InputSource.run(event, () => c.close(reason: PopupReason.back));
  }

  // Nested popups can claim keyboard events before they reach the window.
  static final dialogKey = ((web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    if (event.defaultPrevented || event.isComposing) return;
    if (event.key == 'Tab') {
      for (final dialog in _openDialogs.reversed) {
        dialog.handleTab(event);
        if (event.defaultPrevented) return;
      }
      return;
    }
    if (event.key != 'Escape') return;
    for (final dialog in _openDialogs.reversed) {
      if (dialog.takesEscape(event.target)) {
        event.preventDefault();
        InputSource.run(
          event,
          () => dialog.c.close(reason: PopupReason.escapeKey),
        );
        return;
      }
    }
  }).toJS;

  void handleTab(web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    if (!c.isOpen) return;
    final el = element;
    if (el == null || !el.open || !DialogLayer.allowsInteraction(el)) return;
    if (component.modal || c.alert) {
      // Managed dialogs allow traversal to their persistent external controls.
      if (layer.top && !layer.managed) focusTrap.tab(event);
      return;
    }
    if (component.trapFocus) {
      focusTrap.tab(event);
      return;
    }
    final active = deepFocusedElement(el.ownerDocument!.activeElement);
    if (active == null) return;
    if (active.getAttribute('data-dialog-trigger') == component.id) {
      flowPopupTab(event, el, active as web.HTMLElement);
    } else if (composedClosest(
          active,
          'dialog,[popover],[data-slot=menu-content]',
        ) ==
        el) {
      final anchor =
          owningButton ??
          (opener?.isConnected == true && opener != web.document.body
              ? opener
              : web.document.getElementById('${component.id}-trigger')
                    as web.HTMLElement?);
      flowPopupTab(event, el, anchor);
    }
  }

  bool takesEscape(web.EventTarget? target) {
    final panel = element;
    if (!c.isOpen || panel == null || !panel.open) return false;
    final inside =
        target != null &&
        target.isA<web.Element>() &&
        composedClosest(target as web.Element, 'dialog') == panel;
    // A modal dialog takes Escape from anywhere on the page it covers.
    if (component.modal || c.alert) return layer.top;
    return DialogLayer.allowsInteraction(panel) &&
        (component.trapFocus || inside);
  }

  /// Escape from inside the content is handled there, before the page's
  /// own listeners hear it, whatever data-slot the content carries.
  void escapeFromContent(web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    if (event.key != 'Escape' || event.defaultPrevented || event.isComposing) {
      return;
    }
    final el = element, target = event.target;
    if (el == null ||
        target == null ||
        !target.isA<web.Element>() ||
        composedClosest(
              target as web.Element,
              'dialog,[popover],[data-slot=menu-content]',
            ) !=
            el ||
        !takesEscape(target)) {
      return;
    }
    // A popup shown above this one takes Escape first, from the document.
    final shown = web.document.querySelectorAll(':popover-open');
    for (var i = 0; i < shown.length; i++) {
      final node = shown.item(i)! as web.Element;
      if (node != el && !node.contains(el)) return;
    }
    event.preventDefault();
    InputSource.run(event, () => c.close(reason: PopupReason.escapeKey));
  }

  void unregisterOpenDialog() {
    if (!_openDialogs.remove(this)) return;
    syncBack();
    if (_openDialogs.isEmpty) {
      web.window.removeEventListener('keydown', dialogKey);
    }
  }

  late final outsideNonmodal = ((web.PointerEvent e) {
    if (!c.isOpen) return;
    // Dragging a scrollbar beside the dialog isn't a press on the page.
    if (e.pointerType != 'touch' && pressedScrollbar(e)) return;
    final target = e.target as web.Element?;
    if (component.modal || c.alert) {
      if (layer.managed &&
          layer.top &&
          target != null &&
          element?.contains(target) != true &&
          !DialogLayer.isPersistent(target)) {
        InputSource.run(e, () => c.close(reason: PopupReason.outsidePress));
      }
      return;
    }
    if (_openDialogs.lastOrNull != this ||
        !DialogLayer.allowsInteraction(element) ||
        DialogLayer.isPersistent(target) ||
        !c.outsideCloses(modal: component.trapFocus)) {
      return;
    }
    if (target != null &&
        element?.contains(target) != true &&
        composedClosest(
              target,
              '[data-dialog-trigger]',
            )?.getAttribute('data-dialog-trigger') !=
            component.id) {
      InputSource.run(e, () => c.close(reason: PopupReason.outsidePress));
    }
  }).toJS;
  void presentation() {
    sheet = !c.alert && component.presentation.resolvesToSheet;
  }

  bool get focusPanel =>
      (component.focusPanelOnOpen ||
          c.openingReason == PopupReason.triggerPress &&
              c.openingSource == ChangeSource.touch) &&
      component.initialFocusTarget == null &&
      component.initialFocusSelector == null;

  Iterable<web.Element> _matches(String selector) sync* {
    final nodes = web.document.querySelectorAll(selector);
    for (var i = 0; i < nodes.length; i++) {
      yield nodes.item(i)! as web.Element;
    }
  }

  bool _warnedInsideForm = false;

  /// In development (with asserts on), warns once when the dialog renders
  /// inside a form: its fields belong to that form, as upstream says.
  void _warnInsideForm(web.HTMLElement el) {
    assert(() {
      if (!_warnedInsideForm && el.parentElement?.closest('form') != null) {
        _warnedInsideForm = true;
        // ignore: avoid_print
        print(
          'dialog "${component.id}": The content renders inside a form, so '
          'its fields belong to that form and Enter in one can submit it. '
          'Pass `container` to render it elsewhere.',
        );
      }
      return true;
    }());
  }

  void applyNative({bool returnFocus = true}) {
    if (!mounted || !kIsWeb) return;
    final el = element;
    focusTrap.update(
      c.isOpen && (component.modal || component.trapFocus || c.alert)
          ? el
          : null,
    );
    focusRecovery.update(c.isOpen ? el : null);
    if (el == null) return;
    _warnInsideForm(el);
    if (!exiting || c.isOpen) layer.finishExit();
    scrollLock.update(
      (c.isOpen || exiting) && (component.modal || c.alert),
      modal: el,
    );
    if (c.isOpen) {
      PopupFocusOrder.mark(el, openOrder);
      if (!_openDialogs.contains(this)) {
        if (_openDialogs.isEmpty) {
          web.window.addEventListener('keydown', dialogKey);
        }
        _openDialogs.add(this);
      }
      final opening = !el.open;
      if (opening) {
        opener = owningButton ?? web.document.activeElement as web.HTMLElement?;
      }
      final primary = web.document.getElementById(
        '${component.id}-trigger',
      ) as web.HTMLElement?;
      returnPath.bind(el);
      returnPath.remember(
        owningButton ??
            (returnPath.anchor == null
                ? primary ?? focusOrigin?.element
                : null),
      );
      if (component.modal || c.alert) {
        layer.releaseChild();
        layer.show(
          el,
          [
            for (final selector in component.persistentElements)
              ..._matches(selector),
            ...?component.resolvePersistentElements?.call(),
          ],
          // Dialogs opened from inside this one stay above it.
          under: [
            for (final open in _openDialogs)
              if (open != this && open.opensFrom(c)) open.layer,
          ],
        );
      } else {
        layer.release();
        if (el.matches(':modal')) el.close();
        if (!el.open) el.show();
        // A nonmodal child rendered outside the dialog it opened from stays
        // usable when that dialog turns modal.
        if (_openDialogs.any(
          (open) =>
              open != this &&
              opensFrom(open.c) &&
              open.element?.contains(el) == false,
        )) {
          layer.showChild(el);
        }
      }
      syncBack();
      if (!opening) return;
      if (focusPanel) {
        el.focus();
        return;
      }
      final selector =
          component.initialFocusSelector ??
          (c.alert ? '[data-dialog-close],[data-slot=close]' : null);
      final initial =
          component.initialFocusTarget?.call() ??
          (selector == null
              ? null
              : el.querySelector(selector) as web.HTMLElement?);
      initial?.focus();
      // An initial focus on what can't take it, like a disabled button,
      // focuses the content rather than leaving the browser's first pick.
      if (initial != null &&
          deepFocusedElement(web.document.activeElement) != initial) {
        el.focus();
      }
      selectFilledField(el);
    } else if (!layer.showingExit) {
      unregisterOpenDialog();
      if (!el.open && !el.matches(':modal')) {
        layer.release();
        return;
      }
      layer.close(el, animate: exiting);
      final target = opener != web.document.body ? opener : null;
      final primary = web.document.getElementById(
        '${component.id}-trigger',
      ) as web.HTMLElement?;
      final revision = transition;
      final owner = c, origin = focusOrigin, path = returnPath;
      focusOrigin = null;
      PopupFocusOrder.restore(context, focusOrder, () {
        if (!returnFocus ||
            !mounted ||
            !component.returnFocus ||
            owner != c ||
            revision != transition ||
            c.isOpen ||
            // One that opened over this one before the close keeps the focus
            // it took.
            focusOrder != null && PopupFocusOrder.heldAbove(openOrder, el)) {
          return;
        }
        final chosen = component.finalFocusSelector == null
            ? null
            : web.document.querySelector(component.finalFocusSelector!)
                  as web.HTMLElement?;
        if (component.finalFocusTarget != null ||
            chosen != null ||
            component.modal ||
            c.alert ||
            web.document.activeElement == web.document.body ||
            el.contains(web.document.activeElement)) {
          PopupFocusOrigin.restore(
            chosen: chosen,
            resolveChosen: component.finalFocusTarget?.call,
            origin: origin,
            trigger: target ?? path.anchor,
            path: path,
            panel: el,
            fallback: primary,
          );
        }
      });
      opener = null;
    }
  }

  /// Whether this dialog was opened from inside [ancestor]'s content.
  bool opensFrom(DialogController<dynamic, dynamic> ancestor) {
    final seen = <DialogController<dynamic, dynamic>>{};
    for (var at = parent; at != null && seen.add(at);) {
      if (identical(at, ancestor)) return true;
      at = _openDialogs
          .where((open) => identical(open.c, at))
          .firstOrNull
          ?.parent;
    }
    return false;
  }

  web.HTMLElement? get owningButton => switch (c.openingTrigger) {
    final GlobalNodeKey<web.HTMLButtonElement> key => key.currentNode,
    // An authored trigger part.
    final web.HTMLElement element when element.isConnected => element,
    _ => null,
  };

  void prepareOpening() {
    final reason = c.openingReason;
    focusOrigin =
        reason == null ||
            reason == PopupReason.imperative ||
            reason == PopupReason.shortcut
        ? PopupFocusOrigin.capture(shortcut: reason == PopupReason.shortcut)
        : null;
    returnPath.open(
      preferBefore:
          reason == null ||
          reason == PopupReason.imperative ||
          focusOrigin != null,
    );
    if (component.modal || c.alert) DocumentScrollLock.measureBeforeOpen();
    measureOpeningViewport(web.window);
    PopupFocusOrder.opened();
    openOrder = PopupFocusOrder.current;
  }

  void changed() {
    if (c.isOpen) {
      if (lastOwner != c.openingTrigger) {
        focusOrigin = null;
        if (kIsWeb && wasOpen) returnPath.remember(owningButton);
      }
      lastOwner = c.openingTrigger;
    }
    opener = owningButton ?? opener;
    final changed = wasOpen != c.isOpen;
    wasOpen = c.isOpen;
    if (changed && kIsWeb) {
      final revision = ++transition;
      if (c.isOpen) {
        prepareOpening();
        exiting = false;
        element?.removeAttribute('data-ending-style');
        presentation();
        context.binding.addPostFrameCallback(() => opened(revision));
      } else {
        returnPath.close();
        unregisterOpenDialog();
        focusOrder = c.closedByOwner ? PopupFocusOrder.current : null;
        closing(revision);
      }
    }
    setState(() {});
  }

  DialogController<dynamic, dynamic>? parent;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    parent = context
        .dependOnInheritedComponentOfExactType<_ParentDialog>()
        ?.controller;
    c.bindParent(parent);
  }

  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) c.addListener(changed);
    if (kIsWeb) input.attach();
    if (kIsWeb) {
      web.document.addEventListener('pointerdown', outsideNonmodal, true.toJS);
    }
    if (kIsWeb && c.isOpen) {
      prepareOpening();
      presentation();
      wasOpen = true;
      final revision = ++transition;
      context.binding.addPostFrameCallback(() => opened(revision));
    }
  }

  @override
  void didUpdateComponent(SdkDialog<P, R> old) {
    super.didUpdateComponent(old);
    if (kIsWeb &&
        c.isOpen &&
        (old.modal != component.modal ||
            old.trapFocus != component.trapFocus ||
            old.persistentElements != component.persistentElements ||
            old.resolvePersistentElements !=
                component.resolvePersistentElements)) {
      context.binding.addPostFrameCallback(applyNative);
    }
    if (old.controller != c) {
      focusOrigin = null;
      old.controller.removeListener(changed);
      unmountPopupController(old.controller);
      c.bindParent(parent);
      if (rendersOnClient(context)) c.addListener(changed);
      wasOpen = c.isOpen;
      if (kIsWeb && wasOpen) {
        prepareOpening();
      }
      context.binding.addPostFrameCallback(applyNative);
    }
  }

  @override
  void dispose() {
    if (kIsWeb && c.isOpen && wasOpen && component.returnFocus) {
      PopupFocusOrder.restoreOnUnmount(
        element,
        opener,
        component.finalFocusSelector,
        resolveChosen: component.finalFocusTarget?.call,
        origin: focusOrigin,
        path: returnPath,
      );
    }
    returnPath.close();
    focusTrap.update(null);
    focusRecovery.update(null);
    keyboard.dispose();
    drawerFade?.cancel();
    drawerFade = null;
    if (kIsWeb) input.dispose();
    if (kIsWeb) layer.release();
    if (kIsWeb) disarmBackdropGuard();
    scrollLock.release();
    observation.dispose();
    if (kIsWeb) unregisterOpenDialog();
    if (kIsWeb) {
      web.document.removeEventListener(
        'pointerdown',
        outsideNonmodal,
        true.toJS,
      );
    }
    c.removeListener(changed);
    unmountPopupController(c);
    super.dispose();
  }

  web.EventListener? _guardDown, _guardClick;
  bool _swallowClick = false;

  /// While a modal dialog a backdrop press closed animates out, it's inert, so
  /// presses fall through to the page. Those on its backdrop are swallowed, so
  /// a double click that dismissed it can't land on the page beneath.
  void armBackdropGuard() {
    disarmBackdropGuard();
    final down = ((web.PointerEvent e) {
      _swallowClick = false;
      final el = element;
      if (!exiting || c.isOpen || el == null) {
        disarmBackdropGuard();
        return;
      }
      final b = el.getBoundingClientRect();
      if (e.clientX < b.left ||
          e.clientX > b.right ||
          e.clientY < b.top ||
          e.clientY > b.bottom) {
        e.preventDefault();
        _swallowClick = true;
      }
    }).toJS;
    final click = ((web.MouseEvent e) {
      // A key's click, like Space on a trigger, has no press to swallow.
      if (_swallowClick && e.detail != 0) {
        e.preventDefault();
        e.stopPropagation();
      }
      _swallowClick = false;
    }).toJS;
    _guardDown = down;
    _guardClick = click;
    web.window.addEventListener('pointerdown', down, true.toJS);
    web.window.addEventListener('click', click, true.toJS);
  }

  void disarmBackdropGuard() {
    _swallowClick = false;
    if (_guardDown case final down?) {
      web.window.removeEventListener('pointerdown', down, true.toJS);
    }
    if (_guardClick case final click?) {
      web.window.removeEventListener('click', click, true.toJS);
    }
    _guardDown = _guardClick = null;
  }

  bool outside(web.MouseEvent e) {
    if (e.target != e.currentTarget) return false;
    if (hasScrollViewport) return true;
    final b = element!.getBoundingClientRect();
    return e.viewportX < b.left ||
        e.viewportX > b.right ||
        e.viewportY < b.top ||
        e.viewportY > b.bottom;
  }

  bool get hasScrollViewport =>
      !c.alert &&
      component.dialogAttributes['data-slot'] != 'drawer-content' &&
      (component.placedViewport || component.scrollViewport && !sheet);

  @override
  Component build(BuildContext context) {
    if (kIsWeb) keyboard.update(c.isOpen || exiting || component.keepMounted);
    c.syncTriggerPresentation(
      modal: component.modal,
      exiting: exiting,
      exitTrigger: lastOwner,
    );
    if (c.isOpen || !exiting) lastOwner = c.openingTrigger;
    final sheetSurface =
        sheet || component.dialogAttributes['data-slot'] == 'drawer-content';
    final scrollViewport = hasScrollViewport;
    final id = component.id;
    final depth = c.stackDepth;
    web.NodeList triggers() => popupTriggers('data-dialog-trigger', id);
    web.Element? agentTrigger(web.NodeList nodes) {
      final primary = web.document.getElementById('$id-trigger');
      return component.trigger != null && canUsePopupTrigger(primary)
          ? primary
          : availablePopupTrigger(nodes);
    }

    Iterable<web.HTMLButtonElement> mountedTriggers() => c.mountedTriggers
        .whereType<GlobalNodeKey<web.HTMLButtonElement>>()
        .map((key) => key.currentNode)
        .nonNulls;
    if (component.observe) {
      c.bindObservation(
        observation,
        SdkObservationScope.of(
          context,
          placement: observation,
          attributes: {
            ...component.dialogAttributes,
            if (hasScrollViewport) ...component.viewportAttributes,
          },
        ),
        label: component.title,
        resolveLabel: !kIsWeb
            ? null
            : () {
                final root = observationRoot.currentNode;
                if (root == null) return component.title;
                final panel = element;
                final title = observationTitle.currentNode;
                final buttons = mountedTriggers().toSet();
                return primitiveObservationName({
                  'root': {root},
                  if (panel != null) 'content': {panel},
                  if (title != null) 'title': {title},
                  if (buttons.isNotEmpty) 'trigger': buttons,
                });
              },
        resolveRow: () => !kIsWeb
            ? null
            : popupObservationRow(
                observationRoot.currentNode,
                mountedTriggers(),
                active:
                    (c.openingTrigger is GlobalNodeKey<web.HTMLButtonElement>)
                    ? (c.openingTrigger as GlobalNodeKey<web.HTMLButtonElement>)
                          .currentNode
                    : null,
                contents: [?element],
              ),
        resolveSections: () =>
            nativeObservationSections(observationRoot.currentNode),
        payload: component.payload,
        disabled: () {
          if (!kIsWeb || c.isOpen) return false;
          final nodes = triggers();
          return (component.trigger != null || nodes.length > 0) &&
              agentTrigger(nodes) == null;
        },
        triggerInReach: () =>
            kIsWeb &&
            !component.modal &&
            !c.alert &&
            agentTrigger(triggers()) != null,
        openFromTrigger: !kIsWeb
            ? null
            : () {
                final nodes = triggers();
                if (nodes.length == 0 && component.trigger == null) {
                  return c.open(payload: component.payload) != null;
                }
                dispatchAgentPopupOpen(agentTrigger(nodes));
                return c.isOpen;
              },
      );
    }
    final parts = <Component>[
      if (sheet)
        div(
          attributes: {
            'data-slot': 'dialog-handle',
            'aria-hidden': 'true',
            'style': 'touch-action:none;height:1rem',
          },
          events: {
            'pointerdown': (e) {
              final event = e as web.PointerEvent;
              if (event.button != 0) return;
              drag = event.viewportY;
              capturePointer(
                (event.currentTarget as web.Element),
                event.pointerId,
              );
            },
            'pointerup': (e) {
              final start = drag;
              drag = null;
              if (start != null &&
                  dismissSheetDrag(
                    (e as web.PointerEvent).viewportY - start,
                    element!.offsetHeight.toDouble(),
                  )) {
                InputSource.run(e, () => c.close(reason: PopupReason.swipe));
              }
            },
            'pointercancel': (_) => drag = null,
          },
          [],
        ),
      if (component.defaultParts)
        h2(key: observationTitle, id: '$id-title', [.text(component.title)]),
      if (component.description case final description?
          when component.defaultParts)
        p(id: '$id-description', [.text(description)]),
      if (c.isOpen || component.keepMounted || exiting)
        _ParentDialog(controller: c, child: component.content(c.payload)),
      if (component.defaultParts)
        button(
          type: ButtonType.button,
          attributes: {
            'data-dialog-close': '',
            if (c.pendingAction != null) ...{
              'aria-disabled': 'true',
              'aria-busy': 'true',
            },
            if (c.actionError('close') != null) 'data-error': '',
          },
          events: {
            'click': (event) => InputSource.run(
              event,
              () => c.pressClose(
                value: component.closeValue,
                action: component.closeAction,
              ),
            ),
          },
          [.text(component.closeLabel)],
        ),
      if (c.announcePending)
        span(
          attributes: {'role': 'status'},
          [.text(component.pendingAnnouncement)],
        ),
    ];
    return div(key: observationRoot, [
      if (component.trigger case final label?)
        SdkDialogTrigger(
          id: '$id-trigger',
          dialogId: id,
          label: label,
          controller: c,
          payload: component.payload,
          shortcut: component.triggerShortcut,
        ),
      SdkPortal(
        container: component.container,
        onMount: applyNative,
        child: Component.element(
          tag: 'dialog',
          id: id,
          attributes: {
            ...component.dialogAttributes,
            if (scrollViewport) ...component.viewportAttributes,
            if (scrollViewport) ...{
              'data-slot': 'dialog-viewport',
              if (!c.isOpen && !exiting) 'hidden': '',
            },
            // Let the native opening focus the panel before it considers editors.
            if (c.isOpen && focusPanel) 'autofocus': '',
            if (!c.alert) 'data-presentation': sheet ? 'sheet' : 'dialog',
            if (c.nested) 'data-nested': '',
            if (depth > 0) 'data-nested-open': '',
            if (keyboard.covered) 'data-keyboard': '',
            'style': [
              if (!scrollViewport)
                if (component.dialogAttributes['style'] case final style?)
                  style,
              if (scrollViewport)
                'position:fixed;inset:0;margin:0;padding:0;width:100%;height:100%;'
                    'max-width:none;max-height:none;box-sizing:border-box;'
                    'background:transparent;border:0;overflow:auto;overscroll-behavior:contain',
              if (scrollViewport)
                if (component.viewportAttributes['style'] case final style?)
                  style,
              if (sheet && !scrollViewport) 'position:fixed;inset:auto 0 var(--keyboard-inset,0px);margin:0;width:100%;max-width:100%;max-height:var(--visual-viewport-height,100dvh);box-sizing:border-box',
              '--dialog-stack:$depth',
              if (sheetSurface)
                keyboard.sheetCss
              else if (keyboard.css.isNotEmpty)
                keyboard.css,
            ].join(';'),

            // Preserve the browser-owned attribute when Jaspr patches a resized modal.
            if (c.isOpen) 'data-open': '' else 'data-closed': '',
            if (exiting) ...{'inert': '', 'data-ending-style': ''},
            if (layer.usesPopover) 'popover': 'manual',
            if (kIsWeb && (c.isOpen || exiting) && element?.open == true)
              'open': '',
            'aria-labelledby': '$id-title',
            if (component.modal || c.alert) 'aria-modal': 'true',
            if (c.alert) 'role': 'alertdialog',
            if (component.describedBy ??
                    (component.description == null ? null : '$id-description')
                case final describedBy?)
              'aria-describedby': describedBy,
          },
          events: {
            if (kIsWeb && c.isOpen && sheetSurface && isIOS)
              'touchend': (event) {
                if (c case DrawerController(dragging: true)) return;
                if (drag == null) focusSheetFieldOnTouch(event);
              },
            if (c.isOpen)
              'submit': (e) => submitPopupForm<R>(
                e,
                (value) => InputSource.run(
                  e,
                  () => c.close(value: value, reason: PopupReason.closePress),
                ),
              ),
            'cancel': (e) {
              e.preventDefault();
              if (_back.android && e.isTrusted) {
                requestBack(e);
              } else {
                InputSource.run(
                  e,
                  () => c.close(reason: PopupReason.escapeKey),
                );
              }
            },
            'keydown': (e) {
              if (isKeyEvent(e)) escapeFromContent(e as web.KeyboardEvent);
            },
            'pointerdown': (e) => backdropDown = outside(e as web.MouseEvent),
            'click': (e) {
              if (backdropDown && outside(e as web.MouseEvent)) {
                InputSource.run(
                  e,
                  () => c.close(reason: PopupReason.outsidePress),
                );
                if (exiting && !c.isOpen && (component.modal || c.alert)) {
                  armBackdropGuard();
                }
              }
              backdropDown = false;
            },
            'close': (_) {
              final native = element;
              if (c.isOpen && native?.open == false) {
                // A `method="dialog"` form a handler stopped closed it
                // natively, with its submitter's value.
                final value = native!.returnValue;
                native.returnValue = '';
                if (!c.close(
                  value: value.isNotEmpty && value is R ? value as R : null,
                  reason: PopupReason.closePress,
                )) {
                  applyNative();
                }
              }
            },
          },
          children: scrollViewport
              ? [
                  div(
                    attributes: {
                      'data-slot':
                          component.dialogAttributes['data-slot'] ??
                          'dialog-content',
                      'data-viewport': '',
                      'style': [
                        if (sheet)
                          'position:absolute;inset:auto 0 var(--keyboard-inset,0px);'
                              'max-height:var(--visual-viewport-height,100dvh);overflow:auto',
                        if (component.dialogAttributes['style']
                            case final style?)
                          style,
                      ].join(';'),
                    },
                    component.panelBuilder?.call(parts) ?? parts,
                  ),
                ]
              : component.panelBuilder?.call(parts) ?? parts,
        ),
      ),
    ]);
  }
}

const _selectableTypes = {'text', 'search', 'url', 'tel', 'email', 'password'};

/// Like Tab, landing on a filled text field selects its text, so typing
/// replaces it, as in a rename dialog. A field whose popup is open, like a
/// combobox input, keeps what was typed.
void selectFilledField(web.Element panel) {
  final active = deepFocusedElement(web.document.activeElement);
  if (active == null ||
      !panel.contains(active) ||
      !active.isA<web.HTMLInputElement>()) {
    return;
  }
  final field = active as web.HTMLInputElement;
  if (_selectableTypes.contains(field.type) &&
      field.value.isNotEmpty &&
      field.getAttribute('aria-expanded') != 'true') {
    field.select();
  }
}

/// Whether Escape on [target] goes to an open dialog that opened after
/// [order], like an alert dialog a menu item opened before focus moved into
/// it.
bool escapesDialogAbove(int order, web.EventTarget? target) =>
    _DialogState._escapesAbove(order, target);

/// Whether [target] is inside an open dialog that opened after [order].
bool insideDialogAbove(int order, web.EventTarget? target) =>
    _DialogState._holdsAbove(order, target);

class SdkDialogTrigger<P, R> extends StatefulComponent {
  const SdkDialogTrigger({
    super.key,
    required this.id,
    required this.dialogId,
    required this.label,
    required this.controller,
    this.payload,
    this.shortcut,
    this.disabled = false,
    this.focusableWhenDisabled = false,
    this.child,
  });
  final String id, dialogId, label;
  final String? shortcut;

  /// The trigger's content in place of [label]. An [SdkShortcutKeys.inherited]
  /// part in it shows [shortcut].
  final Component? child;
  final P? payload;
  final bool disabled, focusableWhenDisabled;
  final DialogController<P, R> controller;
  @override
  State<SdkDialogTrigger<P, R>> createState() => _DialogTrigger<P, R>();
}

class _DialogTrigger<P, R> extends State<SdkDialogTrigger<P, R>> {
  late void Function() detachTrigger;
  final triggerKey = GlobalNodeKey<web.HTMLButtonElement>();
  void attachTrigger() => detachTrigger = component.controller.registerTrigger(
    triggerKey,
    enabled: () =>
        !component.disabled &&
        (!kIsWeb || canUsePopupTrigger(triggerKey.currentNode)),
  );
  late final key = ((web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    final w = component, keys = w.shortcut, el = triggerKey.currentNode;
    if (keys == null ||
        el == null ||
        w.disabled ||
        event.repeat ||
        event.defaultPrevented ||
        el.matches(':disabled') ||
        el.closest('[inert],[hidden]') != null) {
      return;
    }
    final layer = web.document.activeElement?.closest(':modal');
    if (layer != null && layer.id != w.dialogId && !layer.contains(el)) return;
    final press = shortcutPress(event);
    if (press.inInput && !press.control && !press.alt && !press.meta ||
        !matchesShortcut(press, keys, apple: appleShortcuts)) {
      return;
    }
    event.preventDefault();
    InputSource.run(
      event,
      () => w.controller.pressFrom(
        triggerKey,
        payload: w.payload,
        shortcut: true,
      ),
    );
  }).toJS;
  @override
  void initState() {
    super.initState();
    attachTrigger();
    if (kIsWeb && component.shortcut != null) {
      web.document.addEventListener('keydown', key);
    }
  }

  @override
  void didUpdateComponent(SdkDialogTrigger<P, R> old) {
    super.didUpdateComponent(old);
    if (old.controller != component.controller) {
      detachTrigger();
      attachTrigger();
    }
    if (!kIsWeb) return;
    if (old.shortcut == null && component.shortcut != null) {
      web.document.addEventListener('keydown', key);
    }
    if (old.shortcut != null && component.shortcut == null) {
      web.document.removeEventListener('keydown', key);
    }
  }

  @override
  void dispose() {
    detachTrigger();
    if (kIsWeb) web.document.removeEventListener('keydown', key);
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final w = component;
    return ControllerView(
      controller: w.controller,
      builder: () {
        final state = w.controller.triggerState(triggerKey);
        return button(
          key: triggerKey,
          id: w.id,
          type: ButtonType.button,
          disabled: w.disabled && !w.focusableWhenDisabled,
          attributes: {
            'aria-haspopup': 'dialog',
            if (state.expanded case final expanded?)
              'aria-expanded': '$expanded',
            if (state.controls) 'aria-controls': w.dialogId,
            if (state.open) 'data-open': '' else 'data-closed': '',
            if (w.disabled) 'data-disabled': '',
            'data-dialog-trigger': w.dialogId,
            if (w.disabled) 'aria-disabled': 'true',
            if (w.shortcut != null)
              'aria-keyshortcuts': ariaKeyshortcuts(
                w.shortcut!,
                apple: appleShortcuts,
              ),
          },
          events: {
            agentOpenPopupEvent: (event) => handleAgentPopupOpen(event, () {
              if (!w.disabled) {
                w.controller.openFrom(
                  triggerKey,
                  payload: w.payload,
                  reason: PopupReason.imperative,
                );
              }
            }),
            'click': (event) {
              if (!w.disabled) {
                InputSource.run(
                  event,
                  () => w.controller.pressFrom(triggerKey, payload: w.payload),
                );
              }
            },
          },
          [
            SdkShortcutScope(
              keys: w.shortcut,
              child: w.child ?? .text(w.label),
            ),
          ],
        );
      },
    );
  }
}

/// Mount once inside the app's view to answer queued confirmation requests.
class SdkConfirmHost extends StatefulComponent {
  const SdkConfirmHost({
    super.key,
    required this.child,
    this.queue,
    required this.id,
  });
  final Component child;
  final ConfirmQueue<ConfirmOptions>? queue;
  final String id;
  @override
  State<SdkConfirmHost> createState() => _ConfirmHost();
}

class _ConfirmScope extends InheritedComponent {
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
  final scope = context.dependOnInheritedComponentOfExactType<_ConfirmScope>();
  if (scope == null) {
    throw StateError('Mount SdkConfirmHost above the requesting control.');
  }
  return scope.queue(options, signal);
}

class _ConfirmHost extends State<SdkConfirmHost> {
  final _localQueue = ConfirmQueue<ConfirmOptions>();
  ConfirmQueue<ConfirmOptions> get queue => component.queue ?? _localQueue;

  /// The question open when the current run of clicks began.
  int? _clickedSession;

  /// Whether [event] continues a double click that began on an earlier
  /// question, so it doesn't answer one that just took its place.
  bool _staleClick(web.Event event) {
    final session = queue.controller.sessionNumber;
    if ((event as web.UIEvent).detail > 1) return _clickedSession != session;
    _clickedSession = session;
    return false;
  }

  @override
  Component build(BuildContext context) {
    final controller = queue.controller;
    final dialog = ControllerView(
      controller: controller,
      builder: () {
        final options = controller.payload;
        return SdkDialog<ConfirmOptions, String>(
          id: component.id,
          controller: controller,
          title: options?.title ?? '',
          description: options?.description,
          closeLabel: options?.cancelLabel ?? 'Cancel',
          initialFocusSelector: '[data-dialog-close]',
          // Only a person answers it, and only the queue opens it.
          observe: false,
          dialogAttributes: const {'data-agent-hidden': ''},
          content: (question) => question == null
              ? const Component.fragment([])
              : button(
                  type: ButtonType.button,
                  events: {
                    'click': (event) {
                      if (_staleClick(event)) return;
                      InputSource.run(
                        event,
                        () => controller.close(
                          value: 'confirm',
                          reason: PopupReason.closePress,
                        ),
                      );
                    },
                  },
                  [.text(question.confirmLabel)],
                ),
        );
      },
    );
    return _ConfirmScope(
      queue,
      child: Component.fragment([component.child, dialog]),
    );
  }
}
