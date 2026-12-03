@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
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
