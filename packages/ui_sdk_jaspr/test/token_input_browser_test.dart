@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'token slot removes with pointer while preserving the editor caret',
    (tester) async {
      final c = TokenInputController(
        initial: const [
          TokenText('Ask '),
          InputToken(type: 'person', value: 'ada', label: 'Ada'),
          TokenText(' now'),
        ],
      );
      tester.pumpComponent(
        SdkTokenInput(
          id: 'remove-token-editor',
          label: 'Message',
          controller: c,
          getTokenDescription: (_) => 'contact',
          tokenBuilder: (token) => strong([.text(token.label)]),
          removeIcon: .text('Remove'),
        ),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('remove-token-editor') as web.HTMLElement;
      final token = editor.querySelector('[data-token-id]')!;
      expect(token.getAttribute('aria-label'), 'Ada, contact');
      expect(token.querySelector('strong')?.textContent, 'Ada');
      final remove = token.querySelector('button') as web.HTMLButtonElement;
      expect(remove.getAttribute('aria-hidden'), 'true');
      expect(remove.tabIndex, -1);
      editor.focus();
      c.select(4, 5);
      await pumpEventQueue();
      expect(token.hasAttribute('data-selected'), true);
      c.select(c.length, c.length);
      await pumpEventQueue();
      expect(token.hasAttribute('data-selected'), false);
      remove.click();
      await pumpEventQueue();
      expect(c.label, 'Ask  now');
      expect(c.start, c.length);
      expect(web.document.activeElement, editor);
      expect(
        web.document.querySelector('[role="status"]')?.textContent,
        'Removed contact Ada',
      );
      c.history();
      expect(c.label, 'Ask Ada now');
    },
  );

  testClient(
    'token editor validates, submits codec text and resets through its external form',
    (tester) async {
      final editor = TokenInputController();
      var submits = 0;
      tester.pumpComponent(
        div([
          form(id: 'editor-form', []),
          SdkTokenInput(
            id: 'body',
            label: 'Message',
            placeholder: 'Write a message',
            name: 'body',
            form: 'editor-form',
            controller: editor,
            required: true,
            submitShortcut: 'shift+enter',
            onSubmit: () => submits++,
          ),
        ]),
      );
      await pumpEventQueue();
      final owner =
          web.document.getElementById('editor-form') as web.HTMLFormElement;
      final input = web.document.getElementById('body') as web.HTMLElement;
      expect(input.getAttribute('aria-placeholder'), 'Write a message');
      expect(
        web.document
            .querySelector('[data-slot=token-input-placeholder]')
            ?.textContent,
        'Write a message',
      );
      void submit() => input.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 'Enter',
            shiftKey: true,
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      expect(owner.checkValidity(), false);
      submit();
      expect(submits, 0);
      editor.insert(const [
        TokenText('Ask\n'),
        InputToken(type: 'person', value: 'ada', label: 'Ada'),
      ]);
      expect(owner.checkValidity(), true);
      await pumpEventQueue();
      expect(
        web.document.querySelector('[data-slot=token-input-placeholder]'),
        isNull,
      );
      expect(
        (web.FormData(owner).get('body') as JSString).toDart,
        'Ask\n[@Ada](person:ada)',
      );
      submit();
      expect(submits, 1);
      owner.reset();
      await pumpEventQueue();
      expect(editor.value, isEmpty);
      expect(owner.checkValidity(), false);
      expect(
        web.document
            .querySelector('[data-slot=token-input-placeholder]')
            ?.textContent,
        'Write a message',
      );
    },
  );
}
