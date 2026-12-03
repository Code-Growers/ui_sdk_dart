@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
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
