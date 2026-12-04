@TestOn('vm')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testServer(
    'typed tabs render the first enabled tab and its panel without retaining listeners',
    (tester) async {
      final controller = TabsController(['a', 'b'], initial: 'b');
      Component tabs(SdkTabsOptions options) => SdkPrimitive(
        definition: tabsPrimitive,
        options: options,
        builder: (instance) => div([
          for (final value in ['off', 'a', 'b'])
            SdkPrimitivePart(
              slot: 'tab',
              properties: {'value': value, 'disabled': value == 'off'},
              builder: (_) {
                final view = instance.parts.tab.resolve(value);
                return button(
                  attributes: {
                    'role': 'tab',
                    'aria-selected': '${view.selected}',
                    'tabindex': view.tabStop ? '0' : '-1',
                  },
                  [.text(value)],
                );
              },
            ),
          // Panels resolve after the tabs before them have registered.
          for (final value in ['off', 'a', 'b'])
            Builder(
              builder: (_) =>
                  instance.parts.panel.resolve(TabPanelProps(value)).present
                  ? div(attributes: {'role': 'tabpanel'}, [.text(value)])
                  : Component.fragment(const []),
            ),
        ]),
      );
      tester.pumpComponent(
        div([
          tabs(const SdkTabsOptions.declarative()),
          tabs(SdkTabsOptions(controller: controller)),
        ]),
      );
      for (var i = 0; i < 2; i++) {
        final document = (await tester.request('/')).document!;
        expect(
          document
              .querySelectorAll('[role=tab]')
              .map((e) => '${e.text}:${e.attributes['tabindex']}'),
          ['off:-1', 'a:0', 'b:-1', 'off:-1', 'a:-1', 'b:0'],
        );
        expect(
          document.querySelectorAll('[role=tabpanel]').map((e) => e.text),
          ['a', 'b'],
        );
        await pumpEventQueue();
        expect(controller.hasListeners, isFalse);
      }
    },
  );
}
