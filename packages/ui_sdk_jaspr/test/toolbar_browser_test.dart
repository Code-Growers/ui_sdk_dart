@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/src/controller_view.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

import 'remount.dart';

void main() {
  testClient(
    'segmented controls follow their toolbar without selecting on arrow keys',
    (tester) async {
      final toolbar = ToolbarController([]);
      final segments = RadioController<String>(['one', 'two'], initial: 'one');
      tester.pumpComponent(
        SdkToolbar(
          id: 'mode',
          label: 'Mode',
          controller: toolbar,
          child: div([
            const SdkToolbarMember(item: ToolbarItem.button('paste', 'Paste')),
            SdkSegmentedControl(
              id: 'segments',
              label: 'Display',
              controller: segments,
              itemBuilder: (value, _) => span([.text(value)]),
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      final first =
          web.document.getElementById('mode-paste') as web.HTMLElement;
      final one =
          web.document.getElementById('segments-radio-0') as web.HTMLElement;
      final two =
          web.document.getElementById('segments-radio-1') as web.HTMLElement;
      first.focus();
      void key(web.HTMLElement el, String key) {
        el.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
          ),
        );
      }

      key(first, 'ArrowRight');
      expect(web.document.activeElement, one);
      key(one, 'ArrowRight');
      expect(web.document.activeElement, two);
      expect(segments.value, 'one');
      two.click();
      expect(segments.value, 'two');
      await pumpEventQueue();
      expect(two.tabIndex, 0);
      expect(one.tabIndex, -1);
    },
  );

  testClient('an authored button role handles Enter and Space', (tester) async {
    var clicks = 0;
    tester.pumpComponent(
      SdkDomPart(
        slot: 'trigger',
        tag: 'div',
        attributes: const {'role': 'button', 'tabindex': '0'},
        events: {'click': (_) => clicks++},
        children: [.text('Open')],
      ),
    );
    await pumpEventQueue();
    final button = web.document.querySelector(
      '[data-slot=trigger][role=button]',
    )!;
    bool key(String type, String key) {
      final event = web.KeyboardEvent(
        type,
        web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
      );
      button.dispatchEvent(event);
      return event.defaultPrevented;
    }

    expect(key('keydown', 'Enter'), isTrue);
    expect(clicks, 1);
    expect(key('keydown', ' '), isTrue);
    expect(clicks, 1);
    key('keyup', ' ');
    expect(clicks, 2);
  });

  testClient(
    'composed toggles share the toolbar tab stop and arrow keys while the group keeps selection',
    (tester) async {
      final toolbar = ToolbarController([]);
      final align = ToggleGroupController([]);
      final wrapped = <bool>[];
      late void Function(void Function()) update;
      var showGroup = true;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkToolbar(
              id: 'tb',
              label: 'Format',
              controller: toolbar,
              child: div([
                const SdkToolbarMember(item: ToolbarItem.button('cut', 'Cut')),
                if (showGroup)
                  SdkPrimitive(
                    definition: toggleGroupPrimitive,
                    options: ToggleGroupOptions(controller: align),
                    builder: (_) => SdkDomPart(
                      slot: 'group',
                      tag: 'div',
                      dataSlot: 'toggle-group',
                      id: 'align',
                      attributes: const {'role': 'group'},
                      children: const [
                        SdkToggle(
                          id: 'left',
                          value: 'left',
                          child: Component.text('Left'),
                        ),
                        SdkToggle(
                          id: 'center',
                          value: 'center',
                          disabled: true,
                          child: Component.text('Center'),
                        ),
                        SdkToggle(
                          id: 'right',
                          value: 'right',
                          child: Component.text('Right'),
                        ),
                      ],
                    ),
                  ),
                SdkToggle(
                  id: 'wrap',
                  label: 'Wrap',
                  onChanged: wrapped.add,
                  child: const Component.text('Wrap'),
                ),
                const SdkToolbarMember(
                  item: ToolbarItem.button('more', 'More'),
                ),
              ]),
            );
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      void key(String key) => web.document.activeElement!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
        ),
      );
      List<String> stops() {
        final nodes = el('tb').querySelectorAll('[tabindex="0"]');
        return [
          for (var i = 0; i < nodes.length; i++)
            (nodes.item(i) as web.Element).id,
        ];
      }

      expect(toolbar.items, hasLength(6));
      expect(stops(), ['tb-cut']);
      expect(el('wrap').getAttribute('data-orientation'), 'horizontal');
      el('tb-cut').focus();
      final visited = <String>[];
      for (var i = 0; i < 6; i++) {
        key('ArrowRight');
        visited.add(web.document.activeElement!.id);
      }
      expect(visited, ['left', 'center', 'right', 'wrap', 'tb-more', 'tb-cut']);
      key('End');
      expect(web.document.activeElement, el('tb-more'));
      key('ArrowLeft');
      expect(web.document.activeElement, el('wrap'));
      key('Home');
      expect(web.document.activeElement, el('tb-cut'));

      el('right').click();
      await pumpEventQueue();
      expect(align.value, ['right']);
      expect(stops(), ['right']);
      el('wrap').click();
      await pumpEventQueue();
      expect(wrapped, [true]);
      expect(align.value, ['right']);
      expect(stops(), ['wrap']);
      el('center').click();
      expect(align.value, ['right']);

      align.focus('left');
      await pumpEventQueue();
      expect(web.document.activeElement, el('left'));
      expect(stops(), ['left']);

      update(() => showGroup = false);
      await pumpEventQueue();
      expect(toolbar.items, hasLength(3));
      expect(stops(), ['tb-cut']);
      el('tb-cut').focus();
      key('ArrowRight');
      expect(web.document.activeElement, el('wrap'));
      update(() => showGroup = true);
      await pumpEventQueue();
      expect(toolbar.items, hasLength(6));
      expect(el('right').getAttribute('aria-pressed'), 'true');
      key('ArrowLeft');
      expect(web.document.activeElement, el('right'));
    },
  );

  testClient(
    'built-in toggle groups join a composed toolbar without sharing item values',
    (tester) async {
      final toolbar = ToolbarController([]);
      final format = ToggleGroupController(const [
        ToggleItem('bold', 'Bold'),
        ToggleItem('italic', 'Italic', disabled: true),
      ], multiple: true);
      final heading = ToggleGroupController(const [
        ToggleItem('bold', 'Bold heading'),
      ]);
      addTearDown(format.dispose);
      addTearDown(heading.dispose);
      late void Function(void Function()) update;
      var showHeading = true;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkToolbar(
              id: 'tb',
              label: 'Edit',
              controller: toolbar,
              child: div([
                const SdkToolbarMember(
                  item: ToolbarItem.button('undo', 'Undo'),
                ),
                SdkToggleGroup(id: 'format', controller: format),
                if (showHeading)
                  SdkToggleGroup(id: 'heading', controller: heading),
              ]),
            );
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      void key(String key) => web.document.activeElement!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
        ),
      );
      List<String> stops() {
        final nodes = el('tb').querySelectorAll('[tabindex="0"]');
        return [
          for (var i = 0; i < nodes.length; i++)
            (nodes.item(i) as web.Element).id,
        ];
      }

      expect(toolbar.items, hasLength(4));
      expect(stops(), ['tb-undo']);
      el('tb-undo').focus();
      final visited = <String>[];
      for (var i = 0; i < 4; i++) {
        key('ArrowRight');
        visited.add(web.document.activeElement!.id);
      }
      expect(visited, [
        'format-bold',
        'format-italic',
        'heading-bold',
        'tb-undo',
      ]);
      el('heading-bold').click();
      await pumpEventQueue();
      expect(heading.value, ['bold']);
      expect(format.value, isEmpty);
      expect(stops(), ['heading-bold']);
      el('format-italic').click();
      expect(format.value, isEmpty);
      format.focus('bold');
      await pumpEventQueue();
      expect(web.document.activeElement, el('format-bold'));
      expect(stops(), ['format-bold']);
      key('Home');
      expect(web.document.activeElement, el('tb-undo'));
      update(() => showHeading = false);
      await pumpEventQueue();
      expect(toolbar.items, hasLength(3));
      key('End');
      expect(web.document.activeElement, el('format-italic'));
    },
  );

  testClient(
    'a disabled composed toolbar group keeps members focusable and blocks their actions',
    (tester) async {
      final toolbar = ToolbarController([]);
      var presses = 0;
      final pressed = <bool>[];
      late void Function(void Function()) update;
      var disabled = true;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkToolbar(
              id: 'tb',
              label: 'Edit',
              controller: toolbar,
              child: div([
                const SdkToolbarMember(item: ToolbarItem.button('a', 'Undo')),
                SdkToolbarGroup(
                  label: 'Format',
                  disabled: disabled,
                  child: span([
                    SdkToolbarMember(
                      item: ToolbarItem.button(
                        'b',
                        'Bold',
                        onActivate: () => presses++,
                      ),
                    ),
                    SdkToggle(
                      id: 'wrap',
                      label: 'Wrap',
                      onChanged: pressed.add,
                      child: const Component.text('Wrap'),
                    ),
                    const SdkToolbarGroup(
                      label: 'Nested',
                      child: SdkToolbarMember(
                        item: ToolbarItem.button(
                          'c',
                          'Clear',
                          focusableWhenDisabled: false,
                        ),
                      ),
                    ),
                  ]),
                ),
              ]),
            );
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      void key(String key) => web.document.activeElement!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
        ),
      );
      final groups = el('tb').querySelectorAll('[data-slot=toolbar-group]');
      expect(groups.length, 2);
      final format = groups.item(0) as web.Element;
      expect(format.getAttribute('role'), 'group');
      expect(format.getAttribute('aria-label'), 'Format');
      expect(format.getAttribute('aria-disabled'), 'true');
      expect(
        (groups.item(1) as web.Element).getAttribute('aria-disabled'),
        'true',
      );
      expect(el('tb-b').getAttribute('aria-disabled'), 'true');
      expect(el('wrap').getAttribute('aria-disabled'), 'true');
      expect(el('tb-c').hasAttribute('disabled'), true);
      expect(el('tb-a').tabIndex, 0);
      expect(toolbar.isDisabled('b'), true);
      el('tb-a').focus();
      key('ArrowRight');
      expect(web.document.activeElement, el('tb-b'));
      key('ArrowRight');
      expect(web.document.activeElement, el('wrap'));
      key('ArrowRight');
      expect(web.document.activeElement, el('tb-a'));
      el('tb-b').click();
      el('wrap').click();
      expect(presses, 0);
      expect(pressed, isEmpty);

      update(() => disabled = false);
      await pumpEventQueue();
      expect(format.hasAttribute('aria-disabled'), false);
      expect(el('tb-b').hasAttribute('aria-disabled'), false);
      expect(toolbar.isDisabled('b'), false);
      el('tb-b').click();
      el('wrap').click();
      expect(presses, 1);
      expect(pressed, [true]);
      el('wrap').focus();
      key('ArrowRight');
      expect(web.document.activeElement, el('tb-c'));
    },
  );

  testClient(
    'pressing a grouped toggle focuses it before change and exposes orientation and disabled state',
    (tester) async {
      String? focusedDuringChange;
      final controller = ToggleGroupController(
        const [
          ToggleItem('bold', 'Bold'),
          ToggleItem('italic', 'Italic'),
          ToggleItem('locked', 'Locked', disabled: true),
        ],
        vertical: true,
        onChange: (_) => focusedDuringChange = web.document.activeElement?.id,
      );
      addTearDown(controller.dispose);
      tester.pumpComponent(
        SdkToggleGroup(id: 'format', controller: controller),
      );
      await pumpEventQueue();
      web.HTMLElement item(String key) =>
          web.document.getElementById('format-$key') as web.HTMLElement;
      item('bold').focus();
      item('italic').click();
      expect(focusedDuringChange, 'format-italic');
      expect(controller.value, ['italic']);
      expect(item('italic').getAttribute('data-orientation'), 'vertical');
      expect(item('locked').hasAttribute('data-disabled'), true);
      expect(item('italic').hasAttribute('data-disabled'), false);
      final blocked = web.MouseEvent(
        'click',
        web.MouseEventInit(cancelable: true, bubbles: true),
      );
      expect(item('locked').dispatchEvent(blocked), false);
      expect(web.document.activeElement, item('italic'));
      expect(controller.value, ['italic']);
      item('italic').dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'ArrowDown', bubbles: true),
        ),
      );
      expect(web.document.activeElement, item('locked'));
    },
  );

  testClient(
    'moving a mounted Toggle Group between fieldsets releases the old ancestry',
    (tester) async {
      final c = ToggleGroupController(const [ToggleItem('a', 'Align')]);
      addTearDown(c.dispose);
      tester.pumpComponent(
        div([
          div(id: 'plain', [
            div(id: 'wrapper', [SdkToggleGroup(id: 'group', controller: c)]),
          ]),
          fieldset(id: 'locked', disabled: true, [div(id: 'body', [])]),
          fieldset(id: 'other', [
            legend(id: 'first-legend', []),
            div(id: 'other-body', []),
          ]),
        ]),
      );
      await pumpEventQueue();
      web.Element node(String id) => web.document.getElementById(id)!;
      final wrapper = node('wrapper');
      node('body').appendChild(wrapper);
      await pumpEventQueue();
      expect(c.toggle('a'), false);
      expect(node('group').hasAttribute('data-disabled'), true);
      node('other-body').appendChild(wrapper);
      await pumpEventQueue();
      expect(c.toggle('a'), true);
      node('other').setAttribute('disabled', '');
      await pumpEventQueue();
      expect(c.toggle('a'), false);
      node('first-legend').appendChild(wrapper);
      await pumpEventQueue();
      expect(c.toggle('a'), true);
      wrapper.remove();
      await pumpEventQueue();
      node('body').appendChild(wrapper);
      await pumpEventQueue();
      expect(c.toggle('a'), false);
      node('plain').appendChild(wrapper);
      await pumpEventQueue();
      expect(c.toggle('a'), true);
    },
  );

  testClient(
    'Toggle Group controller respects the fieldset and its first legend',
    (tester) async {
      final c = ToggleGroupController(const [ToggleItem('a', 'Align')]);
      addTearDown(c.dispose);
      tester.pumpComponent(
        fieldset(id: 'set', disabled: true, [
          legend(id: 'first', []),
          SdkToggleGroup(id: 'group', controller: c),
        ]),
      );
      await pumpEventQueue();
      expect(c.toggle('a'), false);
      expect(c.setValue(['a']), true);
      expect(c.toggle('a'), false);
      web.document
          .getElementById('first')!
          .appendChild(web.document.getElementById('group')!);
      await pumpEventQueue();
      expect(c.toggle('a'), true);
      expect(c.value, isEmpty);
    },
  );

  testClient(
    'Toggle Group uses moved buttons for selection, focus and arrow keys',
    (tester) async {
      final c = ToggleGroupController(const [
        ToggleItem('a', 'Align'),
        ToggleItem('b', 'Bold', disabled: true),
        ToggleItem('c', 'Color'),
      ], multiple: true);
      addTearDown(c.dispose);
      tester.pumpComponent(SdkToggleGroup(id: 'tools', controller: c));
      await pumpEventQueue();
      web.HTMLElement node(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final root = node('tools'),
          a = node('tools-a'),
          b = node('tools-b'),
          color = node('tools-c');
      root.insertBefore(color, a);
      expect(c.setValue(['outside', 'a', 'c']), true);
      expect(c.value, ['c', 'a', 'outside']);
      c.focus();
      expect(web.document.activeElement, color);
      void key(web.HTMLElement el, String key) => el.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true),
        ),
      );
      key(color, 'ArrowRight');
      expect(web.document.activeElement, a);
      key(a, 'End');
      expect(web.document.activeElement, b);
      key(b, 'ArrowRight');
      expect(web.document.activeElement, color);
      final parent = root.parentNode!, host = web.document.createElement('div');
      parent.insertBefore(host, root);
      final shadow = host.attachShadow(web.ShadowRootInit(mode: 'open'));
      shadow.appendChild(root);
      try {
        c.focus('b');
        expect(shadow.activeElement, b);
        key(b, 'Home');
        expect(shadow.activeElement, color);
      } finally {
        parent.insertBefore(root, host);
        host.remove();
      }
      await pumpEventQueue();
    },
  );

  testClient(
    'custom separator follows toolbar orientation and arrow keys skip it',
    (tester) async {
      for (final vertical in [false, true]) {
        final toolbar = ToolbarController([], vertical: vertical);
        tester.remount(
          SdkToolbar(
            id: 'tools',
            label: 'Tools',
            controller: toolbar,
            child: div([
              const SdkToolbarMember(item: ToolbarItem.button('a', 'First')),
              const SdkToolbarSeparator(tag: 'hr', attributes: {'id': 'rule'}),
              const SdkToolbarMember(item: ToolbarItem.button('b', 'Next')),
            ]),
          ),
        );
        await pumpEventQueue();
        final rule = web.document.getElementById('rule') as web.HTMLElement;
        final orientation = vertical ? 'horizontal' : 'vertical';
        expect(rule.localName, 'hr');
        expect(rule.getAttribute('role'), 'separator');
        expect(rule.getAttribute('data-orientation'), orientation);
        expect(rule.getAttribute('aria-orientation'), orientation);
        expect(rule.tabIndex, -1);
        final first = web.document.getElementById('tools-a') as web.HTMLElement;
        first.focus();
        first.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(
              key: vertical ? 'ArrowDown' : 'ArrowRight',
              bubbles: true,
            ),
          ),
        );
        expect(web.document.activeElement?.id, 'tools-b');
      }
    },
  );
  testClient(
    'custom toolbar buttons rove and activate once and disabled anchors retain link semantics',
    (tester) async {
      final toolbar = ToolbarController([]);
      final calls = <String>[];
      tester.pumpComponent(
        SdkToolbar(
          id: 'custom',
          label: 'Tools',
          controller: toolbar,
          child: div([
            SdkToolbarMember(
              item: ToolbarItem.button(
                'span',
                'Span tool',
                onActivate: () => calls.add('span'),
              ),
              buttonTag: 'span',
              attributes: {'class': 'tool'},
              child: Component.text('Run'),
            ),
            SdkToolbarMember(
              item: ToolbarItem.button(
                'link',
                'Old docs',
                disabled: true,
                onActivate: () => calls.add('old'),
              ),
              buttonTag: 'a',
              attributes: {'href': '#old'},
            ),
            const SdkToolbarMember(
              item: ToolbarItem.link(
                'retired',
                'Retired',
                href: '#retired',
                disabled: true,
                focusableWhenDisabled: false,
              ),
            ),
            const SdkToolbarMember(item: ToolbarItem.button('next', 'Next')),
          ]),
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById('custom-$id') as web.HTMLElement;
      void key(
        web.HTMLElement node,
        String type,
        String value, {
        bool repeat = false,
      }) => node.dispatchEvent(
        web.KeyboardEvent(
          type,
          web.KeyboardEventInit(
            key: value,
            bubbles: true,
            cancelable: true,
            repeat: repeat,
          ),
        ),
      );
      final run = el('span'), link = el('link');
      expect(run.tagName, 'SPAN');
      expect(run.getAttribute('role'), 'button');
      expect(run.tabIndex, 0);
      run.focus();
      key(run, 'keydown', 'Enter');
      key(run, 'keydown', 'Enter', repeat: true);
      key(run, 'keyup', 'Enter');
      key(run, 'keydown', ' ');
      expect(calls, ['span']);
      key(run, 'keyup', ' ');
      expect(calls, ['span', 'span']);
      key(run, 'keydown', 'ArrowRight');
      expect(web.document.activeElement, link);
      expect(link.getAttribute('role'), isNull);
      expect(link.getAttribute('aria-disabled'), 'true');
      final click = web.MouseEvent(
        'click',
        web.MouseEventInit(bubbles: true, cancelable: true),
      );
      link.dispatchEvent(click);
      expect(click.defaultPrevented, isTrue);
      expect(calls, ['span', 'span']);
      key(link, 'keydown', 'ArrowRight');
      expect(web.document.activeElement, el('next'));
    },
  );

  testClient(
    'independent toolbar members follow the mounted DOM and leave on teardown',
    (tester) async {
      final toolbar = ToolbarController([]);
      final view = InputController();
      const first = ToolbarItem.button('a', 'First');
      const field = ToolbarItem.input('b', 'Filter', initial: 'edit');
      const blocked = ToolbarItem.button(
        'x',
        'Locked',
        disabled: true,
        focusableWhenDisabled: false,
      );
      final link = ToolbarItem.link('c', 'More', href: '#more');
      Component layout() => div([
        const SdkToolbarMember(item: first),
        if (view.value != 'removed')
          span([const SdkToolbarMember(item: field)]),
        const SdkToolbarMember(item: blocked),
        if (view.value.isNotEmpty) span([SdkToolbarMember(item: link)]),
      ]);
      tester.pumpComponent(
        SdkToolbar(
          id: 'composed',
          label: 'Tools',
          controller: toolbar,
          child: ControllerView(controller: view, builder: layout),
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String value) =>
          web.document.getElementById('composed-$value') as web.HTMLElement;
      void arrow(String value) => el(value).dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'ArrowRight', bubbles: true),
        ),
      );
      expect(toolbar.items.map((v) => v.value), ['a', 'b', 'x']);
      expect(el('a').tabIndex, 0);
      view.setValue('added');
      await pumpEventQueue();
      expect(toolbar.items.last.value, 'c');
      el('a').parentElement!.insertBefore(el('c').parentElement!, el('a'));
      await pumpEventQueue();
      expect(toolbar.items.first.value, 'c');
      expect(el('c').tabIndex, 0);
      el('c').focus();
      arrow('c');
      expect(web.document.activeElement, el('a'));
      arrow('a');
      expect(web.document.activeElement, el('b'));
      arrow('b');
      expect(web.document.activeElement, el('c'));
      await pumpEventQueue();
      el('c').parentElement!.setAttribute('hidden', '');
      await pumpEventQueue();
      expect(toolbar.items.map((item) => item.value), ['a', 'b', 'x']);
      expect(toolbar.active, 'a');
      expect(el('a').tabIndex, 0);
      view.setValue('removed');
      await pumpEventQueue();
      expect(toolbar.items.any((v) => v.value == 'b'), isFalse);
      tester.remount(div([]));
      await pumpEventQueue();
      expect(toolbar.items, isEmpty);
    },
  );

  testClient(
    'replacing toolbar items keeps the mounted editor and one tab stop',
    (tester) async {
      const field = ToolbarItem.input('f', 'Filter');
      final toolbar = ToolbarController(const [
        ToolbarItem.button('a', 'A'),
        field,
      ]);
      tester.pumpComponent(
        SdkToolbar(id: 'tools', label: 'Tools', controller: toolbar),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('tools-f') as web.HTMLInputElement;
      editor.focus();
      editor.value = 'draft';
      editor.dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
      toolbar.replaceParts(const [
        field,
        ToolbarItem.link('b', 'B', href: '#b'),
      ]);
      await pumpEventQueue();
      expect(web.document.getElementById('tools-f'), editor);
      expect(editor.value, 'draft');
      expect(web.document.activeElement, editor);
      expect(web.document.querySelectorAll('#tools [tabindex="0"]').length, 1);
      editor.setSelectionRange(5, 5);
      editor.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'ArrowRight', bubbles: true),
        ),
      );
      expect(web.document.activeElement?.id, 'tools-b');
      toolbar.replaceParts(const [field]);
      await pumpEventQueue();
      expect(editor.tabIndex, 0);
    },
  );

  testClient(
    'vertical toolbar leaves wrapped and boundary caret movement to the textarea',
    (tester) async {
      const text = 'one two three four five six seven eight nine ten';
      final toolbar = ToolbarController(const [
        ToolbarItem.input('notes', 'Notes', multiline: true, initial: text),
        ToolbarItem.input('single', 'Single'),
        ToolbarItem.button('next', 'Next'),
      ], vertical: true);
      tester.pumpComponent(
        SdkToolbar(id: 'tools', label: 'Tools', controller: toolbar),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('tools-notes') as web.HTMLTextAreaElement;
      editor.cols = 5;
      editor.rows = 1;
      editor.focus();
      expect(editor.scrollHeight, greaterThan(editor.clientHeight));
      for (final (offset, key) in [
        (0, 'ArrowUp'),
        (8, 'ArrowDown'),
        (text.length, 'ArrowDown'),
      ]) {
        editor.setSelectionRange(offset, offset);
        final event = web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
        );
        editor.dispatchEvent(event);
        expect(event.defaultPrevented, isFalse);
        expect(web.document.activeElement, editor);
      }
      final single =
          web.document.getElementById('tools-single') as web.HTMLInputElement;
      single.focus();
      single.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 'ArrowDown',
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      expect(web.document.activeElement?.id, 'tools-next');
    },
  );
}
