@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

/// An authored toolbar control wired through its typed slot.
class _Item extends StatelessComponent {
  const _Item(this.slot, this.id, {this.properties = const {}});
  final String slot;
  final String? id;
  final Map<String, Object?> properties;
  @override
  Component build(BuildContext context) {
    final instance = toolbarPrimitive.of(context);
    return SdkPrimitivePart(
      slot: slot,
      properties: {if (id != null) 'id': id, ...properties},
      builder: (props) {
        final key = props['id'] as String;
        final parts = instance.parts;
        final view = switch (slot) {
          'link' => parts.link,
          'input' => parts.input,
          _ => parts.button,
        }.resolve(key);
        final events = <String, EventCallback>{
          'focus': (_) => view.didFocus(),
          'keydown': (event) {
            final e = event as web.KeyboardEvent;
            final el = e.currentTarget as web.HTMLElement;
            ToolbarSelection? selection;
            if (slot == 'input') {
              final input = el as web.HTMLInputElement;
              selection = (
                start: input.selectionStart ?? 0,
                end: input.selectionEnd ?? 0,
                length: input.value.length,
              );
            }
            if (view.navigate(
              e.key,
              modified: e.shiftKey || e.altKey || e.ctrlKey || e.metaKey,
              selection: selection,
            )) {
              e.preventDefault();
            }
          },
        };
        return Component.element(
          tag: slot == 'link'
              ? 'a'
              : slot == 'input'
              ? 'input'
              : 'button',
          id: id ?? 'unnamed',
          attributes: {
            'tabindex': view.tabStop ? '0' : '-1',
            'data-orientation': view.orientation.name,
            if (view.disabled) 'aria-disabled': 'true',
            if (!view.focusable && slot == 'button') 'disabled': '',
            if (slot == 'link') 'href': '#$key',
            if (slot == 'input') 'value': 'abc',
          },
          events: events,
          children: [if (slot != 'input') Component.text(key)],
        );
      },
    );
  }
}

void main() {
  testClient(
    'authored toolbar parts rove in document order and respect groups and fieldsets',
    (tester) async {
      late ToolbarApi api;
      late void Function(void Function()) update;
      var fieldsetDisabled = false;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return Component.element(
              tag: 'fieldset',
              attributes: {if (fieldsetDisabled) 'disabled': ''},
              children: [
                SdkPrimitive(
                  definition: toolbarPrimitive,
                  options: const SdkToolbarOptions.declarative(),
                  builder: (instance) {
                    api = instance.api;
                    final root = instance.parts.root.resolve(null);
                    return SdkDomPart(
                      slot: 'root',
                      tag: 'div',
                      id: 'tb',
                      attributes: {
                        'role': 'toolbar',
                        'aria-orientation': root.orientation.name,
                        if (root.disabled) 'aria-disabled': 'true',
                      },
                      children: [
                        const _Item('button', 'bold'),
                        SdkPrimitivePart(
                          slot: 'group',
                          properties: const {'disabled': true},
                          builder: (props) {
                            final group = instance.parts.group.resolve(
                              props['disabled'] == true,
                            );
                            return div(
                              id: 'links',
                              attributes: {
                                'role': 'group',
                                if (group.disabled) 'aria-disabled': 'true',
                              },
                              const [
                                _Item('link', 'docs'),
                                _Item(
                                  'button',
                                  'clear',
                                  properties: {'focusableWhenDisabled': false},
                                ),
                              ],
                            );
                          },
                        ),
                        Builder(
                          builder: (context) {
                            final separator = instance.parts.separator.resolve(
                              null,
                            );
                            return SdkDomPart(
                              slot: 'separator',
                              tag: 'div',
                              id: 'sep',
                              attributes: {
                                'role': 'separator',
                                'aria-orientation': separator.orientation.name,
                              },
                            );
                          },
                        ),
                        const _Item('input', 'find'),
                        const _Item('button', null),
                      ],
                    );
                  },
                ),
              ],
            );
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      web.HTMLElement? active() =>
          web.document.activeElement as web.HTMLElement?;
      void key(String key) => active()!.dispatchEvent(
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

      expect(stops(), ['bold']);
      expect(el('sep').getAttribute('aria-orientation'), 'vertical');
      expect(el('links').getAttribute('aria-disabled'), 'true');
      expect(el('docs').getAttribute('aria-disabled'), 'true');
      expect(el('clear').hasAttribute('disabled'), true);
      el('bold').focus();
      final visited = <String>[];
      for (var i = 0; i < 3; i++) {
        key('ArrowRight');
        visited.add(active()!.id);
      }
      expect(visited, ['docs', 'find', 'unnamed']);
      await pumpEventQueue();
      expect(stops(), ['unnamed']);
      // Entering backward puts the caret at the start of the field.
      key('ArrowLeft');
      expect(active(), el('find'));
      expect((el('find') as web.HTMLInputElement).selectionStart, 0);
      (el('find') as web.HTMLInputElement).setSelectionRange(1, 1);
      key('ArrowLeft');
      expect(active(), el('find'));
      (el('find') as web.HTMLInputElement).setSelectionRange(3, 3);
      key('ArrowRight');
      expect(active()!.id, 'unnamed');
      key('ArrowRight');
      expect(active(), el('bold'));
      key('End');
      expect(active()!.id, 'unnamed');

      api.focus('docs');
      await pumpEventQueue();
      expect(active(), el('docs'));
      expect(stops(), ['docs']);

      el('tb').insertBefore(el('find'), el('bold'));
      key('Home');
      expect(active(), el('find'));

      update(() => fieldsetDisabled = true);
      await pumpEventQueue();
      expect(el('tb').getAttribute('aria-disabled'), 'true');
      expect(el('bold').getAttribute('aria-disabled'), 'true');
      expect(stops(), isEmpty);
    },
  );

  testClient(
    'toggles and toggle groups join a typed toolbar and its disabled groups',
    (tester) async {
      final align = ToggleGroupController([]);
      final format = ToggleGroupController(const [
        ToggleItem('bold', 'Bold'),
        ToggleItem('italic', 'Italic'),
      ], multiple: true);
      addTearDown(format.dispose);
      late ToolbarApi api;
      final wrapped = <bool>[];
      late void Function(void Function()) update;
      var showAlign = true;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkPrimitive(
              definition: toolbarPrimitive,
              options: const SdkToolbarOptions.declarative(),
              builder: (instance) {
                api = instance.api;
                return SdkDomPart(
                  slot: 'root',
                  tag: 'div',
                  id: 'tb',
                  attributes: const {'role': 'toolbar'},
                  children: [
                    const _Item('button', 'cut'),
                    if (showAlign)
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
                              id: 'right',
                              value: 'right',
                              child: Component.text('Right'),
                            ),
                          ],
                        ),
                      ),
                    SdkToggleGroup(id: 'format', controller: format),
                    SdkPrimitivePart(
                      slot: 'group',
                      properties: const {'disabled': true},
                      builder: (_) => div(id: 'locked', [
                        SdkPrimitivePart(
                          slot: 'button',
                          properties: const {'id': 'wrap-slot'},
                          builder: (_) => SdkToggle(
                            id: 'wrap',
                            label: 'Wrap',
                            onChanged: wrapped.add,
                            child: const Component.text('Wrap'),
                          ),
                        ),
                      ]),
                    ),
                    const _Item('button', 'more'),
                  ],
                );
              },
            );
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      web.Element? active() => web.document.activeElement;
      void key(String key) => active()!.dispatchEvent(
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

      expect(api.controller.items, hasLength(7));
      expect(stops(), ['cut']);
      expect(el('left').getAttribute('data-orientation'), 'horizontal');
      expect(el('wrap').getAttribute('aria-disabled'), 'true');
      el('cut').focus();
      final visited = <String>[];
      for (var i = 0; i < 7; i++) {
        key('ArrowRight');
        visited.add(active()!.id);
      }
      expect(visited, [
        'left',
        'right',
        'format-bold',
        'format-italic',
        'wrap',
        'more',
        'cut',
      ]);
      key('End');
      expect(active(), el('more'));
      key('ArrowLeft');
      expect(active(), el('wrap'));

      // The disabled group keeps the toggle focusable but blocks its press.
      el('wrap').click();
      await pumpEventQueue();
      expect(wrapped, isEmpty);
      el('right').click();
      await pumpEventQueue();
      expect(align.value, ['right']);
      expect(stops(), ['right']);
      el('format-italic').click();
      await pumpEventQueue();
      expect(format.value, ['italic']);
      expect(align.value, ['right']);
      expect(stops(), ['format-italic']);

      align.focus('left');
      await pumpEventQueue();
      expect(active(), el('left'));
      expect(stops(), ['left']);
      format.focus('bold');
      await pumpEventQueue();
      expect(active(), el('format-bold'));
      expect(stops(), ['format-bold']);

      update(() => showAlign = false);
      await pumpEventQueue();
      expect(api.controller.items, hasLength(5));
      el('cut').focus();
      key('ArrowRight');
      expect(active(), el('format-bold'));
      update(() => showAlign = true);
      await pumpEventQueue();
      key('ArrowLeft');
      expect(active(), el('right'));
    },
  );
}
