@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored listbox roves focus, selects, submits and resets', (
    tester,
  ) async {
    tester.pumpComponent(
      form(id: 'form', [
        SdkPrimitive(
          definition: listboxPrimitive,
          options: const SdkListboxOptions.declarative(
            defaultValue: ['b'],
            name: 'fruit',
          ),
          builder: (instance) {
            final parts = instance.parts;
            final root = parts.root.resolve(null);
            final hidden = parts.formInput.resolve(null);
            Component item(String value, String label) {
              final props = ListboxItemProps(value, label: label);
              final view = parts.item.resolve(props);
              return SdkPrimitivePart(
                slot: 'item',
                properties: {'value': value, 'label': label},
                builder: (_) => li(
                  id: value,
                  attributes: {
                    'role': 'option',
                    'tabindex': view.active ? '0' : '-1',
                    'aria-selected': '${view.selected}',
                  },
                  events: {
                    'click': (_) => parts.item.resolve(props).press(),
                    'focus': (_) => parts.item.resolve(props).focused(),
                  },
                  [Component.text(label)],
                ),
              );
            }

            return div([
              SdkDomPart(
                slot: 'root',
                tag: 'ul',
                id: 'list',
                attributes: const {'role': 'listbox'},
                events: {
                  'keydown': (event) {
                    final e = event as web.KeyboardEvent;
                    if (parts.root
                        .resolve(null)
                        .key(e.key, shift: e.shiftKey)) {
                      e.preventDefault();
                    }
                  },
                },
                children: [
                  item('a', 'Apple'),
                  item('b', 'Banana'),
                  item('c', 'Cherry'),
                ],
              ),
              for (final value in hidden.values)
                input(type: InputType.hidden, name: hidden.name, value: value),
              if (root.value.isEmpty) span([]),
            ]);
          },
        ),
      ]),
    );
    await pumpEventQueue();
    await pumpEventQueue();
    web.HTMLElement el(String id) =>
        web.document.getElementById(id) as web.HTMLElement;
    final owner = el('form') as web.HTMLFormElement;
    expect(el('b').getAttribute('aria-selected'), 'true');
    expect(el('b').getAttribute('tabindex'), '0');

    el('b').focus();
    el('b').dispatchEvent(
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
    expect(web.document.activeElement, el('c'));
    expect(el('c').getAttribute('aria-selected'), 'true');
    expect(web.FormData(owner).get('fruit') as String?, 'c');

    el('a').click();
    await pumpEventQueue();
    expect(web.FormData(owner).get('fruit') as String?, 'a');

    owner.reset();
    await pumpEventQueue();
    await Future<void>.delayed(Duration.zero);
    await pumpEventQueue();
    expect(web.FormData(owner).get('fruit') as String?, 'b');
  });
}
