@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  for (final horizontal in [false, true]) {
    for (final keep in [false, true]) {
      testClient(
        'initial and keyboard reveal stay inside the list (horizontal=$horizontal, keep=$keep)',
        (tester) async {
          final style =
              web.document.createElement('style') as web.HTMLStyleElement;
          style.textContent = horizontal
              ? '#choices {display:flex;direction:rtl;width:150px;overflow-x:auto;scroll-padding:4px} #choices > [role=option] {flex:none;width:50px}'
              : '#choices {height:90px;overflow-y:auto;scroll-padding:4px} #choices [role=option] {height:26px}';
          web.document.head!.append(style);
          addTearDown(() => style.remove());
          final c = ListboxController(
            [for (var i = 0; i < 50; i++) SelectOption('$i', 'Item $i')],
            initial: ['35'],
          );
          tester.pumpComponent(
            div(
              id: 'page',
              attributes: {'style': 'height:150px;overflow:auto'},
              [
                div(attributes: {'style': 'height:300px'}, []),
                SdkListbox(
                  id: 'choices',
                  label: 'Choices',
                  controller: c,
                  horizontal: horizontal,
                  keepInView: keep,
                  virtualFocus: true,
                ),
              ],
            ),
          );
          await pumpEventQueue();
          final root =
              web.document.getElementById('choices') as web.HTMLElement;
          final page = web.document.getElementById('page') as web.HTMLElement;
          num offset() => horizontal ? root.scrollLeft.abs() : root.scrollTop;
          void check(String id) {
            expect(page.scrollTop, 0);
            final row = web.document
                .getElementById('choices-$id')!
                .getBoundingClientRect();
            final box = root.getBoundingClientRect();
            if (horizontal) {
              expect(
                row.left >= box.left - 1 && row.right <= box.right + 1,
                keep,
              );
            } else {
              expect(
                row.top >= box.top - 1 && row.bottom <= box.bottom + 1,
                keep,
              );
            }
          }

          check('35');
          expect(web.document.activeElement, isNot(root));
          expect(offset() > 0, keep);
          void press(String key) => root.dispatchEvent(
            web.KeyboardEvent(
              'keydown',
              web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
            ),
          );
          press('End');
          await pumpEventQueue();
          expect(c.active, '49');
          check('49');
          press('Home');
          await pumpEventQueue();
          expect(offset(), 0);
          expect(page.scrollTop, 0);
        },
      );
    }
  }

  testClient(
    'typing searches visible option content and ignores keys from nested listboxes',
    (tester) async {
      final list = ListboxController(const [
        SelectOption('a', 'One'),
        SelectOption('b', 'Two'),
      ]);
      tester.pumpComponent(
        SdkListbox(
          id: 'typed',
          label: 'Places',
          controller: list,
          itemBuilder: (option, _, _) => span([
            if (option.value == 'a')
              span(id: 'nested-list', attributes: {'role': 'listbox'}, []),
            span(attributes: {'aria-hidden': 'true'}, [.text('Hint')]),
            .text(option.value == 'a' ? 'Paris' : 'Zürich'),
          ]),
        ),
      );
      await pumpEventQueue();
      void key(web.Element element) => element.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'z', bubbles: true),
        ),
      );
      key(web.document.getElementById('nested-list')!);
      expect(list.active, 'a');
      key(web.document.getElementById('typed-a')!);
      await pumpEventQueue();
      expect(list.active, 'b');
      expect(web.document.activeElement?.id, 'typed-b');
    },
  );

  testClient('agent list items follow mounted options across groups', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final list = ListboxController(const [
      SelectOption('a', 'Almond', group: 'Nuts'),
      SelectOption('b', 'Brazil nut', group: 'Nuts', disabled: true),
      SelectOption('y/z', 'Yuzu', group: 'Fruit'),
    ]);
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkListbox(id: 'foods', label: 'Foods', controller: list),
      ),
    );
    await pumpEventQueue();
    final before = registry.snapshot().single;
    expect(before.items.map((item) => item.value), ['a', 'b', 'y/z']);
    final almond = web.document.getElementById('foods-a')!;
    final yuzu = web.document.getElementById('foods-y%2Fz')!;
    almond.parentElement!.insertBefore(yuzu, almond);
    final after = registry.snapshot(itemLimit: 2).single;
    expect(after.items.map((item) => item.label), ['Yuzu', 'Almond']);
    expect(after.moreItems, 1);
    expect(after.ref, before.ref);
    final all = registry.query(within: 'Foods').single.items;
    expect(all.map((item) => item.value), ['a', 'b', 'y/z']);
    expect(all[1].disabled, isTrue);
    almond.setAttribute('style', 'display: contents');
    final label = web.document.createElement('span')..textContent = 'Almond';
    almond.appendChild(label);
    Iterable<String> visible() =>
        registry.snapshot().single.items.map((item) => item.value);
    expect(visible(), ['y/z', 'a', 'b']);
    label.setAttribute('data-agent-secret', '');
    expect(visible(), ['y/z', 'b']);
    label.removeAttribute('data-agent-secret');
    label.setAttribute('style', 'visibility: hidden');
    expect(visible(), ['y/z', 'b']);
    label.removeAttribute('style');
    almond.setAttribute('data-ending-style', '');
    expect(visible(), ['y/z', 'b']);
    almond.removeAttribute('data-ending-style');
    expect(visible(), ['y/z', 'a', 'b']);
    almond.setAttribute('hidden', '');
    expect(registry.snapshot().single.items.map((item) => item.value), [
      'y/z',
      'b',
    ]);
    expect(list.options.map((option) => option.value), ['a', 'b', 'y/z']);
  });

  testClient(
    'a required external listbox moves real focus, submits and resets',
    (tester) async {
      final c = ListboxController(const [
        SelectOption('a', 'Alpha'),
        SelectOption('b', 'Beta'),
      ], required: true);
      tester.pumpComponent(
        div([
          form(id: 'target', []),
          SdkListbox(
            id: 'tags',
            label: 'Tags',
            controller: c,
            name: 'tag',
            form: 'target',
          ),
        ]),
      );
      await pumpEventQueue();
      final f = web.document.getElementById('target') as web.HTMLFormElement;
      expect(f.checkValidity(), false);
      final first = web.document.getElementById('tags-a') as web.HTMLElement;
      first.focus();
      first.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'ArrowDown', bubbles: true),
        ),
      );
      await pumpEventQueue();
      expect(web.document.activeElement?.id, 'tags-b');
      expect(c.value, ['b']);
      expect(f.checkValidity(), true);
      expect((f.querySelectorAll('input').length), 0);
      expect(web.FormData(f).has('tag'), true);
      f.reset();
      await pumpEventQueue();
      expect(c.value, isEmpty);
      expect(f.checkValidity(), false);
      expect(web.FormData(f).has('tag'), false);
    },
  );
}
