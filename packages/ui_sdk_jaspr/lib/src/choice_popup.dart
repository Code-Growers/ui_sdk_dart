import 'input_event.dart' show isKeyEvent;
import 'pointer_position.dart';
import 'popup_return_focus.dart';
import 'part_styles.dart';
import 'keep_focus.dart';
import 'list_option_reveal.dart';
import 'popup_geometry.dart';
import 'dialog_layer.dart';
import 'dialog_back.dart' show PopupBack;
import 'disclosure_panel.dart' show waitForExitMotion, waitForElementMotion;
import 'portal.dart';
import 'document_scroll_lock.dart';
import 'viewport.dart'
    show PopupKeyboardViewport, focusSheetFieldOnTouch, isIOS;

import 'dart:async';

import 'popup_focus.dart' show focusedIdInside, refocusById;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

class ChoicePopup extends StatefulComponent {
  const ChoicePopup({
    required this.anchorId,
    required this.controlsId,
    this.activeOptionId,
    this.ownerId,
    this.triggerId,
    this.container,
    required this.open,
    required this.children,
    required this.more,
    required this.loadMore,
    this.sheet = false,
    this.modality,
    this.keepMounted = false,
    this.label,
    this.onDismiss,
    this.onOpenChangeComplete,
    this.onRestoreFocus,
    this.onFocusOut,
    this.returnPath,
    this.onKey,
    this.side = PopupSide.bottom,
    this.gap = 4,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.anchorElement,
    this.alignedItemId,
    this.arrow,
    this.arrowPadding = 6,
    this.returnFocus,
    this.initialFocus,
    this.align = PopupAlign.start,
    this.inputModality,
    this.onPointerModality,
  });
  final PopupReturnPath? returnPath;

  /// Written as `data-modality`: how the user works in the popup now.
  final String? inputModality;

  /// Hears pointer presses and moves on the popup, for [inputModality].
  final void Function(web.Event)? onPointerModality;
  final String anchorId, controlsId;
  final String? ownerId, triggerId, activeOptionId;
  final String? container;
  final void Function()? returnFocus;
  final Component? arrow;
  final double arrowPadding;
  final bool open, more, sheet, keepMounted;
  final PopupModality? modality;
  bool get modal =>
      modality == PopupModality.modal || (modality == null && sheet);
  final String? label;
  final void Function(PopupReason)? onDismiss;
  final void Function(bool)? onOpenChangeComplete;
  final void Function(void Function() restore)? onRestoreFocus;
  final void Function(web.KeyboardEvent)? onKey;
  final void Function(web.Event)? onFocusOut;
  final web.HTMLElement? Function()? initialFocus;
  final List<Component> children;
  final void Function() loadMore;
  final PopupSide side;
  final double gap, alignOffset, collisionPadding;
  final web.HTMLElement? Function()? anchorElement;
  final String? alignedItemId;
  final PopupAlign align;
  @override
  State<ChoicePopup> createState() => _ChoicePopup();
}

class _ChoicePopup extends State<ChoicePopup> {
  final popoverNode = GlobalNodeKey<web.HTMLElement>();
  final dialogNode = GlobalNodeKey<web.HTMLDialogElement>();
  GlobalNodeKey<web.HTMLElement> get node =>
      component.modal ? dialogNode : popoverNode;
  web.ResizeObserver? observer;
  double? alignedCenter;
  late final anchorWatch = PopupAnchorWatch(
    position,
    () => component.onDismiss?.call(PopupReason.anchorHidden),
  );
  late final scroll = ((web.Event _) => position()).toJS;
  void position() {
    if (!mounted || !component.open) return;
    final anchor =
            component.anchorElement?.call() ??
            web.document.getElementById(component.anchorId),
        el = node.currentNode;
    if (anchor == null || el == null) return;
    if (component.sheet) return;
    final bounds = anchorWatch.read(anchor);
    if (bounds == null) return;
    final viewport = popupViewport();
    double? alignedTop;
    if (component.alignedItemId case final id?) {
      final item = web.document.getElementById(id);
      if (item != null &&
          el.contains(item) &&
          item.getClientRects().length != 0) {
        final row = item.getBoundingClientRect();
        final panel = el.getBoundingClientRect();
        alignedCenter ??= row.top + row.height / 2 - panel.top;
        alignedTop = itemAlignedPopupTop(
          bounds,
          viewport,
          itemCenter: alignedCenter!,
          popupHeight: panel.height,
        );
      }
    }
    final aligned = alignedTop != null;
    final placingAnchor = aligned
        ? (x: bounds.x, y: alignedTop, width: bounds.width, height: 0.0)
        : bounds;
    final placement = positionPopup(
      el,
      placingAnchor,
      matchAnchorWidth: true,
      viewport: viewport,
      side: aligned ? PopupSide.bottom : component.side,
      align: aligned ? PopupAlign.start : component.align,
      gap: aligned ? 0 : component.gap,
      alignOffset: component.alignOffset,
      padding: component.collisionPadding,
      rtl: web.window.getComputedStyle(anchor).direction == 'rtl',
    );
    applyPopupArrow(
      el,
      anchor: bounds,
      placement: placement,
      selector: '[data-choice-arrow]',
      padding: component.arrowPadding,
      align: component.align,
    );
  }

  final scrollLock = DocumentScrollLock();
  late final keyboard = PopupKeyboardViewport(
    () => setState(() {}),
    sheet: () => component.sheet && component.open ? node.currentNode : null,
  );
  final modalLayer = DialogLayer();
  web.EventTarget? consumedOutsidePress;
  late final outsideClick = ((web.MouseEvent event) {
    final target = consumedOutsidePress;
    consumedOutsidePress = null;
    if (event.detail > 0 && target != null && event.target == target) {
      event.preventDefault();
      event.stopImmediatePropagation();
    }
  }).toJS;
  late final outside = ((web.PointerEvent event) {
    consumedOutsidePress = null;
    final target = event.target;
    if (!component.open ||
        target == null ||
        !target.isA<web.Element>() ||
        DialogLayer.isPersistent(target) ||
        node.currentNode?.contains(target as web.Node) == true) {
      return;
    }
    if (component.modal) {
      if (!modalLayer.managed || !modalLayer.top) return;
    } else {
      final id = component.ownerId;
      if (id == null ||
          web.document.getElementById(id)?.contains(target as web.Node) !=
              false) {
        return;
      }
      if (component.modality == PopupModality.pointer) {
        consumedOutsidePress = target;
        event.preventDefault();
        event.stopPropagation();
      }
    }
    component.onDismiss?.call(PopupReason.outsidePress);
  }).toJS;
  bool listening = false, exiting = false;
  int revision = 0;
  List<Component>? closingChildren;

  void complete(bool open, {Future<void>? exitMotion}) {
    final version = ++revision;
    if (open) PopupFocusOrder.opened();
    // The build already schedules placement. Only an opening-complete
    // listener needs the end of the entrance animation.
    if (open && component.onOpenChangeComplete == null) return;
    context.binding.addPostFrameCallback(() async {
      final el = node.currentNode;
      if (!mounted || revision != version || component.open != open) return;
      if (open) sync();
      if (el != null) {
        await (open
            ? waitForElementMotion(el)
            : exitMotion ?? waitForExitMotion(el));
      }
      if (!mounted || revision != version || component.open != open) return;
      if (exiting) {
        setState(() {
          exiting = false;
          closingChildren = null;
        });
        sync();
      }
      component.onOpenChangeComplete?.call(open);
    });
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      web.document.addEventListener('pointerdown', outside, true.toJS);
      web.document.addEventListener('click', outsideClick, true.toJS);
      if (component.open) complete(true);
    }
  }

  @override
  void didUpdateComponent(ChoicePopup old) {
    super.didUpdateComponent(old);
    if (!kIsWeb) return;
    if (old.modal != component.modal) {
      // The popup changes element, so focus inside it follows to the new one.
      final focused = component.open && old.open
          ? focusedIdInside((old.modal ? dialogNode : popoverNode).currentNode)
          : null;
      if (focused != null) {
        context.binding.addPostFrameCallback(
          () => Timer.run(() {
            if (mounted && component.open) refocusById(focused);
          }),
        );
      }
      modalLayer.release();
      if (dialogNode.currentNode case final dialog?
          when old.modal && dialog.open) {
        dialog.close();
      }
      detach();
      swipeStart = null;
    }
    if (old.open == component.open) return;
    exiting = false;
    closingChildren = null;
    alignedCenter = null;
    final el = node.currentNode;
    Future<void>? exitMotion;
    if (!component.open && old.modal == component.modal && el != null) {
      el.removeAttribute('data-open');
      el.setAttribute('data-closed', '');
      exitMotion = waitForExitMotion(el);
      exiting = !component.keepMounted || exitMotion != null;
      if (exiting) closingChildren = old.children;
    }
    // Release native modality before a successor focuses its content after layout.
    if (!component.open && component.modal) {
      sync();
      // Changing top layers can restart a CSS animation in Chromium.
      if (modalLayer.showingExit && el != null) {
        exitMotion = waitForExitMotion(el) ?? exitMotion;
      }
    }
    complete(component.open, exitMotion: exitMotion);
  }

  web.HTMLElement? shownOption;
  void revealOption(web.HTMLElement? panel) {
    final id = component.activeOptionId;
    final row = component.open && panel != null && id != null
        ? panel.querySelector('#${web.CSS.escape(id)}') as web.HTMLElement?
        : null;
    if (row == shownOption) return;
    if (row == null) {
      shownOption = null;
      return;
    }
    revealListOption(row, panel!);
    shownOption = row;
  }

  double? swipeStart;
  // Android's back gesture closes an open list, as a popover or a sheet.
  final back = PopupBack();
  late final focusRecovery = PopupFocusRecovery(
    () => component.open,
    (panel) =>
        panel.querySelector('[role=listbox][tabindex],input')
            as web.HTMLElement?,
    ariaDisabledLosesFocus: true,
  );

  void sync() {
    if (!mounted) return;
    final el = node.currentNode;
    focusRecovery.update(component.open ? el : null);
    back.update(
      component.open ? el : null,
      (_) => component.onDismiss?.call(PopupReason.back),
    );
    if (component.open) component.returnPath?.bind(el);
    // The trigger is rendered by the parent, but the popup owns the exit
    // animation. Keep its ARIA reference until that animation completes.
    for (final id in [component.anchorId, ?component.triggerId]) {
      final anchor = web.document.getElementById(id);
      final controls = anchor?.getAttribute('aria-controls');
      if (exiting && controls != component.controlsId) {
        anchor?.setAttribute('aria-controls', component.controlsId);
      } else if (!component.open &&
          !exiting &&
          controls == component.controlsId) {
        anchor?.removeAttribute('aria-controls');
      }
    }
    scrollLock.update(
      component.modal && (component.open || exiting),
      modal: el,
    );
    if (component.modal && el != null && el.isConnected) {
      final dialog = el as web.HTMLDialogElement;
      if (!exiting || component.open) modalLayer.finishExit();
      if (component.open &&
          !(modalLayer.managed
              ? dialog.matches(':popover-open')
              : dialog.matches(':modal'))) {
        modalLayer.show(dialog, const []);
        (component.initialFocus?.call() ??
                (dialog.querySelector('input') ??
                        dialog.querySelector('[role=listbox]'))
                    as web.HTMLElement?)
            ?.focus();
      } else if (!component.open &&
          !modalLayer.showingExit &&
          (dialog.open || listening)) {
        void restore(void Function() callback) {
          final wrap = component.onRestoreFocus;
          if (wrap != null) {
            wrap(callback);
          } else {
            callback();
          }
        }

        void returnFocus() {
          if (component.returnFocus case final custom?) {
            custom();
          } else {
            PopupFocusOrigin.restore(
              trigger: web.document.getElementById(
                component.anchorId,
              ) as web.HTMLElement?,
              panel: dialog,
              path: component.returnPath,
            );
          }
        }

        restore(() {
          modalLayer.close(dialog, animate: exiting);
          returnFocus();
        });
        scheduleMicrotask(() {
          if (mounted &&
              !component.open &&
              web.document.activeElement == web.document.body) {
            restore(returnFocus);
          }
        });
      }
    }
    if (component.open && !listening) {
      listening = true;
      observer = web.ResizeObserver((() => position()).toJS);
      if (node.currentNode case final el?) observer!.observe(el);
      web.document.addEventListener('scroll', scroll, true.toJS);
      web.window.addEventListener('resize', scroll);
      watchPopupViewport(scroll, active: true);
    } else if (!component.open) {
      detach();
    }
    position();
    revealOption(el);
  }

  void detach() {
    if (!listening) return;
    listening = false;
    observer?.disconnect();
    anchorWatch.clear();
    web.document.removeEventListener('scroll', scroll, true.toJS);
    web.window.removeEventListener('resize', scroll);
    watchPopupViewport(scroll, active: false);
  }

  @override
  void dispose() {
    focusRecovery.update(null);
    back.update(null, (_) {});
    keyboard.dispose();
    scrollLock.release();
    if (kIsWeb) {
      modalLayer.release();
      web.document.removeEventListener('pointerdown', outside, true.toJS);
      web.document.removeEventListener('click', outsideClick, true.toJS);
    }
    detach();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    if (kIsWeb) {
      keyboard.update(
        component.sheet && (component.open || exiting || component.keepMounted),
      );
    }
    if (kIsWeb) context.binding.addPostFrameCallback(sync);
    if (!component.open && !exiting && !component.keepMounted) {
      return Component.fragment([]);
    }
    return SdkPortal(
      key: ValueKey(component.modal),
      container: component.container,
      onMount: () {
        ensureHiddenPartsStyle(node.currentNode);
        sync();
      },
      child: Component.element(
        tag: component.modal ? 'dialog' : 'div',
        key: node,
        attributes: {
          'data-slot': 'choice-popup',
          if (modalLayer.usesPopover) 'popover': 'manual',
          if (modalLayer.showingExit ||
              component.modal &&
                  listening &&
                  (node.currentNode?.matches(':modal') == true ||
                      modalLayer.managed))
            'open': '',
          'data-anchor-owner': component.anchorId,
          'data-presentation': component.sheet ? 'sheet' : 'popover',
          if (component.modal && component.label != null)
            'aria-label': component.label!,
          if (component.modal) 'aria-modal': 'true',
          if (component.open) 'data-open': '' else 'data-closed': '',
          if (component.inputModality case final modality?)
            'data-modality': modality,
          if (exiting) 'inert': '',
          if (!component.open && !exiting) 'hidden': '',
          if (keyboard.covered) 'data-keyboard': '',
          'style': component.sheet
              ? '${keyboard.sheetCss}position:fixed;inset:auto 0 var(--keyboard-inset,0px);margin:0;width:100%;max-width:100%;max-height:min(85dvh,var(--visual-viewport-height,100dvh));box-sizing:border-box;overflow:auto'
              : 'position:fixed;z-index:1;inset:auto;margin:0;max-width:calc(100vw - 8px);max-height:50dvh;overflow:auto;box-sizing:border-box',
        },
        events: {
          if (component.onFocusOut case final handle?) 'focusout': handle,
          if (component.onPointerModality case final handle?) ...{
            'pointerdown': handle,
            'pointermove': handle,
          },
          if (kIsWeb && component.open && component.sheet && isIOS)
            'touchend': (event) {
              if (swipeStart == null) focusSheetFieldOnTouch(event);
            },
          if (component.modal) ...{
            'cancel': (e) {
              e.preventDefault();
              component.onDismiss?.call(PopupReason.escapeKey);
            },
            'click': (e) {
              final event = e as web.MouseEvent;
              final bounds = node.currentNode!.getBoundingClientRect();
              if (event.target == node.currentNode &&
                  (event.viewportY < bounds.top ||
                      event.viewportY > bounds.bottom ||
                      event.viewportX < bounds.left ||
                      event.viewportX > bounds.right)) {
                component.onDismiss?.call(PopupReason.outsidePress);
              }
            },
            'keydown': (e) {
              // A keydown with no key, like the one autofill sends, isn't a key.
              if (!isKeyEvent(e)) return;
              final key = e as web.KeyboardEvent;
              if (!key.defaultPrevented &&
                  (key.target as web.Element).getAttribute('role') ==
                      'listbox') {
                component.onKey?.call(key);
              }
            },
          },
          'scroll': (e) {
            final el = e.currentTarget as web.HTMLElement;
            if (component.more &&
                el.scrollHeight - el.scrollTop - el.clientHeight <= 1) {
              component.loadMore();
            }
          },
        },
        children: [
          if (component.sheet)
            div(
              attributes: const {
                'data-slot': 'sheet-handle',
                'aria-hidden': 'true',
                'style': 'touch-action:none;height:18px',
              },
              events: {
                'pointerdown': (e) {
                  final event = e as web.PointerEvent;
                  swipeStart = event.viewportY;
                  capturePointer(
                    (event.currentTarget as web.Element),
                    event.pointerId,
                  );
                },
                'pointerup': (e) {
                  final start = swipeStart;
                  swipeStart = null;
                  if (start != null &&
                      dismissSheetDrag(
                        (e as web.PointerEvent).viewportY - start,
                        node.currentNode!.clientHeight.toDouble(),
                      )) {
                    component.onDismiss?.call(PopupReason.swipe);
                  }
                },
                'pointercancel': (_) => swipeStart = null,
              },
              [],
            ),
          if (component.arrow case final arrow? when !component.sheet)
            span(
              attributes: {
                'aria-hidden': 'true',
                'data-choice-arrow': '',
                'data-slot': 'choice-popup-arrow',
                'style': 'position:absolute;pointer-events:none',
              },
              [arrow],
            ),
          ...(closingChildren ?? component.children),
        ],
      ),
    );
  }
}
