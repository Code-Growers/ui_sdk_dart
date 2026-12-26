import 'dart:async';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test("an open menu holds its token editor's submit shortcut", () {
    final editor = TokenInputController();
    final c = TriggerMenuController(editor, const [
      TriggerDefinition('@', items: [SelectOption('ada', 'Ada')]),
    ]);
    expect(editor.submitHeld, isFalse);
    editor.insert([const TokenText('Hi @a')]);
    expect(c.open, isTrue);
    expect(editor.submitHeld, isTrue);
    c.dismiss();
    expect(editor.submitHeld, isFalse);
    c.reopen();
    expect(editor.submitHeld, isTrue);
    c.dispose();
    expect(editor.submitHeld, isFalse);
  });

  test(
    "a trigger whose rows the owner supplies closes once the owner reports idle with nothing matching",
    () {
      final editor = TokenInputController();
      final c = TriggerMenuController(editor, const [TriggerDefinition('@')]);
      editor.insert([const TokenText('@zed')]);
      expect(c.open, isTrue);
      c.syncOptions(c.match!, const [], status: AsyncOptionsStatus.loading);
      expect(c.open, isTrue);
      c.syncOptions(c.match!, const [], status: AsyncOptionsStatus.idle);
      expect(c.open, isFalse);
      c.syncOptions(c.match!, const [SelectOption('zed', 'Zed')]);
      expect(c.open, isTrue);
      c.dispose();
    },
  );

  test(
    'remote results stay visible while a query in the same level loads',
    () async {
      final queries = <String, Completer<List<SelectOption>>>{};
      final editor = TokenInputController();
      final c = TriggerMenuController(editor, [
        TriggerDefinition(
          '@',
          load: (query) => (queries[query] = Completer()).future,
        ),
      ]);
      editor.insert([const TokenText('@a')]);
      queries['a']!.complete(const [SelectOption('ada', 'Ada')]);
      await Future<void>.delayed(Duration.zero);
      editor.insert([const TokenText('d')]);
      expect(c.loading, true);
      expect(c.items.single.value, 'ada');
      queries['ad']!.complete(const [SelectOption('adam', 'Adam')]);
      await Future<void>.delayed(Duration.zero);
      expect(c.loading, false);
      expect(c.items.single.value, 'adam');
      c.dispose();
    },
  );

  test(
    'app-managed results can update the active match and ignore stale responses',
    () {
      final editor = TokenInputController();
      late TriggerMenuController c;
      c = TriggerMenuController(
        editor,
        const [TriggerDefinition('@')],
        onQueryChange: (match, _) {
          c.syncOptions(match, const [
            SelectOption('ada', 'Ada'),
          ], status: AsyncOptionsStatus.loading);
        },
      );
      editor.insert([const TokenText('@')]);
      final before = c.match!;
      expect(c.loading, true);
      expect(c.items.single.value, 'ada');
      editor.insert([const TokenText('a')]);
      expect(c.syncOptions(before, const []), false);
      expect(c.syncOptions(c.match!, const [SelectOption('ada', 'Ada')]), true);
      expect(c.loading, false);
      expect(c.items.single.value, 'ada');
      c.dispose();
    },
  );

  test(
    'keyword matches and delayed resolution announcement follow the selected token',
    () {
      fakeAsync((clock) {
        final editor = TokenInputController();
        final resolution = Completer<InputToken?>();
        final c = TriggerMenuController(editor, const [
          TriggerDefinition(
            '@',
            items: [
              TriggerOption('ada', 'Ada', keywords: ['Research']),
            ],
          ),
        ], onSelect: (event) => event.resolution = resolution.future);
        editor.insert([const TokenText('@résearch')]);
        expect(c.active, 'ada');
        expect(c.choose(), true);
        expect(c.open, false);
        expect(c.announcePending, false);
        expect(
          editor.value.first,
          isA<InputToken>().having((t) => t.status, 'status', 'pending'),
        );
        expect(editor.value.last.label, ' ');
        clock.elapse(const Duration(milliseconds: 999));
        expect(c.announcePending, false);
        clock.elapse(const Duration(milliseconds: 1));
        expect(c.announcePending, true);
        resolution.complete(
          const InputToken(type: 'person', value: 'ada', label: 'Ada Lovelace'),
        );
        clock.flushMicrotasks();
        expect(c.announcePending, false);
        expect(editor.label, 'Ada Lovelace ');
        c.dispose();
      });
    },
  );

  test(
    'external editors suppress programmatic edits and composition, and clean up',
    () {
      var text = '@old', caret = 4, composing = false, submitted = 0;
      var focused = true, disconnected = false;
      late void Function(EditorChange) changed;
      final c = TriggerMenuController.withEditor(
        TextEditorAdapter(
          text: () => text,
          selection: () => focused ? (start: caret, end: caret) : null,
          subscribe: (listener) {
            changed = listener;
            return () => disconnected = true;
          },
          isComposing: () => composing,
          focus: () => focused = true,
          replace: (start, end, replacement, pending) {
            expect(replacement, isA<TokenText>());
            text = text.replaceRange(start, end, replacement.label);
            caret = start + replacement.length;
            changed(EditorChange.programmaticInput);
            return true;
          },
          submit: () => submitted++,
        ),
        const [
          TriggerDefinition(
            '@',
            items: [TriggerOption('ada', 'Ada', after: TriggerAfter.submit)],
          ),
        ],
      );
      expect(c.open, false);
      text = '@a';
      caret = 2;
      changed(EditorChange.programmaticInput);
      changed(EditorChange.selection);
      expect(c.open, false);
      composing = true;
      changed(EditorChange.compositionStart);
      changed(EditorChange.userInput);
      expect(c.open, false);
      composing = false;
      changed(EditorChange.compositionEnd);
      expect(c.open, true);
      expect(c.choose(), true);
      expect(text, '@Ada ');
      expect(caret, text.length);
      expect(submitted, 1);
      expect(c.open, false);

      focused = false;
      final caretBefore = caret;
      c.openTrigger(signal: PopupOpenSignal()..cancel());
      expect((focused, text, caret), (false, '@Ada ', caretBefore));
      expect(c.openTrigger(), isNotNull);
      expect(focused, true);
      expect(text, '@Ada @');
      c.dispose();
      expect(disconnected, true);
    },
  );

  test(
    'controlled disclosure waits for approval and requires a live match',
    () async {
      final editor = TokenInputController();
      late final TriggerMenuController c;
      var acknowledge = false, veto = false;
      final changes = <TriggerMenuReason>[];
      c = TriggerMenuController(
        editor,
        const [
          TriggerDefinition('@', items: [SelectOption('ada', 'Ada')]),
        ],
        controlledOpen: false,
        onOpenChange: (event) {
          changes.add(event.reason);
          if (acknowledge) c.syncOpen(event.value);
          if (veto) event.cancel();
        },
      );
      expect(c.openTrigger(), isNull);
      expect(editor.label, '@');
      expect(c.open, false);
      expect(c.items, isEmpty);
      expect(changes, [TriggerMenuReason.imperative]);
      c.syncOpen(true);
      expect(c.open, true);
      expect(c.items.single.value, 'ada');
      final result = c.openTrigger();
      c.dismiss();
      expect(c.open, true);
      c.syncOpen(false);
      expect(c.open, false);
      expect(await result, TriggerMenuReason.escape);
      acknowledge = true;
      veto = true;
      expect(c.openTrigger(), isNull);
      expect(c.open, false);
      veto = false;
      expect(c.openTrigger(), isNotNull);
      expect(c.open, true);
      veto = true;
      c.dismiss();
      expect(c.open, true);
      editor.replace(0, editor.length, const [TokenText('no match')]);
      expect(c.open, false);
      expect(c.items, isEmpty);
      c.dispose();
    },
  );

  test('opening right after a word types a space before the trigger', () {
    TriggerMenuController menu(String text, TriggerDefinition rule) {
      final editor = TokenInputController()..insert([TokenText(text)]);
      final c = TriggerMenuController(editor, [rule]);
      addTearDown(c.dispose);
      return c;
    }

    const items = [SelectOption('ada', 'Ada')];
    var c = menu('Hello', const TriggerDefinition('@', items: items));
    expect(c.openTrigger(), isNotNull);
    expect(c.editor.label, 'Hello @');
    expect(c.open, isTrue);
    c = menu('Hello ', const TriggerDefinition('@', items: items));
    expect(c.openTrigger(), isNotNull);
    expect(c.editor.label, 'Hello @');
    // Only the start of the text matches, so nothing is typed after a word.
    c = menu(
      'Hello',
      const TriggerDefinition(
        '/',
        items: items,
        boundary: TriggerBoundary.start,
      ),
    );
    expect(c.openTrigger(), isNull);
    expect(c.editor.label, 'Hello');
    expect(c.open, isFalse);
  });

  test(
    'navigation begins on the first or last item when auto highlight is off',
    () {
      final c = TriggerMenuController(TokenInputController(), const [
        TriggerDefinition(
          '@',
          items: [SelectOption('ada', 'Ada'), SelectOption('grace', 'Grace')],
        ),
      ], autoHighlight: false);
      c.openTrigger();
      expect(c.active, isNull);
      expect(c.navigated, false);
      c.move(1);
      expect(c.active, 'ada');
      expect(c.navigated, true);
      c.dismiss();
      c.reopen();
      c.move(-1);
      expect(c.active, 'grace');
      c.dispose();
    },
  );

  test(
    'cancelling a trigger menu opening preserves the trigger and query in the editor',
    () async {
      final editor = TokenInputController();
      final changes = <bool>[];
      final c = TriggerMenuController(editor, const [
        TriggerDefinition('@'),
        TriggerDefinition('/'),
      ], onOpenChange: (e) => changes.add(e.value));
      final expired = PopupOpenSignal()..cancel();
      expect(
        await c.openTrigger(
          signal: expired,
          reason: TriggerMenuReason.shortcut,
        ),
        TriggerMenuReason.shortcut,
      );
      expect(editor.label, isEmpty);
      expect(changes, isEmpty);
      final old = PopupOpenSignal();
      final first = c.openTrigger(signal: old);
      editor.insert([const TokenText('Ada')]);
      final cancel = PopupOpenSignal();
      expect(c.openTrigger(signal: cancel), same(first));
      await c.openTrigger(trigger: '/', signal: expired);
      expect(editor.label, '@Ada');
      expect(c.open, isTrue);
      cancel.cancel();
      expect(c.open, isFalse);
      expect(editor.label, '@Ada');
      final second = c.openTrigger();
      old.cancel();
      expect(c.open, isTrue);
      expect(editor.label, '@Ada');
      expect(await first, TriggerMenuReason.imperative);
      c.dispose();
      expect(await second, TriggerMenuReason.unmount);
    },
  );

  test(
    'imperative open types the trigger and shares its result through dismissal and disposal',
    () async {
      final attempts = <TriggerMenuReason>[], queries = <String>[];
      final editor = TokenInputController();
      final c = TriggerMenuController(
        editor,
        const [TriggerDefinition('@')],
        dismissible: false,
        onDismissAttempt: attempts.add,
        onQueryChange: (match, _) => queries.add(match.query),
      );
      final result = c.openTrigger();
      expect(editor.label, '@');
      expect(c.open, true);
      expect(c.openTrigger(), same(result));
      c.dismiss();
      expect(c.open, true);
      expect(attempts, [TriggerMenuReason.escape]);
      editor.insert([const TokenText('a')]);
      expect(queries, ['', 'a']);
      expect(c.setOpen(false), true);
      expect(await result, TriggerMenuReason.imperative);
      final reopened = c.openTrigger();
      c.dispose();
      expect(await reopened, TriggerMenuReason.unmount);
    },
  );

  test(
    'imperative close reopens on the next edit and insertion replaces the match',
    () {
      final editor = TokenInputController();
      final menu = TriggerMenuController(editor, const [
        TriggerDefinition('@'),
      ]);
      expect(menu.setOpen(true), false);
      editor.insert([const TokenText('@ad')]);
      expect(menu.setOpen(false), true);
      expect(menu.open, false);
      editor.insert([const TokenText('a')]);
      expect(menu.open, true);
      expect(
        menu.insert(
          const InputToken(type: 'person', value: 'ada', label: 'Ada'),
        ),
        true,
      );
      expect(menu.open, false);
      expect(editor.value.first, isA<InputToken>());
      expect(editor.label, 'Ada ');
      menu.dispose();
    },
  );

  test(
    'argument levels preserve selection values, optional tab behavior, veto, continue and submit',
    () {
      final editor = TokenInputController();
      int submits = 0;
      bool veto = false;
      final c = TriggerMenuController(
        editor,
        const [
          TriggerDefinition(
            '/',
            items: [
              TriggerOption(
                'assign',
                'Assign',
                after: TriggerAfter.submit,
                arguments: [
                  TriggerArgument(
                    'to',
                    required: true,
                    items: [SelectOption('alice', 'Alice')],
                  ),
                  TriggerArgument('note', hint: 'Add a note'),
                ],
              ),
              TriggerOption('and', 'And', after: TriggerAfter.continueChoosing),
            ],
          ),
        ],
        onSubmit: () => submits++,
        onSelect: (s) {
          if (veto) s.cancel();
        },
      );
      editor.insert([const TokenText('/a')]);
      expect(c.choose('assign'), true);
      expect(editor.label, '/Assign ');
      expect(c.argument?.name, 'to');
      expect(c.accept(tab: true), true);
      expect(c.hint, 'Add a note');
      editor.insert([const TokenText('today')]);
      veto = true;
      expect(c.accept(), false);
      expect(c.open, true);
      veto = false;
      expect(c.accept(), true);
      final token = editor.value.whereType<InputToken>().single;
      expect(token.label, 'Assign alice today');
      expect((token.data as Map)['arguments'], {
        'to': 'alice',
        'note': 'today',
      });
      expect(submits, 1);
      editor.insert([const TokenText(' /and')]);
      expect(c.choose('and'), true);
      expect(c.open, true);
      expect(c.choose('assign'), true);
      expect(c.accept(), true);
      expect(submits, 2);
      expect(
        (editor.value.whereType<InputToken>().last.data as Map)['trigger'],
        '',
      );
      expect(c.open, false);
    },
  );
  test('rules preserve offsets, boundary and full-width spelling', () {
    const rules = [
      TriggerDefinition('@', maxWords: 2),
      TriggerDefinition('[[', boundary: TriggerBoundary.line),
    ];
    expect(findTriggerMatch('x@ada', 5, rules), isNull);
    expect(findTriggerMatch('＠next Wed', 9, rules)?.query, 'next Wed');
    expect(findTriggerMatch('＠x y z', 6, rules), isNull);
    expect(findTriggerMatch('a\n[[demo', 8, rules)?.start, 2);
    expect(findTriggerMatch('x＠!', 3, rules), isNull);
  });
  test('choosing skips disabled items and reverts to trigger text', () {
    final e = TokenInputController(deletion: TokenDeletion.revert);
    final c = TriggerMenuController(e, const [
      TriggerDefinition(
        '@',
        items: [
          SelectOption('x', 'X', disabled: true),
          SelectOption('a', 'Ada'),
        ],
      ),
    ]);
    e.insert([const TokenText('@')]);
    expect(c.active, 'a');
    c.choose();
    expect(e.text, '[@Ada](mention:a) ');
    e.delete();
    e.delete();
    expect(e.label, '@Ada');
    c.dismiss();
    e.insert([const TokenText('m')]);
    expect(c.open, false);
    // Nothing matches "Adam", so reopening shows nothing until it matches.
    c.reopen();
    expect(c.open, false);
    e.delete();
    c.reopen();
    expect(c.open, true);
    c.dispose();
  });
  test('late suggestion response cannot replace newer results', () async {
    final e = TokenInputController(),
        loads = <String, Completer<List<SelectOption>>>{};
    final c = TriggerMenuController(e, [
      TriggerDefinition('@', load: (q) => (loads[q] = Completer()).future),
    ]);
    e.insert([const TokenText('@')]);
    e.insert([const TokenText('a')]);
    loads['a']!.complete([const SelectOption('a', 'Ada')]);
    loads['']!.complete([const SelectOption('b', 'Bea')]);
    await Future<void>.delayed(Duration.zero);
    expect(c.active, 'a');
    c.dispose();
  });
}
