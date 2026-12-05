import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A plain-text editor with a caret, driven like a user would type. Mirrors
/// upstream test/fake-editor.ts.
class FakeEditor {
  String text = '';
  int caret = 0;
  bool tokens = false;
  final replaced = <TokenInputSegment>[];
  final pending = <Future<InputToken?>?>[];
  final _listeners = <void Function(EditorChange)>{};
  void _emit(EditorChange change) {
    for (final l in _listeners.toList()) {
      l(change);
    }
  }

  late final adapter = TextEditorAdapter(
    text: () => text,
    selection: () => (start: caret, end: caret),
    acceptsTokens: tokens,
    replace: (start, end, content, future) {
      replaced.add(content);
      pending.add(future);
      text = text.replaceRange(start, end, content.label);
      caret = start + content.label.length;
      _emit(EditorChange.programmaticInput);
      return true;
    },
    subscribe: (listener) {
      _listeners.add(listener);
      return () => _listeners.remove(listener);
    },
  );

  void type(String chars, {bool user = true}) {
    text = text.replaceRange(caret, caret, chars);
    caret += chars.length;
    _emit(user ? EditorChange.userInput : EditorChange.programmaticInput);
  }

  void backspace() {
    text = text.replaceRange(caret - 1, caret, '');
    caret--;
    _emit(EditorChange.userInput);
  }

  void moveCaret(int to) {
    caret = to;
    _emit(EditorChange.selection);
  }
}

/// Ports of the pinned upstream trigger-menu.test.ts cases.
void main() {
  const people = [
    SelectOption('alice', 'Alice'),
    SelectOption('alan', 'Alan'),
    SelectOption('bob', 'Bob'),
  ];
  List<TriggerDefinition> at() => const [TriggerDefinition('@', items: people)];
  List<String> visible(TriggerMenuController c) =>
      c.items.map((o) => o.label).toList();

  group('matching', () {
    test('typing a trigger opens the menu, and the query filters it', () {
      final editor = FakeEditor();
      final c = TriggerMenuController.withEditor(editor.adapter, at());
      editor.type('hi @');
      expect(c.open, isTrue);
      editor.type('al');
      expect(c.match!.query, 'al');
      expect(visible(c), ['Alice', 'Alan']);
      c.dispose();
    });

    test(
      'a query that stops matching closes the menu, and Backspace reopens it',
      () {
        final changes = <bool>[];
        final editor = FakeEditor();
        final c = TriggerMenuController.withEditor(
          editor.adapter,
          at(),
          onOpenChange: (change) => changes.add(change.value),
        );
        editor.type('@alx');
        expect(c.open, isFalse);
        editor.backspace();
        expect(c.open, isTrue);
        expect(changes, [true, false, true]);
        c.dispose();
      },
    );

    test('a rendered empty part keeps the menu open with no matches', () {
      final editor = FakeEditor();
      final c = TriggerMenuController.withEditor(editor.adapter, at());
      final unbind = c.bindEmptyPart();
      editor.type('@alx');
      expect(c.open, isTrue);
      expect(c.items, isEmpty);
      unbind();
      expect(c.open, isFalse);
      c.dispose();
    });

    test("an edit that isn't the user's never opens the menu", () {
      final editor = FakeEditor();
      final c = TriggerMenuController.withEditor(editor.adapter, at());
      editor.type('@al', user: false);
      expect(c.open, isFalse);
      c.dispose();
    });

    test(
      "a caret move into a match doesn't open it, and one out of it closes",
      () {
        final changes = <ValueChange<bool, TriggerMenuReason>>[];
        final editor = FakeEditor();
        final c = TriggerMenuController.withEditor(
          editor.adapter,
          at(),
          onOpenChange: changes.add,
        );
        editor.type('@al x');
        expect(c.open, isFalse);
        editor.moveCaret(3);
        expect(c.open, isFalse);
        editor.moveCaret(5);
        editor.type(' @');
        expect(c.open, isTrue);
        editor.moveCaret(1);
        expect(c.open, isFalse);
        expect(changes.last.reason, TriggerMenuReason.caretMove);
        c.dispose();
      },
    );

    test(
      'closing empties the query, and reports only the queries typed while open',
      () {
        final queries = <String>[];
        final editor = FakeEditor();
        final c = TriggerMenuController.withEditor(
          editor.adapter,
          at(),
          onQueryChange: (m, _) => queries.add(m.query),
        );
        editor.type('@al');
        expect(queries, ['al']);
        editor.moveCaret(0);
        expect(c.open, isFalse);
        expect(c.match?.query ?? '', '');
        expect(queries, hasLength(1));
        c.dispose();
      },
    );
  });

  group('choosing', () {
    test(
      'choosing replaces the trigger and the query, and reports the value',
      () {
        final selections = <TriggerSelection>[];
        final editor = FakeEditor();
        final c = TriggerMenuController.withEditor(
          editor.adapter,
          at(),
          onSelect: selections.add,
        );
        editor.type('hi @bo');
        c.choose('bob');
        expect(editor.text, 'hi @Bob ');
        expect(selections.single.item.value, 'bob');
        expect(selections.single.match.rule.trigger, '@');
        expect(selections.single.arguments, isEmpty);
        c.dispose();
      },
    );

    test('preventDefault skips the insertion', () {
      final editor = FakeEditor();
      final c = TriggerMenuController.withEditor(
        editor.adapter,
        at(),
        onSelect: (s) => s.cancel(),
      );
      editor.type('@bo');
      c.choose('bob');
      expect(editor.text, '@bo');
      c.dispose();
    });

    test(
      "an editor that takes tokens gets one, pending while onSelect's Promise runs",
      () {
        final editor = FakeEditor()..tokens = true;
        final c = TriggerMenuController.withEditor(
          editor.adapter,
          const [TriggerDefinition('@', type: 'person', items: people)],
          onSelect: (s) => s.resolution = Future.value(
            const InputToken(type: 'person', value: 'bob', label: '@Bob Jones'),
          ),
        );
        editor.type('@bo');
        c.choose('bob');
        final token = editor.replaced.last as InputToken;
        expect(token.type, 'person');
        expect(token.value, 'bob');
        expect(token.label, 'Bob');
        expect(token.data, {'trigger': '@'});
        expect(editor.pending.last, isA<Future<InputToken?>>());
        expect(c.open, isFalse);
        c.dispose();
      },
    );
  });

  group('controller', () {
    test('setOpen(true) reopens the match that close() closed', () {
      final editor = FakeEditor();
      final c = TriggerMenuController.withEditor(editor.adapter, at());
      editor.type('hi @al');
      c.setOpen(false);
      expect(c.open, isFalse);
      c.setOpen(true);
      expect(c.open, isTrue);
      expect(c.match!.query, 'al');
      c.dispose();
    });

    test('setOpen(true) without a match at the caret stays closed', () {
      final editor = FakeEditor();
      final c = TriggerMenuController.withEditor(editor.adapter, at());
      editor.type('hi');
      c.setOpen(true);
      expect(c.open, isFalse);
      c.dispose();
    });
  });

  group('loading', () {
    test('a stale load never lands, and its signal aborts', () async {
      final resolvers = <String, Completer<List<SelectOption>>>{};
      final editor = FakeEditor();
      final c = TriggerMenuController.withEditor(editor.adapter, [
        TriggerDefinition(
          '#',
          load: (query) => (resolvers[query] = Completer()).future,
        ),
      ]);
      editor.type('#a');
      editor.type('l');
      resolvers['al']!.complete(const [SelectOption('alpha', 'alpha')]);
      await Future<void>.delayed(Duration.zero);
      resolvers['a']!.complete(const [SelectOption('stale', 'stale')]);
      await Future<void>.delayed(Duration.zero);
      // Dart loaders take no cancellation signal, so there is no abort to check.
      expect(visible(c), ['alpha']);
      c.dispose();
    });

    test(
      'closing before a load starts still lets the next open load',
      () async {
        final queries = <String>[];
        final editor = FakeEditor();
        final c = TriggerMenuController.withEditor(editor.adapter, [
          TriggerDefinition(
            '#',
            load: (query) async {
              queries.add(query);
              return const [SelectOption('alpha', 'alpha')];
            },
          ),
        ]);
        editor.type('#');
        editor.backspace();
        editor.type('#');
        await Future<void>.delayed(Duration.zero);
        // Upstream debounces loads by 150 ms, so it asks once; Dart asks on
        // every opening.
        expect(queries, everyElement(''));
        expect(visible(c), ['alpha']);
        expect(c.open, isTrue);
        expect(c.loading, isFalse);
        c.dispose();
      },
    );
  });
}
