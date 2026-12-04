@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

class _Tabs extends StatelessComponent {
  const _Tabs(this.order, this.options);
  final List<String> order;
  final SdkTabsOptions options;

  @override
  Component build(BuildContext context) => SdkPrimitive(
    definition: tabsPrimitive,
    options: options,
    builder: (instance) {
      final parts = instance.parts;
      return SdkDomPart(
        slot: 'root',
        tag: 'div',
        children: [
          SdkDomPart(
            slot: 'list',
            tag: 'div',
            attributes: {
              'role': 'tablist',
              'aria-orientation': parts.list.resolve(null).orientation.name,
            },
            children: [
              for (final value in order)
                SdkPrimitivePart(
                  key: ValueKey(value),
                  slot: 'tab',
                  properties: {'value': value, 'disabled': value == 'off'},
                  builder: (_) {
                    final view = parts.tab.resolve(value);
                    return button(
                      id: view.id,
                      attributes: {
                        'type': 'button',
                        'role': 'tab',
                        'aria-selected': '${view.selected}',
                        'tabindex': view.tabStop ? '0' : '-1',
                        'aria-controls': ?view.controls,
                        if (view.disabled) 'aria-disabled': 'true',
                      },
                      events: {
                        'click': (event) => view.press(event),
                        'focus': (_) => view.didFocus(),
                        'keydown': (event) {
                          final key = event as web.KeyboardEvent;
                          if (view.navigate(key.key)) key.preventDefault();
                        },
                      },
                      [.text('Tab $value')],
                    );
                  },
                ),
            ],
          ),
          for (final value in order)
            Builder(
              key: ValueKey('panel-$value'),
              builder: (_) {
                final view = parts.panel.resolve(TabPanelProps(value));
                if (!view.present) return Component.fragment(const []);
                return SdkPrimitivePart(
                  slot: 'panel',
                  properties: {'value': value},
                  builder: (_) => div(
                    id: view.id,
                    attributes: {
                      'role': 'tabpanel',
                      'aria-labelledby': ?view.labelledBy,
                      if (!view.selected)
                        'hidden': view.hiddenUntilFound ? 'until-found' : '',
                    },
                    events: {'beforematch': (_) => view.reveal()},
                    [.text('Panel $value')],
                  ),
                );
              },
            ),
        ],
      );
    },
  );
}

void main() {
  testClient(
    'authored tabs rove in rendered order, select and reveal found panels',
    (tester) async {
      final changes = <String?>[];
      late void Function(void Function()) update;
      var order = ['a', 'b', 'off', 'c'];
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return _Tabs(
              order,
              SdkTabsOptions.declarative(
                id: 't',
                hiddenUntilFound: true,
                onValueChange: (change) => changes.add(change.value),
              ),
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
        final nodes = web.document.querySelectorAll('[role=tab][tabindex="0"]');
        return [
          for (var i = 0; i < nodes.length; i++)
            (nodes.item(i) as web.Element).id,
        ];
      }

      expect(el('t-tab-a').getAttribute('aria-selected'), 'true');
      expect(el('t-tab-a').getAttribute('aria-controls'), 't-panel-a');
      expect(el('t-panel-a').hasAttribute('hidden'), isFalse);
      expect(el('t-panel-b').getAttribute('hidden'), 'until-found');
      expect(stops(), ['t-tab-a']);

      el('t-tab-a').focus();
      key('ArrowRight');
      await pumpEventQueue();
      expect(active(), el('t-tab-b'));
      expect(changes, ['b']);
      expect(el('t-panel-b').hasAttribute('hidden'), isFalse);
      // A disabled tab takes focus without being selected.
      key('ArrowRight');
      await pumpEventQueue();
      expect(active(), el('t-tab-off'));
      expect(changes, ['b']);
      expect(stops(), ['t-tab-off']);

      // Navigation follows the rendered order.
      update(() => order = ['c', 'off', 'b', 'a']);
      await pumpEventQueue();
      el('t-tab-b').focus();
      key('ArrowRight');
      await pumpEventQueue();
      expect(active(), el('t-tab-a'));
      expect(changes, ['b', 'a']);
      key('Home');
      await pumpEventQueue();
      expect(active(), el('t-tab-c'));

      el('t-panel-b').dispatchEvent(web.Event('beforematch'));
      await pumpEventQueue();
      expect(changes.last, 'b');
      expect(el('t-tab-b').getAttribute('aria-selected'), 'true');
    },
  );
}
