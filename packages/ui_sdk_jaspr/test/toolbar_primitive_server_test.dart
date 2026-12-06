@TestOn('vm')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testServer(
    'a typed toolbar renders one tab stop and releases its controller per request',
    (tester) async {
      final controller = ToolbarController([]);
      Component item(String id, {bool disabled = false}) => SdkPrimitivePart(
        slot: 'button',
        properties: {'id': id, 'disabled': disabled},
        builder: (props) => Builder(
          builder: (context) {
            final view = toolbarPrimitive
                .of(context)
                .parts
                .button
                .resolve(props['id'] as String);
            return button(
              attributes: {
                'data-id': id,
                'tabindex': view.tabStop ? '0' : '-1',
                if (view.disabled) 'aria-disabled': 'true',
              },
              [.text(id)],
            );
          },
        ),
      );
      tester.pumpComponent(
        SdkPrimitive(
          definition: toolbarPrimitive,
          options: SdkToolbarOptions(controller: controller),
          builder: (_) => SdkDomPart(
            slot: 'root',
            tag: 'div',
            attributes: const {'role': 'toolbar'},
            children: [
              item('off', disabled: true),
              SdkPrimitivePart(
                slot: 'group',
                properties: const {'disabled': true},
                builder: (_) => div([item('grouped')]),
              ),
              item('bold'),
              item('italic'),
            ],
          ),
        ),
      );
      for (var i = 0; i < 2; i++) {
        final result = await tester.request('/');
        final buttons = result.document!.querySelectorAll('button');
        expect(buttons.map((b) => b.attributes['tabindex']), [
          '-1',
          '-1',
          '0',
          '-1',
        ]);
        expect(buttons.map((b) => b.attributes['aria-disabled']), [
          'true',
          'true',
          null,
          null,
        ]);
        await pumpEventQueue();
        expect(controller.hasListeners, isFalse);
        expect(controller.items, isEmpty);
      }
    },
  );

  testServer('toggles in a typed toolbar render its one tab stop', (
    tester,
  ) async {
    final format = ToggleGroupController(const [ToggleItem('bold', 'Bold')]);
    tester.pumpComponent(
      SdkPrimitive(
        definition: toolbarPrimitive,
        options: const SdkToolbarOptions.declarative(),
        builder: (_) => SdkDomPart(
          slot: 'root',
          tag: 'div',
          attributes: const {'role': 'toolbar'},
          children: [
            SdkPrimitivePart(
              slot: 'group',
              properties: const {'disabled': true},
              builder: (_) => div(const [
                SdkToggle(id: 'wrap', child: Component.text('Wrap')),
              ]),
            ),
            const SdkToggle(id: 'mark', child: Component.text('Mark')),
            SdkToggleGroup(id: 'format', controller: format),
          ],
        ),
      ),
    );
    for (var i = 0; i < 2; i++) {
      final result = await tester.request('/');
      final buttons = result.document!.querySelectorAll('button');
      expect(buttons.map((b) => b.id), ['wrap', 'mark', 'format-bold']);
      expect(buttons.map((b) => b.attributes['tabindex']), ['-1', '0', '-1']);
      expect(buttons.first.attributes['aria-disabled'], 'true');
      await pumpEventQueue();
      expect(format.hasListeners, isFalse);
    }
  });
}
