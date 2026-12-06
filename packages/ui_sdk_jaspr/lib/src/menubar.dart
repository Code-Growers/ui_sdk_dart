import 'input_event.dart' show isKeyEvent;

import 'package:universal_web/js_interop.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'controller_view.dart';
import 'menu.dart';
import 'popup_geometry.dart' show popupPointerPosition;
import 'shortcuts.dart' show appleShortcuts;

class SdkMenubar extends StatefulComponent {
  const SdkMenubar({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.observe = true,
  });
  final String id, label;
  final MenubarController controller;

  /// Registers the menubar for agent observation. A typed primitive that
  /// hosts the menubar observes it instead.
  final bool observe;
  @override
  State<SdkMenubar> createState() => _MenubarState();
}

class _MenubarState extends State<SdkMenubar> {
  late MenubarPointer pointer;
  MenubarController get controller => component.controller;
  @override
  void initState() {
    super.initState();
    pointer = MenubarPointer(controller);
  }

  @override
  void didUpdateComponent(SdkMenubar old) {
    super.didUpdateComponent(old);
    if (old.controller != controller) {
      pointer.dispose();
      pointer = MenubarPointer(controller);
    }
  }

  @override
  void dispose() {
    pointer.dispose();
    super.dispose();
  }

  @override
  Component build(BuildContext context) => ControllerView<String?>(
    controller: controller,
    bindObservation: component.observe
        ? (binding, registry) => controller.bindObservation(
            binding,
            registry,
            label: component.label,
          )
        : null,
    builder: () {
      final c = controller;
      String prefix(String value) =>
          '${component.id}-${Uri.encodeComponent(value)}';
      void track(web.Event raw, {bool moving = false, bool leaving = false}) {
        final event = raw as web.PointerEvent;
        if (event.pointerType == 'touch' || moving && !pointer.crossing) return;
        final el = (event.target as web.Element).closest(
          '[data-menubar-trigger]',
        );
        if (el == null) {
          if (!leaving &&
              (event.target as web.Element).closest('[role=menu]') != null) {
            pointer.stop();
          }
          return;
        }
        if (el.closest('[role=menubar]') != event.currentTarget) return;
        final related = event.relatedTarget;
        if (!moving &&
            related != null &&
            related.isA<web.Node>() &&
            el.contains(related as web.Node)) {
          return;
        }
        final id = el.getAttribute('data-menubar-trigger')!;
        final position = popupPointerPosition(event);
        if (leaving) {
          pointer.leave(id, position);
          return;
        }
        final open = c.open;
        final panel = open == null || !pointer.crossing
            ? null
            : web.document.getElementById('${prefix(open)}-popup');
        final rect = panel?.getBoundingClientRect();
        pointer.point(
          id,
          position,
          rect == null
              ? null
              : (
                  x: rect.left,
                  y: rect.top,
                  width: rect.width,
                  height: rect.height,
                ),
          () {
            final held = c.held;
            if (held != null &&
                web.document.activeElement?.id != '${prefix(held)}-trigger') {
              c.releasePointer(held);
            }
            if (c.pointAt(id)) (el as web.HTMLElement).focus();
          },
        );
      }

      return div(
        id: component.id,
        attributes: {
          'role': 'menubar',
          'aria-label': component.label,
          'aria-orientation': c.vertical ? 'vertical' : 'horizontal',
          'data-orientation': c.vertical ? 'vertical' : 'horizontal',
          if (c.disabled) 'data-disabled': '',
          if (c.open != null) 'data-open': '',
          'data-slot': 'menubar-root',
        },
        events: {
          'pointerover': (event) => track(event),
          'pointerout': (event) => track(event, leaving: true),
          'pointermove': (event) => track(event, moving: true),
          'keydown': (event) {
            // A keydown with no key, like the one autofill sends, isn't a key.
            if (!isKeyEvent(event)) return;
            final e = event as web.KeyboardEvent,
                rtl =
                    web.window
                        .getComputedStyle(event.currentTarget as web.Element)
                        .direction ==
                    'rtl';
            final first = c.vertical
                    ? 'ArrowUp'
                    : rtl
                    ? 'ArrowRight'
                    : 'ArrowLeft',
                last = c.vertical
                    ? 'ArrowDown'
                    : rtl
                    ? 'ArrowLeft'
                    : 'ArrowRight';
            if (e.key == first || e.key == last) {
              c.move(e.key == first ? -1 : 1);
            } else if (e.key == 'Home' || e.key == 'End') {
              c.edge(e.key == 'End');
            } else {
              return;
            }
            e.preventDefault();
            if (c.open == null && c.active != null) {
              (web.document.getElementById(
                '${prefix(c.active!)}-trigger',
              ) as web.HTMLElement?)?.focus();
            }
          },
        },
        [
          for (final e in c.entries)
            if (e.disabled || c.disabled)
              button(
                type: ButtonType.button,
                id: '${prefix(e.id)}-trigger',
                events: {
                  'focusout': (_) => c.releasePointer(e.id),
                  'keydown': (event) {
                    if (isKeyEvent(event) &&
                        (event as web.KeyboardEvent).key == 'Escape') {
                      c.releasePointer(e.id);
                    }
                  },
                },
                attributes: {
                  'role': 'menuitem',
                  'aria-haspopup': 'menu',
                  'aria-disabled': 'true',
                  'data-disabled': '',
                  if (e.shortcut case final keys? when keys.isNotEmpty)
                    'aria-keyshortcuts': ariaKeyshortcuts(
                      keys,
                      apple: appleShortcuts,
                    ),
                  'data-menubar-trigger': e.id,
                  'tabindex': c.active == e.id ? '0' : '-1',
                },
                [.text(e.label)],
              )
            else
              div(
                events: {'focusin': (_) => c.activate(e.id)},
                [
                  SdkMenu(
                    id: prefix(e.id),
                    label: e.label,
                    controller: e.menu,
                    triggerShortcut: e.shortcut,
                    modality: c.modality,
                    modalGroupId: component.id,
                    shouldRestoreFocus: () => c.held == null,
                    triggerTabIndex: c.active == e.id ? 0 : -1,
                    triggerAttributes: {
                      'role': 'menuitem',
                      'data-menubar-trigger': e.id,
                    },
                    verticalBar: c.vertical,
                  ),
                ],
              ),
        ],
      );
    },
  );
}
