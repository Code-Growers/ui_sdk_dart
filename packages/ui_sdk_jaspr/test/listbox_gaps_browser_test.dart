@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'focus_fixture.dart';

web.HTMLElement _el(String id) =>
    web.document.getElementById(id) as web.HTMLElement;

void _key(web.Element target, String key) => target.dispatchEvent(
  web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
  ),
);

const _letters = [
  SelectOption('a', 'Alpha'),
  SelectOption('b', 'Beta', disabled: true),
  SelectOption('c', 'Gamma'),
  SelectOption('d', 'Delta'),
];

void main() {
  // Ported from listbox-root.test.ts.
  testClient('the root is a listbox that says how it selects', (tester) async {
    tester.pumpComponent(
      div([
        SdkListbox(
          id: 'single',
          label: 'Single',
          controller: ListboxController(const [SelectOption('a', 'A')]),
        ),
        SdkListbox(
          id: 'several',
          label: 'Several',
          horizontal: true,
          controller: ListboxController(const [
            SelectOption('a', 'A'),
          ], multiple: true),
        ),
      ]),
    );
    await pumpEventQueue();
    final single = _el('single');
    expect(single.getAttribute('role'), 'listbox');
    expect(single.getAttribute('tabindex'), '-1');
    expect(single.getAttribute('aria-orientation'), 'vertical');
    expect(single.getAttribute('data-orientation'), 'vertical');
    expect(single.hasAttribute('aria-multiselectable'), isFalse);
    final several = _el('several');
    expect(several.getAttribute('aria-multiselectable'), 'true');
    expect(several.getAttribute('aria-orientation'), 'horizontal');
    expect(several.getAttribute('data-orientation'), 'horizontal');
  });

  testClient('a disabled listbox has no tab stop', (tester) async {
    tester.pumpComponent(
      SdkListbox(
        id: 'l',
        label: 'Toppings',
        controller: ListboxController(const [
          SelectOption('basil', 'Basil'),
          SelectOption('cheese', 'Cheese'),
        ], disabled: true),
      ),
    );
    await pumpEventQueue();
    final root = _el('l');
    expect(root.getAttribute('aria-disabled'), 'true');
    expect(root.getAttribute('data-disabled'), '');
    expect(root.getAttribute('tabindex'), '-1');
    final options = root.querySelectorAll('[role=option]');
    for (var i = 0; i < options.length; i++) {
      expect((options.item(i) as web.Element).getAttribute('tabindex'), '-1');
    }
  });

  // Ported from listbox-virtual-focus.test.ts.
  Future<(web.HTMLElement, ListboxController, String? Function())> setup(
    ClientTester tester, {
    List<String> initial = const [],
  }) async {
    final c = ListboxController(_letters, initial: initial, automatic: false);
    tester.pumpComponent(
      div([
        SdkListbox(id: 'l', label: 'Letter', controller: c, virtualFocus: true),
        button(id: 'after', [.text('After')]),
      ]),
    );
    await pumpEventQueue();
    final root = _el('l');
    String? pointsAt() {
      final id = root.getAttribute('aria-activedescendant');
      return id == null ? null : web.document.getElementById(id)?.textContent;
    }

    return (root, c, pointsAt);
  }

  testClient("the list is the tab stop, and its options aren't", (
    tester,
  ) async {
    final (root, _, _) = await setup(tester);
    expect(root.getAttribute('tabindex'), '0');
    expect(_el('l-a').getAttribute('tabindex'), isNot('0'));
    expect(_el('l-a').tabIndex, -1);
  });

  testClient(
    'the pointer moves the highlight, but not onto a disabled option',
    (tester) async {
      final (root, _, pointsAt) = await setup(tester, initial: ['a']);
      focusOn(root);
      await pumpEventQueue();
      void hover(String value) => _el('l-$value').dispatchEvent(
        web.PointerEvent(
          'pointermove',
          web.PointerEventInit(bubbles: true, pointerType: 'mouse'),
        ),
      );
      hover('b');
      await pumpEventQueue();
      expect(pointsAt(), 'Alpha');
      hover('c');
      await pumpEventQueue();
      expect(pointsAt(), 'Gamma');
    },
  );

  testClient('keys move the highlight while focus stays on the list', (
    tester,
  ) async {
    final (root, c, pointsAt) = await setup(tester, initial: ['a']);
    focusOn(root);
    await pumpEventQueue();
    expect(pointsAt(), 'Alpha');
    _key(root, 'ArrowDown');
    await pumpEventQueue();
    expect(web.document.activeElement, root);
    expect(pointsAt(), 'Gamma');
    _key(root, 'End');
    await pumpEventQueue();
    expect(pointsAt(), 'Delta');
    _key(root, 'Enter');
    await pumpEventQueue();
    expect(c.value, ['d']);
    expect(web.document.activeElement, root);
  });

  testClient('leaving the list drops the highlight', (tester) async {
    final (root, _, _) = await setup(tester);
    focusOn(root);
    await pumpEventQueue();
    expect(root.hasAttribute('aria-activedescendant'), isTrue);
    focusOn(_el('after'));
    await pumpEventQueue();
    expect(root.hasAttribute('aria-activedescendant'), isFalse);
  });

  // Ported from highlight-from-code.test.ts (the DOM half).
  const statuses = [
    SelectOption('backlog', 'Backlog'),
    SelectOption('todo', 'Todo', disabled: true),
    SelectOption('done', 'Done'),
  ];

  testClient(
    'a listbox highlights an option from code, or gives it the tab stop while focus is outside',
    (tester) async {
      final c = ListboxController(statuses, automatic: false);
      tester.pumpComponent(SdkListbox(id: 's', label: 'Status', controller: c));
      await pumpEventQueue();
      c.highlight('done');
      await pumpEventQueue();
      expect(_el('s-done').getAttribute('tabindex'), '0');
      expect(web.document.activeElement, web.document.body);
      focusOn(_el('s-backlog'));
      await pumpEventQueue();
      c.highlight('done');
      await pumpEventQueue();
      expect(web.document.activeElement, _el('s-done'));
      expect(c.active, 'done');
      c.highlight('todo');
      await pumpEventQueue();
      expect(c.active, 'done');
      expect(c.value, isEmpty);
    },
  );

  testClient(
    'a listbox called from a control that just took focus gives the option the tab stop',
    (tester) async {
      final c = ListboxController(const [
        SelectOption('backlog', 'Backlog'),
        SelectOption('done', 'Done'),
      ], automatic: false);
      tester.pumpComponent(
        div([
          SdkListbox(id: 's', label: 'Status', controller: c),
          button(id: 'control', [.text('Control')]),
        ]),
      );
      await pumpEventQueue();
      final control = _el('control');
      control.addEventListener(
        'focus',
        ((web.Event _) => c.highlight('done')).toJS,
      );
      focusOn(_el('s-backlog'));
      await pumpEventQueue();
      focusOn(control);
      await pumpEventQueue();
      expect(web.document.activeElement, control);
      expect(_el('s-done').getAttribute('tabindex'), '0');
    },
  );
}
