@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('plain Trigger Menu restores the caret inside a shadow root', (
    tester,
  ) async {
    final editor = TokenInputController();
    final controller = TriggerMenuController(editor, const [
      TriggerDefinition('@', items: [SelectOption('ada', 'Ada')]),
    ], plainText: true);
    tester.pumpComponent(
      div([
        div(id: 'editor-shadow-host', []),
        div(id: 'editor-shadow-content', [
          SdkTriggerMenu(
            id: 'inside-editor',
            label: 'Message',
            controller: controller,
          ),
        ]),
      ]),
    );
    await pumpEventQueue();
    final host = web.document.getElementById('editor-shadow-host')!;
    final content = web.document.getElementById('editor-shadow-content')!;
    final originalParent = content.parentNode!;
    final shadow = host.attachShadow(web.ShadowRootInit(mode: 'open'));
    shadow.appendChild(content);
    try {
      final field =
          shadow.getElementById('inside-editor') as web.HTMLInputElement;
      field.focus();
      field.value = '@ad again';
      field.setSelectionRange(3, 3);
      field.dispatchEvent(web.Event('input'));
      await pumpEventQueue();
      expect(controller.open, true);
      field.dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(bubbles: true, composed: true),
        ),
      );
      expect(controller.open, true);
      expect(controller.choose('ada'), true);
      await pumpEventQueue();
      // The insertion takes the place of the space that follows it.
      expect(field.value, '@Ada again');
      expect(shadow.activeElement, field);
      expect(field.selectionStart, 5);
    } finally {
      originalParent.appendChild(content);
    }
  });

  testClient(
    'an application editor uses the supplied caret and native keyboard',
    (tester) async {
      web.HTMLInputElement? field() =>
          web.document.getElementById('external-mention')
              as web.HTMLInputElement?;
      late void Function(EditorChange) notify;
      final model = TriggerMenuController.withEditor(
        TextEditorAdapter(
          text: () => field()?.value ?? '',
          selection: () {
            final editor = field();
            if (editor == null) return null;
            return (
              start: editor.selectionStart ?? 0,
              end: editor.selectionEnd ?? 0,
            );
          },
          rectAt: (_) => (x: 160, y: 120, width: 0, height: 15),
          replace: (start, end, content, _) {
            field()!.setRangeText(content.label, start, end, 'end');
            return true;
          },
          subscribe: (listener) {
            notify = listener;
            return () {};
          },
        ),
        const [
          TriggerDefinition(
            '@',
            items: [SelectOption('ada', 'Ada', group: 'People')],
          ),
        ],
      );
      final registry = ObservationRegistry();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkTriggerMenu(
            id: 'external-mention',
            label: 'External',
            controller: model,
            keepMounted: true,
            alignOffset: 8,
            arrow: .text('^'),
            itemBuilder: (item, _) => strong([.text(item.label)]),
            editorBuilder: (attributes) => input(
              type: InputType.text,
              attributes: attributes,
              events: {'input': (_) => notify(EditorChange.userInput)},
            ),
          ),
        ),
      );
      await pumpEventQueue();
      final editor = field()!..focus();
      editor.value = '@ad';
      editor.setSelectionRange(3, 3);
      editor.dispatchEvent(web.Event('input'));
      await pumpEventQueue();
      expect(editor.getAttribute('aria-expanded'), 'true');
      final popup = web.document.getElementById(
        'external-mention-suggestions-panel',
      )!;
      expect(popup.getBoundingClientRect().top, closeTo(139, 1));
      expect(popup.getBoundingClientRect().left, closeTo(168, 1));
      expect(
        popup.querySelector('[role=group]')?.getAttribute('aria-label'),
        'People',
      );
      expect(popup.querySelector('[role=option] strong')?.textContent, 'Ada');
      expect(
        popup
            .querySelector('[data-slot=trigger-menu-arrow]')
            ?.getAttribute('data-side'),
        'bottom',
      );
      editor.readOnly = true;
      expect(
        (await registry.act([
          AgentStep('External', 'insert', ['Rejected']),
        ])).status,
        AgentStatus.unavailable,
      );
      expect(editor.value, '@ad');
      editor.readOnly = false;
      editor.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Enter', bubbles: true, cancelable: true),
        ),
      );
      await pumpEventQueue();
      expect(editor.value, '@Ada ');
      expect(editor.selectionStart, 5);
      expect(editor.getAttribute('aria-expanded'), 'false');
      expect(popup.isConnected, true);
      expect(popup.hasAttribute('hidden'), true);
      model.dispose();
    },
  );

  testClient(
    'caret popup stays inert in its portal until the closing animation finishes',
    (tester) async {
      final c = TriggerMenuController(TokenInputController(), const [
        TriggerDefinition('@', items: [SelectOption('ada', 'Ada')]),
      ]);
      final completed = <bool>[];
      tester.pumpComponent(
        div([
          Component.element(
            tag: 'style',
            children: [
              .text(
                '@keyframes triggerExit{to{opacity:0}} [data-slot=trigger-menu-content][data-closed]:not([hidden]){animation:triggerExit 10s linear}',
              ),
            ],
          ),
          div(id: 'suggestion-target', []),
          SdkTriggerMenu(
            id: 'mention',
            label: 'Mention',
            controller: c,
            container: '#suggestion-target',
            onOpenChangeComplete: completed.add,
          ),
        ]),
      );
      await pumpEventQueue();
      c.openTrigger();
      await pumpEventQueue();
      final panel = web.document.querySelector(
        '#suggestion-target [data-slot=trigger-menu-content]',
      ) as web.HTMLElement;
      expect(completed, [true]);
      final textbox = web.document.getElementById('mention')!;
      expect(textbox.getAttribute('role'), 'textbox');
      expect(textbox.hasAttribute('aria-expanded'), false);
      expect(textbox.hasAttribute('aria-activedescendant'), false);
      c.move(1);
      await pumpEventQueue();
      expect(
        textbox.getAttribute('aria-activedescendant'),
        panel.querySelector('[role=option]')?.id,
      );
      c.dismiss();
      await pumpEventQueue();
      expect(panel.hasAttribute('inert'), true);
      expect(panel.querySelector('[role=option]')?.textContent, 'Ada');
      for (final motion in panel.getAnimations().toDart) {
        motion.finish();
      }
      await pumpEventQueue();
      expect(panel.isConnected, false);
      expect(completed, [true, false]);
      c.dispose();
    },
  );

  testClient(
    'plain text editor collects arguments then restores the caret after insertion',
    (tester) async {
      final c = TriggerMenuController(TokenInputController(), const [
        TriggerDefinition(
          '/',
          items: [
            TriggerOption(
              'send',
              'Send',
              arguments: [TriggerArgument('person', required: true)],
            ),
          ],
        ),
      ], plainText: true);
      tester.pumpComponent(
        SdkTriggerMenu(controller: c, id: 'edit', label: 'Message'),
      );
      await pumpEventQueue();
      final el = web.document.getElementById('edit') as web.HTMLInputElement;
      el.focus();
      void enter(String value) {
        el.value = value;
        el.setSelectionRange(value.length, value.length);
        el.dispatchEvent(web.Event('input'));
      }

      void choose() => el.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Enter', bubbles: true, cancelable: true),
        ),
      );
      enter('Use /s');
      await pumpEventQueue();
      choose();
      await pumpEventQueue();
      expect(el.value, 'Use /Send ');
      expect(c.hint, 'person');
      enter('Use /Send Alex');
      await pumpEventQueue();
      choose();
      await pumpEventQueue();
      expect(el.value, 'Use /Send Alex ');
      expect(el.selectionStart, el.value.length);
      expect(c.open, false);
      expect(c.editor.value.whereType<InputToken>(), isEmpty);
    },
  );

  testClient(
    "a token editor's Ctrl+Enter submit waits while its trigger menu is open",
    (tester) async {
      final editor = TokenInputController();
      final c = TriggerMenuController(editor, const [
        TriggerDefinition(
          '@',
          items: [SelectOption('ada', 'Ada'), SelectOption('alan', 'Alan')],
        ),
      ]);
      final submitted = <String>[];
      final page = <bool>[];
      final listener = ((web.KeyboardEvent e) {
        if (e.key == 'Enter') page.add(e.defaultPrevented);
      }).toJS;
      web.document.addEventListener('keydown', listener);
      addTearDown(() => web.document.removeEventListener('keydown', listener));
      tester.pumpComponent(
        SdkTriggerMenu(
          id: 'composer',
          label: 'Message',
          controller: c,
          editorBuilder: (attributes) => SdkTokenInput(
            id: attributes['id']!,
            label: 'Message',
            controller: editor,
            attributes: attributes,
            submitShortcut: 'ctrl+enter',
            onSubmit: () => submitted.add(editor.label),
          ),
        ),
      );
      await pumpEventQueue();
      final field = web.document.getElementById('composer') as web.HTMLElement;
      field.focus();
      editor.insert([const TokenText('Hi @a')]);
      await pumpEventQueue();
      expect(c.open, isTrue);
      void press(String key, {bool ctrl = false}) => field.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: key,
            ctrlKey: ctrl,
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      press('Enter', ctrl: true);
      await pumpEventQueue();
      expect(submitted, isEmpty);
      expect(page, [true]);
      expect(c.open, isTrue);
      press('Escape');
      await pumpEventQueue();
      expect(c.open, isFalse);
      press('Enter', ctrl: true);
      await pumpEventQueue();
      expect(submitted, ['Hi @a']);
    },
  );

  group('Escape over an application editor', () {
    web.HTMLTextAreaElement? mounted() =>
        web.document.getElementById('composer') as web.HTMLTextAreaElement?;
    web.HTMLTextAreaElement field() => mounted()!;

    // A textarea the app owns, optionally one that prevents every Escape,
    // as an editor like ProseMirror does.
    ({TriggerMenuController menu, Component view}) composer({
      bool preventsEscape = false,
    }) {
      void Function(EditorChange)? notify;
      final menu = TriggerMenuController.withEditor(
        TextEditorAdapter(
          text: () => mounted()?.value ?? '',
          selection: () => switch (mounted()) {
            final el? => (start: el.selectionStart, end: el.selectionEnd),
            null => null,
          },
          replace: (start, end, content, _) {
            field().setRangeText(content.label, start, end, 'end');
            return true;
          },
          subscribe: (listener) {
            notify = listener;
            return () => notify = null;
          },
        ),
        const [
          TriggerDefinition(
            '/',
            items: [
              SelectOption('heading', 'Heading'),
              SelectOption('quote', 'Quote'),
            ],
          ),
        ],
      );
      addTearDown(menu.dispose);
      return (
        menu: menu,
        view: SdkTriggerMenu(
          id: 'composer',
          label: 'Message',
          controller: menu,
          editorBuilder: (attributes) => textarea(
            attributes: attributes,
            events: {
              'input': (_) => notify?.call(EditorChange.userInput),
              'keydown': (event) {
                if (preventsEscape &&
                    (event as web.KeyboardEvent).key == 'Escape') {
                  event.preventDefault();
                }
              },
            },
            [],
          ),
        ),
      );
    }

    Future<void> type(String text) async {
      final el = field()..focus();
      el.value = text;
      el.setSelectionRange(text.length, text.length);
      el.dispatchEvent(web.Event('input'));
      await pumpEventQueue();
    }

    Future<bool> escape() async {
      final event = web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
      );
      field().dispatchEvent(event);
      await pumpEventQueue();
      return event.defaultPrevented;
    }

    for (final prevents in [true, false]) {
      testClient(
        prevents
            ? 'Escape closes a trigger menu whose editor prevents the key, and not the dialog around it'
            : 'Escape closes a trigger menu in a dialog, and a second press closes the dialog',
        (tester) async {
          final (:menu, :view) = composer(preventsEscape: prevents);
          final dialog = DialogController<void, void>(initialOpen: true);
          tester.pumpComponent(
            SdkDialog(
              id: 'compose',
              title: 'Compose',
              trigger: 'Compose',
              controller: dialog,
              content: (_) => view,
            ),
          );
          await pumpEventQueue();
          await type('/');
          expect(menu.open, isTrue);
          expect(dialog.isOpen, isTrue);
          await escape();
          expect(menu.open, isFalse);
          expect(dialog.isOpen, isTrue);
          if (prevents) return;
          await escape();
          expect(dialog.isOpen, isFalse);
        },
      );
    }

    testClient(
      'an Escape that closes the menu of an editor reaches the page as handled, and one with no menu open unhandled',
      (tester) async {
        final (:menu, :view) = composer();
        final handled = <bool>[];
        final listener = ((web.KeyboardEvent e) {
          if (e.key == 'Escape') handled.add(e.defaultPrevented);
        }).toJS;
        web.document.addEventListener('keydown', listener);
        addTearDown(
          () => web.document.removeEventListener('keydown', listener),
        );
        tester.pumpComponent(view);
        await pumpEventQueue();
        await type('/');
        expect(menu.open, isTrue);
        await escape();
        expect(menu.open, isFalse);
        await escape();
        expect(handled, [true, false]);
      },
    );
  });

  for (final empty in [true, false]) {
    testClient(
      empty
          ? 'the empty row shows once the owner reports idle with nothing matching'
          : 'the menu closes once the owner reports idle with nothing matching',
      (tester) async {
        final editor = TokenInputController();
        final c = TriggerMenuController(editor, const [TriggerDefinition('@')]);
        addTearDown(c.dispose);
        tester.pumpComponent(
          SdkTriggerMenu(
            id: 'people',
            label: 'Message',
            controller: c,
            emptyLabel: empty ? 'No one found' : null,
          ),
        );
        await pumpEventQueue();
        editor.insert([const TokenText('@zed')]);
        c.syncOptions(c.match!, const [], status: AsyncOptionsStatus.loading);
        await pumpEventQueue();
        web.Element? row(String slot) => web.document.querySelector(
          '#people-suggestions-panel [data-slot=$slot]',
        );
        expect(c.open, isTrue);
        expect(row('trigger-menu-status')?.textContent, 'Loading');
        c.syncOptions(c.match!, const [], status: AsyncOptionsStatus.idle);
        await pumpEventQueue();
        expect(c.open, empty);
        expect(row('trigger-menu-status'), isNull);
        if (empty) {
          expect(row('trigger-menu-empty')?.textContent, 'No one found');
        }
      },
    );
  }
}
