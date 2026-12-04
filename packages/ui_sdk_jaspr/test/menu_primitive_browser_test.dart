@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored menu opens from its trigger and runs items', (
    tester,
  ) async {
    final actions = <String>[];
    tester.pumpComponent(
      SdkPrimitive(
        definition: menuPrimitive,
        options: SdkMenuOptions.declarative(
          id: 'edit',
          label: 'Edit',
          items: const [MenuEntry('copy', 'Copy'), MenuEntry('paste', 'Paste')],
          onAction: actions.add,
        ),
        builder: (instance) {
          final parts = instance.parts;
          return SdkMenuPart(
            trigger: span(id: 'label', [Component.text('Edit menu')]),
            itemBuilder: (item, _, _) {
              final view = parts.item.resolve(item.id);
              return span(
                attributes: {if (view.active) 'data-highlighted': ''},
                [Component.text(view.label)],
              );
            },
          );
        },
      ),
    );
    await pumpEventQueue();
    final trigger =
        web.document.getElementById('label')!.closest('button')
            as web.HTMLElement;
    trigger.focus();
    trigger.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(
          key: 'ArrowDown',
          bubbles: true,
          cancelable: true,
        ),
      ),
    );
    await pumpEventQueue();
    expect(trigger.getAttribute('aria-expanded'), 'true');
    final items = web.document.querySelectorAll('[data-slot=menu-item]');
    expect(items.length, 2);
    expect(
      (items.item(0) as web.Element).querySelector('[data-highlighted]'),
      isNotNull,
    );
    (items.item(1) as web.HTMLElement).click();
    await pumpEventQueue();
    expect(actions, ['paste']);
    expect(trigger.getAttribute('aria-expanded'), 'false');
  });
}
