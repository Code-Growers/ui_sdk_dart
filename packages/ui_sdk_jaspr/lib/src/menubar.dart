import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'controller_view.dart';
import 'menu.dart';

class SdkMenubar extends StatelessComponent {
  const SdkMenubar({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
  });
  final String id, label;
  final MenubarController controller;
  @override
  Component build(BuildContext context) => ControllerView<String?>(
    controller: controller,
    bindObservation: (binding, registry) =>
        controller.bindObservation(binding, registry, label: label),
    builder: () {
      final c = controller;
      String prefix(String value) => '$id-${Uri.encodeComponent(value)}';
      void pointAt(String id, web.PointerEvent event) {
        if (event.pointerType == 'touch') return;
        final held = c.held;
        if (held != null &&
            web.document.activeElement?.id != '${prefix(held)}-trigger') {
          c.releasePointer(held);
        }
        if (c.pointAt(id)) (event.currentTarget as web.HTMLElement).focus();
      }

      return div(
        id: id,
        attributes: {
          'role': 'menubar',
          'aria-label': label,
          'aria-orientation': c.vertical ? 'vertical' : 'horizontal',
          'data-slot': 'menubar-root',
        },
        events: {
          'keydown': (event) {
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
            if (e.key == first || e.key == last)
              c.move(e.key == first ? -1 : 1);
            else if (e.key == 'Home' || e.key == 'End')
              c.edge(e.key == 'End');
            else {
              return;
            }
            e.preventDefault();
            if (c.open == null && c.active != null)
              (web.document.getElementById(
                '${prefix(c.active!)}-trigger',
              ) as web.HTMLElement?)?.focus();
          },
        },
        [
          for (final e in c.entries)
            if (e.disabled || c.disabled)
              button(
                type: ButtonType.button,
                id: '${prefix(e.id)}-trigger',
                events: {
                  'pointerenter': (event) =>
                      pointAt(e.id, event as web.PointerEvent),
                  'focusout': (_) => c.releasePointer(e.id),
                  'keydown': (event) {
                    if ((event as web.KeyboardEvent).key == 'Escape')
                      c.releasePointer(e.id);
                  },
                },
                attributes: {
                  'role': 'menuitem',
                  'aria-haspopup': 'menu',
                  'aria-disabled': 'true',
                  'tabindex': c.active == e.id ? '0' : '-1',
                },
                [.text(e.label)],
              )
            else
              div(
                events: {
                  'focusin': (_) => c.activate(e.id),
                  'pointerenter': (event) =>
                      pointAt(e.id, event as web.PointerEvent),
                },
                [
                  SdkMenu(
                    id: prefix(e.id),
                    label: e.label,
                    controller: e.menu,
                    modality: c.modality,
                    modalGroupId: id,
                    shouldRestoreFocus: () => c.held == null,
                    triggerTabIndex: c.active == e.id ? 0 : -1,
                    triggerAttributes: const {'role': 'menuitem'},
                    verticalBar: c.vertical,
                  ),
                ],
              ),
        ],
      );
    },
  );
}
