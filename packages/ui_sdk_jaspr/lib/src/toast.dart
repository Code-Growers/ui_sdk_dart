import 'input_event.dart' show isKeyEvent;
import 'input_source.dart';
import 'client_render.dart';
import 'part_styles.dart' show ensureToastProgressStyle;

import 'dart:async';

import 'pointer_position.dart';
import 'dialog_layer.dart';
import 'primitive.dart' show SdkObservationScope;
import 'disclosure_panel.dart' show waitForExitMotion;
import 'shortcuts.dart';
import 'viewport.dart' show PopupKeyboardViewport;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'selectable_text_stub.dart'
    if (dart.library.js_interop) 'selectable_text_web.dart';

class SdkToastRegion extends StatefulComponent {
  const SdkToastRegion({
    super.key,
    required this.id,
    required this.toaster,
    this.label = 'Notifications',
    this.closeLabel = 'Close',
    this.pendingAnnouncement = 'Loading',
    this.maxVisible = 3,
    this.side = ToastSide.bottom,
    this.align = ToastAlign.end,
    this.shortcut = 'F6',
    this.expanded = false,
    this.pauseOnHover = true,
    this.pauseOnWindowBlur = true,
    this.placed = false,
    this.progressBuilder,
  });
  final Toaster toaster;
  final String id, label, closeLabel, pendingAnnouncement;
  final String? shortcut;
  final int maxVisible;
  final bool pauseOnHover, pauseOnWindowBlur;
  final ToastSide side;
  final ToastAlign align;
  final bool expanded, placed;

  /// Builds the visual countdown bar of a timed toast.
  final Component Function(ToastEntry toast)? progressBuilder;
  @override
  State<SdkToastRegion> createState() => _Region();
}

class _Region extends State<SdkToastRegion> {
  late ToastRegionController region;
  late final keyboard = PopupKeyboardViewport(() => setState(() {}));
  final observation = ValueObservationBinding<List<String>>();
  void Function()? releaseLayer;
  void syncLayer() {
    if (!mounted) return;
    final element = root as web.HTMLElement?;
    if (element == null) return;
    if (component.progressBuilder != null) ensureToastProgressStyle(element);
    if (component.placed && region.items.isNotEmpty) {
      if (!element.matches(':popover-open')) element.showPopover();
      releaseLayer ??= DialogLayer.keepPersistent(element, onTop: true);
    } else if (releaseLayer != null) {
      final release = releaseLayer!;
      releaseLayer = null;
      if (element.matches(':popover-open')) element.hidePopover();
      release();
    }
  }

  web.HTMLElement? previous;
  ({
    int pointer,
    double x,
    double y,
    double time,
    List<SwipeDirection> directions,
  })?
  drag;
  // The axis the running press became a swipe along, once it moved enough.
  SwipeAxis? dragAxis;
  // The toast the running press swipes.
  web.HTMLElement? dragElement;

  // A swipe cut short, like by the region going away, lets go of its toast.
  void releaseSwipe() {
    final el = dragElement;
    drag = null;
    dragAxis = null;
    dragElement = null;
    if (el == null) return;
    el.removeAttribute('data-swiping');
    el.style.removeProperty('--toast-swipe-x');
    el.style.removeProperty('--toast-swipe-y');
  }

  web.Element? get root => web.document.getElementById(component.id);
  String itemId(String id) => '${component.id}-${Uri.encodeComponent(id)}';
  void focusFirst() {
    enteredByShortcut = true;
    if (region.visible.firstOrNull case final t?) {
      (web.document.getElementById(itemId(t.id)) as web.HTMLElement?)?.focus();
    }
  }

  void restore() {
    if (previous?.isConnected == true && previous != web.document.body) {
      previous?.focus();
    } else if (root?.contains(web.document.activeElement) == true) {
      (web.document.activeElement as web.HTMLElement?)?.blur();
    }
    previous = null;
  }

  // The toasts shown at the last render, in order, so a closing one's
  // neighbours are known after it leaves.
  List<String> shown = const [];

  void refresh() {
    final before = shown;
    shown = [for (final t in region.visible) t.id];
    if (kIsWeb && root?.contains(web.document.activeElement) == true) {
      final id = web.document.activeElement
          ?.closest('[data-toast]')
          ?.getAttribute('data-toast');
      // Only the change that took the focused toast away moves focus.
      if (id != null &&
          before.contains(id) &&
          !region.visible.any((t) => t.id == id)) {
        context.binding.addPostFrameCallback(() {
          if (!mounted) return;
          // The next toast, else the one before, else back.
          final next = focusAfterClose(
            [
              for (final t in before)
                if (t == id || region.visible.any((v) => v.id == t)) t,
            ],
            id,
            null,
          );
          if (next == null) {
            restore();
          } else {
            (web.document.getElementById(itemId(next)) as web.HTMLElement?)
                ?.focus();
          }
        });
      }
    }
    setState(() {});
  }

  void listen() {
    region = ToastRegionController(
      component.toaster,
      maxVisible: component.maxVisible,
      pauseOnHover: component.pauseOnHover,
      pauseOnWindowBlur: component.pauseOnWindowBlur,
    );
    shown = [for (final t in region.visible) t.id];
    if (kIsWeb) region.attach();
    if (rendersOnClient(context)) region.addListener(refresh);
  }

  late final shortcutRegion = ToastShortcutRegion(
    keys: () => component.shortcut,
    newest: () => region.visible.firstOrNull?.order,
    focused: () => root?.contains(web.document.activeElement) == true,
  );
  late final shortcut = ((web.KeyboardEvent e) {
    if (!isKeyEvent(e)) return;
    if (e.defaultPrevented ||
        e.repeat ||
        !shortcutRegion.takes(shortcutPress(e), apple: appleShortcuts)) {
      return;
    }
    e.preventDefault();
    if (root?.contains(web.document.activeElement) == true) {
      restore();
    } else {
      previous = web.document.activeElement as web.HTMLElement?;
      focusFirst();
    }
  }).toJS;
  late final blur = ((web.Event _) => region.pause('window')).toJS,
      focus = ((web.Event _) => region.resume('window')).toJS;
  late final visibility = ((web.Event _) {
    if (web.document.hidden) {
      region.pause('page');
    } else {
      region.resume('page');
    }
  }).toJS;
  final input = InputSource();
  String? pointedToast;
  final closingUnderPointer = <String>{};
  bool hovered = false, pointerLeft = false, enteredByShortcut = false;

  void setHovered(bool next) {
    if (hovered == next) return;
    hovered = next;
    if (next) {
      region.pause('hover');
    } else {
      region.resume('hover');
    }
  }

  void releasePointer(String id) {
    if (closingUnderPointer.remove(id) &&
        closingUnderPointer.isEmpty &&
        pointerLeft) {
      setHovered(false);
    }
  }

  @override
  void initState() {
    super.initState();
    listen();
    if (kIsWeb) {
      input.attach();
      shortcutRegion.attach();
      web.document.addEventListener('keydown', shortcut);
      web.document.addEventListener('visibilitychange', visibility);
      web.window.addEventListener('blur', blur);
      web.window.addEventListener('focus', focus);
      if (web.document.hidden) region.pause('page');
    }
  }

  @override
  void didUpdateComponent(SdkToastRegion old) {
    super.didUpdateComponent(old);
    if (old.toaster != component.toaster) {
      region.dispose();
      exiting.clear();
      closingUnderPointer.clear();
      heights.clear();
      listen();
    } else {
      region.maxVisible = component.maxVisible;
      region.updatePauses(
        hover: component.pauseOnHover,
        windowBlur: component.pauseOnWindowBlur,
      );
    }
  }

  @override
  void dispose() {
    keyboard.dispose();
    releaseLayer?.call();
    observation.dispose();
    region.dispose();
    if (kIsWeb) {
      input.dispose();
      releaseSwipe();
      shortcutRegion.detach();
      web.document.removeEventListener('keydown', shortcut);
      web.document.removeEventListener('visibilitychange', visibility);
      web.window.removeEventListener('blur', blur);
      web.window.removeEventListener('focus', focus);
    }
    closingUnderPointer.clear();
    observer?.disconnect();
    super.dispose();
  }

  web.ResizeObserver? observer;
  final observed = <web.HTMLElement>{};
  final heights = <String, double>{};
  final exiting = <String, ({ToastEntry entry, Object token})>{};
  void measure() {
    final container = root as web.HTMLElement?;
    if (!mounted || container == null) return;
    double offset = 0;
    for (final row in region.items.where((r) => !r.leaving)) {
      final el =
          web.document.getElementById(itemId(row.toast.id)) as web.HTMLElement?;
      if (el == null) continue;
      if (row.index == 0 ||
          component.expanded ||
          region.expanded ||
          !heights.containsKey(row.toast.id)) {
        heights[row.toast.id] = el.offsetHeight.toDouble();
      }
      final height = heights[row.toast.id]!;
      el.style.setProperty('--toast-index', '${row.index}');
      el.style.setProperty('--toast-height', '${height}px');
      el.style.setProperty('--toast-offset', '${offset}px');
      if (row.index == 0) {
        container.style.setProperty('--toast-front-height', '${height}px');
      }
      offset += height;
    }
    container.style.setProperty('--toast-stack-height', '${offset}px');
    container.style.setProperty('--toast-count', '${region.visible.length}');
    if (region.visible.isEmpty) {
      container.style.setProperty('--toast-front-height', '0px');
    }
  }

  void observe() {
    if (!mounted) return;
    observer ??= web.ResizeObserver((() => measure()).toJS);
    final current = <web.HTMLElement>{};
    for (final row in region.items) {
      final t = row.toast;
      final el = web.document.getElementById(itemId(t.id)) as web.HTMLElement?;
      if (el == null) continue;
      current.add(el);
      if (row.leaving) {
        if (!identical(exiting[t.id]?.entry, t)) {
          final token = Object();
          exiting[t.id] = (entry: t, token: token);
          if (hovered && pointedToast == t.id) {
            closingUnderPointer.add(t.id);
          }
          (waitForExitMotion(el) ?? Future<void>.value()).then((_) {
            if (mounted && identical(exiting[t.id]?.token, token)) {
              region.finishExit(t);
              releasePointer(t.id);
            }
          });
        }
      } else {
        exiting.remove(t.id);
        releasePointer(t.id);
      }
    }
    final ids = region.items.map((r) => r.toast.id).toSet();
    heights.removeWhere((id, _) => !ids.contains(id));
    exiting.removeWhere((id, _) => !ids.contains(id));
    for (final gone
        in closingUnderPointer.where((id) => !ids.contains(id)).toList()) {
      releasePointer(gone);
    }
    for (final el in observed.difference(current)) {
      observer!.unobserve(el);
    }
    for (final el in current.difference(observed)) {
      observer!.observe(el);
    }
    observed
      ..clear()
      ..addAll(current);
    measure();
  }

  Component item(ToastEntry t, int index, bool leaving) {
    final w = component,
        c = w.toaster,
        id = itemId(t.id),
        pending = c.pending(t.id);
    final progress = region.progress(t.id);
    final progressBuilder = w.progressBuilder;
    Component action(ToastAction a, bool cancel) {
      final href = safeHref(a.href), link = href != null;
      return Component.element(
        tag: link ? 'a' : 'button',
        attributes: {
          if (link) 'href': href else 'type': 'button',
          if (pending) 'aria-busy': 'true',
          if (pending) 'aria-disabled': 'true',
          'data-agent-confirm': ?a.confirm,
        },
        events: {
          'click': (e) {
            if (pending) {
              e.preventDefault();
              return;
            }
            c.activate(t.id, cancel: cancel);
          },
        },
        children: [.text(a.label)],
      );
    }

    return div(
      id: id,
      key: ValueKey(t.id),
      attributes: {
        'data-toast': t.id,
        'data-slot': 'toast-root',
        'data-type': t.type.name,
        'tabindex': leaving ? '-1' : '0',
        if (leaving) ...{
          'data-ending-style': '',
          'data-leaving': '',
          'aria-hidden': 'true',
          'inert': '',
        } else
          'data-open': '',
        'aria-labelledby': '$id-title',
        if (t.description != null) 'aria-describedby': '$id-description',
        if (index == 0) 'data-front': '',
        if (!leaving && progress?.paused == true) 'data-paused': '',
        if (progress != null)
          'style': [
            if (t.dismissible) 'touch-action:none',
            '--toast-duration:${progress.duration.inMicroseconds / 1000}ms',
          ].join(';')
        else if (t.dismissible)
          'style': 'touch-action:none',
      },
      events: {
        'keydown': (event) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(event)) return;
          final e = event as web.KeyboardEvent;
          if (e.key == 'Escape' && t.dismissible) {
            e.preventDefault();
            e.stopPropagation();
            c.dismiss(t.id, reason: ToastDismissReason.escapeKey);
          }
        },
        'pointerenter': (_) => pointedToast = t.id,
        'pointerleave': (_) {
          if (pointedToast == t.id) pointedToast = null;
        },
        'pointerdown': (event) {
          final e = event as web.PointerEvent;
          if (!t.dismissible ||
              e.button != 0 ||
              // A second finger can't start another swipe while one swipes.
              drag != null ||
              (e.target as web.Element).closest('button,a') != null ||
              // A mouse drag from selectable text selects it instead.
              e.pointerType == 'mouse' && pressedSelectableText(e)) {
            return;
          }
          final el = e.currentTarget as web.Element;
          dragElement = el as web.HTMLElement;
          drag = (
            pointer: e.pointerId,
            x: e.viewportX,
            y: e.viewportY,
            time: e.timeStamp,
            directions: toastSwipeDirections(
              w.side,
              w.align,
              rtl: web.window.getComputedStyle(el).direction == 'rtl',
            ),
          );
          dragAxis = null;
          try {
            capturePointer((e.currentTarget as web.Element), e.pointerId);
          } catch (_) {
            // A synthetic pointer has no active pointer to capture.
          }
          region.pause('swipe');
        },
        'pointermove': (event) {
          final e = event as web.PointerEvent, d = drag;
          if (d == null || e.pointerId != d.pointer) return;
          final el = e.currentTarget as web.HTMLElement;
          final dx = e.viewportX - d.x, dy = e.viewportY - d.y;
          // A press becomes a swipe past a few pixels, on an axis with a
          // direction; on another axis it stays a press.
          final axis = dragAxis ??= swipeAxis(dx, dy, d.directions);
          if (axis == null || axis == SwipeAxis.none) return;
          final offset = swipeOffset(dx, dy, axis, d.directions);
          el.setAttribute('data-swiping', '');
          el.style.setProperty('--toast-swipe-x', '${offset.x}px');
          el.style.setProperty('--toast-swipe-y', '${offset.y}px');
        },
        'pointerup': (event) {
          final e = event as web.PointerEvent, d = drag;
          if (d == null || d.pointer != e.pointerId) return;
          final dx = e.viewportX - d.x,
              dy = e.viewportY - d.y,
              ms = (e.timeStamp - d.time).clamp(1, 1e10);
          drag = null;
          dragElement = null;
          final axis = dragAxis ?? swipeAxis(dx, dy, d.directions);
          dragAxis = null;
          region.resume('swipe');
          if (axis != null &&
              axis != SwipeAxis.none &&
              toastSwipeDismisses(
                dx,
                dy,
                vx: dx / ms,
                vy: dy / ms,
                side: w.side,
                align: w.align,
                rtl:
                    web.window
                        .getComputedStyle(e.currentTarget as web.Element)
                        .direction ==
                    'rtl',
              )) {
            c.dismiss(t.id, reason: ToastDismissReason.swipe);
          }
        },
        'lostpointercapture': (event) {
          final el = event.currentTarget as web.HTMLElement;
          el.removeAttribute('data-swiping');
          el.style.removeProperty('--toast-swipe-x');
          el.style.removeProperty('--toast-swipe-y');
          if (drag != null) {
            drag = null;
            region.resume('swipe');
          }
        },
      },
      [
        div(
          key: ValueKey(t.version),
          attributes: {
            'role': t.assertive ? 'alert' : 'status',
            'aria-atomic': 'true',
          },
          [
            div(id: '$id-title', [.text(t.title)]),
            if (t.description != null)
              div(id: '$id-description', [.text(t.description!)]),
          ],
        ),
        if (progressBuilder != null && progress != null)
          div(
            key: ValueKey(progress),
            attributes: {
              'data-slot': 'toast-progress',
              'aria-hidden': 'true',
              if (progress.paused) 'data-paused': '',
              'style': [
                '--toast-fraction:${progress.fraction}',
                '--toast-remaining:${progress.remaining.inMicroseconds / 1000}ms',
              ].join(';'),
            },
            [progressBuilder(t)],
          ),
        if (t.action case final a?) action(a, false),
        if (t.cancel != null) action(t.cancel!, true),
        if (t.dismissible && t.cancel == null)
          button(
            type: ButtonType.button,
            onClick: () =>
                c.dismiss(t.id, reason: ToastDismissReason.closePress),
            [.text(w.closeLabel)],
          ),
      ],
    );
  }

  /// The action, cancel and close buttons of the toasts on the page, which a
  /// press names by their text.
  Iterable<AgentButton> renderedButtons() {
    final element = root;
    if (!kIsWeb || element == null) return const [];
    final found = element.querySelectorAll(
      '[data-toast]:not([data-leaving]) > :is(button, a)',
    );
    return [
      for (var index = 0; index < found.length; index++)
        if ((found.item(index) as web.HTMLElement?) case final button?)
          AgentButton(
            button.textContent?.trim() ?? '',
            press: () => button.click(),
            disabled: button.getAttribute('aria-disabled') == 'true',
            confirm: button.getAttribute('data-agent-confirm'),
            key: button,
          ),
    ];
  }

  @override
  Component build(BuildContext context) {
    observation.renderedButtons = renderedButtons;
    region.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      label: component.label,
    );
    final w = component, toasts = region.visible;
    if (kIsWeb) {
      keyboard.update(true);
      context.binding.addPostFrameCallback(() {
        syncLayer();
        observe();
      });
    }
    return div(
      id: w.id,
      attributes: {
        'data-slot': 'toast-region',
        if (keyboard.covered) 'data-keyboard': '',
        if (w.placed) 'popover': 'manual',
        if (w.placed || keyboard.css.isNotEmpty)
          'style': [
            keyboard.css,
            if (w.placed) ...[
              'position:fixed;inset:auto;margin:0;padding:0;border:0;background:transparent;max-width:100vw',
              w.side == ToastSide.top ? 'top:env(safe-area-inset-top,0px)' : 'bottom:calc(var(--keyboard-inset,0px) + env(safe-area-inset-bottom,0px))',
              switch (w.align) {
                ToastAlign.start =>
                  'inset-inline-start:env(safe-area-inset-left,0px)',
                ToastAlign.end =>
                  'inset-inline-end:env(safe-area-inset-right,0px)',
                ToastAlign.center => 'inset-inline:0;margin-inline:auto',
              },
            ],
          ].join(';'),
        'data-side': w.side.name,
        'data-align': w.align.name,
        if (toasts.isNotEmpty) ...{
          'role': 'region',
          'aria-label': w.label,
          if (w.shortcut != null)
            'aria-keyshortcuts': ariaKeyshortcuts(
              w.shortcut!,
              apple: appleShortcuts,
            ),
        },
        if (w.expanded || region.expanded) 'data-expanded': '',
      },
      events: {
        'pointerenter': (_) {
          pointerLeft = false;
          setHovered(true);
        },
        'pointerleave': (_) {
          pointerLeft = true;
          if (closingUnderPointer.isEmpty) setHovered(false);
        },
        'focusin': (_) => scheduleMicrotask(() {
          if (mounted && root?.contains(web.document.activeElement) == true) {
            // A pointer click on a button inside a toast shouldn't pin the
            // stack open after the pointer leaves.
            if (enteredByShortcut || input.focusFromKeyboard) {
              region.pause('focus');
            }
          }
        }),
        'focusout': (_) => scheduleMicrotask(() {
          if (mounted && root?.contains(web.document.activeElement) != true) {
            enteredByShortcut = false;
            region.resume('focus');
          }
        }),
      },
      [
        for (final r in region.items) item(r.toast, r.index, r.leaving),
        if (region.announcePending)
          span(attributes: {'role': 'status'}, [.text(w.pendingAnnouncement)]),
      ],
    );
  }
}
