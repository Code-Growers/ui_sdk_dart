@TestOn('vm')
library;

import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testServer(
    'a composed group renders the selected tab stop and releases all members per request',
    (tester) async {
      final c = ToggleGroupController([], initial: ['b'], vertical: true);
      tester.pumpComponent(
        SdkPrimitive(
          definition: toggleGroupPrimitive,
          options: ToggleGroupOptions(controller: c),
          builder: (_) => const SdkDomPart(
            slot: 'group',
            tag: 'div',
            children: [
              SdkToggle(value: 'a', child: Component.text('A')),
              SdkToggle(value: 'b', child: Component.text('B')),
              SdkToggle(disabled: true, child: Component.text('Disabled')),
            ],
          ),
        ),
      );
      for (var i = 0; i < 2; i++) {
        final result = await tester.request('/');
        final buttons = result.document!.querySelectorAll('button');
        expect(buttons.map((b) => b.attributes['tabindex']), ['-1', '0', '-1']);
        expect(buttons.map((b) => b.attributes['aria-pressed']), [
          'false',
          'true',
          'false',
        ]);
        expect(buttons.last.attributes['data-orientation'], 'vertical');
        expect(c.items, isEmpty);
        expect(c.hasListeners, false);
      }
    },
  );

  testServer(
    'toggles in a composed toolbar render one toolbar tab stop before hydration',
    (tester) async {
      final toolbar = ToolbarController([]);
      final c = ToggleGroupController([], initial: ['b']);
      tester.pumpComponent(
        SdkToolbar(
          id: 'tb',
          label: 'Format',
          controller: toolbar,
          child: Component.fragment([
            const SdkToggle(disabled: true, child: Component.text('Off')),
            SdkPrimitive(
              definition: toggleGroupPrimitive,
              options: ToggleGroupOptions(controller: c),
              builder: (_) => const SdkDomPart(
                slot: 'group',
                tag: 'div',
                children: [
                  SdkToggle(value: 'a', child: Component.text('A')),
                  SdkToggle(value: 'b', child: Component.text('B')),
                ],
              ),
            ),
            const SdkToolbarMember(item: ToolbarItem.button('x', 'X')),
          ]),
        ),
      );
      for (var i = 0; i < 2; i++) {
        final result = await tester.request('/');
        final buttons = result.document!.querySelectorAll('button');
        expect(buttons.map((b) => b.attributes['tabindex']), [
          '-1',
          '0',
          '-1',
          '-1',
        ]);
        expect(
          buttons.take(3).map((b) => b.attributes['data-toolbar-member']),
          everyElement(isNotEmpty),
        );
        expect(buttons[2].attributes['aria-pressed'], 'true');
        expect(c.hasListeners, false);
      }
    },
  );

  testServer(
    'toggle icons render their accessible and directional attributes before hydration',
    (tester) async {
      tester.pumpComponent(
        const SdkToggle(
          child: Component.fragment([
            SdkToggleIcon(mirror: true, child: Component.text('Arrow')),
            SdkToggleIcon(child: Component.text('Check')),
            Component.text('Back'),
          ]),
        ),
      );
      final page = await tester.request('/');
      expect(page.statusCode, 200);
      final icons = page.document!.querySelectorAll(
        'button > [data-slot=toggle-icon]',
      );
      expect(icons, hasLength(2));
      expect(icons.map((icon) => icon.attributes['aria-hidden']), [
        'true',
        'true',
      ]);
      expect(icons.map((icon) => icon.attributes.containsKey('data-mirror')), [
        true,
        false,
      ]);
    },
  );
}
