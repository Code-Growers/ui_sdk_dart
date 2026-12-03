@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'a top-layer drag copy preserves the grab offset, form values and named disclosure state',
    (tester) async {
      tester.pumpComponent(
        div(
          attributes: {'style': 'color:rgb(10, 20, 30);font-size:21px'},
          [
            form(id: 'owner', []),
            div(
              id: 'source',
              attributes: {
                'tabindex': '0',
                'style': 'padding:4px;width:175px;border:2px solid red',
              },
              [
                input(
                  id: 'radio',
                  type: InputType.radio,
                  name: 'group',
                  attributes: {'checked': ''},
                ),
                input(
                  id: 'text',
                  name: 'external',
                  attributes: {'form': 'owner', 'value': 'one'},
                ),
                details(
                  id: 'disclosure',
                  attributes: {'name': 'group', 'open': ''},
                  [
                    summary([.text('Help')]),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final source = web.document.getElementById('source') as web.HTMLElement;
      source.focus();
      final before = source.getBoundingClientRect();
      final preview = bindDragPreview(source, (
        x: before.left + 18,
        y: before.top + 5,
      ));
      addTearDown(preview.remove);
      final copy = preview.element;
      expect(copy.matches(':popover-open'), isTrue);
      expect(copy.inert, true);
      expect(copy.hasAttribute('tabindex'), false);
      expect(copy.hasAttribute('id'), false);
      expect(copy.querySelector('[id]'), isNull);
      expect(
        copy.querySelector('[form], input[type=radio][name], details[name]'),
        isNull,
      );
      expect(
        (web.document.getElementById('radio') as web.HTMLInputElement).checked,
        true,
      );
      expect(
        (web.document.getElementById(
          'disclosure',
        ) as web.HTMLDetailsElement).open,
        true,
      );
      expect(
        (web.document.getElementById(
          'owner',
        ) as web.HTMLFormElement).elements.length,
        1,
      );
      expect(web.document.activeElement, source);
      expect(copy.getBoundingClientRect().width, closeTo(before.width, .1));
      expect(copy.getBoundingClientRect().left, closeTo(before.left, .1));
      expect(web.window.getComputedStyle(copy).color, 'rgb(10, 20, 30)');
      preview.move(before.left + 48, before.top + 17);
      expect(copy.getBoundingClientRect().left, closeTo(before.left + 30, .1));
      expect(copy.getBoundingClientRect().top, closeTo(before.top + 12, .1));
      expect(web.window.getComputedStyle(copy).pointerEvents, 'none');
      preview.remove();
      preview.remove();
      expect(copy.isConnected, false);
    },
  );
}
