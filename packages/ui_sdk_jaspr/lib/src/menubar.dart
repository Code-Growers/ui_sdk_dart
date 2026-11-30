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
              (web.document.getElementById('${prefix(c.active!)}-trigger')
                      as web.HTMLElement?)
                  ?.focus();
          },
        },
        [
          for (final e in c.entries)
            if (e.disabled || c.disabled)
              button(
                type: ButtonType.button,
                disabled: true,
                attributes: {'role': 'menuitem', 'aria-haspopup': 'menu'},
                [.text(e.label)],
              )
            else
              div(
                events: {
                  'focusin': (_) => c.activate(e.id),
                  'pointerenter': (_) {
                    if (c.open != null) c.activate(e.id, openMenu: true);
                  },
                },
                [
                  SdkMenu(
                    id: prefix(e.id),
                    label: e.label,
                    controller: e.menu,
                    modality: c.modality,
                    modalGroupId: id,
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
