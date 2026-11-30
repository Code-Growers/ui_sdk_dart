@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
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
