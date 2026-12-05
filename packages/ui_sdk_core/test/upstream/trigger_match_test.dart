import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream trigger-match.test.ts cases. Dart receives the
/// whole text with the caret at its end instead of a window and its offset,
/// and has no separate isValidQuery, isAtBoundary, lookBehind or
/// normalizeTriggerText helpers, so those cases check the same behavior
/// through findTriggerMatch.
void main() {
  const mention = TriggerDefinition('@');
  const command = TriggerDefinition('/', boundary: TriggerBoundary.start);

  /// The match for text that ends at the caret, as `query@start` or null.
  String? match(
    String text, [
    List<TriggerDefinition> rules = const [mention],
  ]) {
    final found = findTriggerMatch(text, text.length, rules);
    return found == null
        ? null
        : '${found.rule.trigger}${found.query}@${found.start}';
  }

  group('findTriggerMatch', () {
    for (final (text, expected) in [
      ('@', '@@0'),
      ('@al', '@al@0'),
      ('hi @al', '@al@3'),
      ('hi @José', '@José@3'),
      ('hi @山田', '@山田@3'),
      ('@mañana', '@mañana@0'),
      ('(@al', '@al@1'),
      ('[@al', '@al@1'),
      ('"@al', '@al@1'),
      ('￼@al', '@al@1'),
      ('line\n@al', '@al@5'),
      ('a.b-c_d @x.y-z_w', '@x.y-z_w@8'),
    ]) {
      test('matches ${_json(text)} as $expected', () {
        expect(match(text), expected);
      });
    }

    for (final (text, reason) in [
      ('mail@al', "mid-word, a word trigger doesn't match"),
      ('@ al', 'a trigger followed by whitespace is text'),
      ('@al ', 'a space ends a query without spaces'),
      ('@al\n', 'a new line ends it'),
      ('@a!b', 'punctuation ends it'),
      ('hello', 'no trigger'),
      ('', 'nothing'),
    ]) {
      test("doesn't match ${_json(text)}: $reason", () {
        expect(match(text), isNull);
      });
    }

    test('the nearest trigger before the caret wins', () {
      expect(match('@ann @bo'), '@bo@5');
    });

    test('a full-width trigger an input method committed matches', () {
      expect(match('＠al'), '@al@0');
      expect(match('x ／m', [const TriggerDefinition('/')]), '/m@2');
    });

    test(
      'boundary start matches only at offset 0, so a leading space escapes it',
      () {
        expect(match('/mod', [command]), '/mod@0');
        expect(match(' /mod', [command]), isNull);
        expect(match('a /mod', [command]), isNull);
      },
    );

    test('boundary line matches at the start of any line', () {
      const rule = TriggerDefinition('/', boundary: TriggerBoundary.line);
      expect(match('one\n/x', [rule]), '/x@4');
      expect(match('one /x', [rule]), isNull);
    });

    test('boundary anywhere matches mid-word', () {
      expect(
        match('mail@al', [
          const TriggerDefinition('@', boundary: TriggerBoundary.anywhere),
        ]),
        '@al@4',
      );
    });

    test('spaces allow phrases, and a number caps the words', () {
      const phrases = TriggerDefinition('@', allowSpaces: true);
      const twoWords = TriggerDefinition('@', maxWords: 2);
      expect(match('@next wed', [phrases]), '@next wed@0');
      expect(match('@next ', [phrases]), '@next @0');
      expect(match('@a  b', [phrases]), isNull);
      expect(match('@a b', [twoWords]), '@a b@0');
      expect(match('@a b ', [twoWords]), '@a b @0');
      expect(match('@a b c', [twoWords]), isNull);
    });

    test('a multi-character trigger matches', () {
      expect(match('see [[Page', [const TriggerDefinition('[[')]), '[[Page@4');
    });

    test('triggers with regex characters are matched literally', () {
      expect(match('x ]a', [const TriggerDefinition(']')]), ']a@2');
      expect(
        match('x -a', [TriggerDefinition('-', pattern: RegExp('[a-z]'))]),
        '-a@2',
      );
      expect(match('x .*a', [const TriggerDefinition('.*')]), '.*a@2');
    });

    test('a pattern with the global flag tests every character the same', () {
      // Dart patterns carry no lastIndex state; the same rule matches twice.
      final rule = TriggerDefinition('#', pattern: RegExp('[a-z]'));
      expect(match('#abc', [rule]), '#abc@0');
      expect(match('#abc', [rule]), '#abc@0');
    });

    test('maxLength ends a long query', () {
      expect(
        match('@abcd', [const TriggerDefinition('@', maxLength: 3)]),
        isNull,
      );
      expect(
        match('@abc', [const TriggerDefinition('@', maxLength: 3)]),
        '@abc@0',
      );
    });

    test(
      'the offset says where the text starts, and an unknown character before it is no boundary',
      () {
        // Dart reads the whole text, so the offset is the caret's position in it.
        expect(
          findTriggerMatch('${'x' * 10} @al', 14, const [mention])?.start,
          11,
        );
        expect(findTriggerMatch('${'x' * 10}@al', 13, const [mention]), isNull);
      },
    );

    test('a token reads as U+FFFC and ends a query', () {
      expect(match('@al￼b'), isNull);
    });

    test('reports which rule matched', () {
      const slash = TriggerDefinition('/');
      expect(
        findTriggerMatch('hi /x', 5, const [mention, slash])?.rule,
        same(slash),
      );
    });
  });

  group('isValidQuery and isAtBoundary', () {
    test('an empty query is valid', () {
      expect(findTriggerMatch('@', 1, const [mention])?.query, '');
    });

    test('a word trigger needs whitespace or an opener before it', () {
      expect(findTriggerMatch('a @', 3, const [mention])?.start, 2);
      expect(findTriggerMatch('a@', 2, const [mention]), isNull);
    });

    test(
      'lookBehind covers the longest query and trigger plus the boundary character',
      () {
        const rules = [mention, TriggerDefinition('[[', maxLength: 80)];
        final longest = 'x ${'[['}${'a' * 80}';
        expect(findTriggerMatch(longest, longest.length, rules)?.start, 2);
        final tooLong = 'x ${'[['}${'a' * 81}';
        expect(findTriggerMatch(tooLong, tooLong.length, rules), isNull);
      },
    );

    test('normalizes full-width triggers without moving offsets', () {
      const rules = [
        TriggerDefinition('@'),
        TriggerDefinition('#'),
        TriggerDefinition('/'),
      ];
      expect(findTriggerMatch('＠a', 2, rules)?.start, 0);
      expect(findTriggerMatch('x ＃b', 4, rules)?.start, 2);
      expect(findTriggerMatch('x y ／c', 6, rules)?.start, 4);
    });
  });

  group('mapDismissed', () {
    // Dart keeps the dismissed match inside TriggerMenuController, so these
    // check what an editor shows after the edit.
    (TokenInputController, TriggerMenuController) dismissed() {
      final editor = TokenInputController();
      final menu = TriggerMenuController(editor, const [
        TriggerDefinition(
          '@',
          items: [SelectOption('ada', 'Ada'), SelectOption('alan', 'Alan')],
        ),
      ]);
      editor.insert([const TokenText('hi @al')]);
      expect(menu.open, isTrue);
      menu.dismiss();
      expect(menu.open, isFalse);
      return (editor, menu);
    }

    test('typing at its end or inside grows it', () {
      final (editor, menu) = dismissed();
      editor.insert([const TokenText('i')]);
      expect(menu.open, isFalse);
      editor.replace(5, 6, const []);
      expect(menu.open, isFalse);
      menu.dispose();
    });

    test('deleting or replacing the trigger clears it', () {
      final (editor, menu) = dismissed();
      editor.replace(3, 4, const []);
      expect(menu.open, isFalse);
      editor.insert([const TokenText('@')]);
      expect(menu.open, isTrue);
      menu.dispose();
    });
  });
  group('mapDismissed as a function', () {
    const TriggerDismissal dismissed = (trigger: '@', start: 3, end: 6);

    test('an edit before shifts it', () {
      expect(mapDismissed(dismissed, (start: 0, end: 0), 2), (
        trigger: '@',
        start: 5,
        end: 8,
      ));
      expect(mapDismissed(dismissed, (start: 0, end: 2), 0), (
        trigger: '@',
        start: 1,
        end: 4,
      ));
    });

    test('typing at its end or inside grows it', () {
      expect(mapDismissed(dismissed, (start: 6, end: 6), 3), (
        trigger: '@',
        start: 3,
        end: 9,
      ));
      expect(mapDismissed(dismissed, (start: 5, end: 6), 0), (
        trigger: '@',
        start: 3,
        end: 5,
      ));
    });

    test('deleting or replacing the trigger clears it', () {
      expect(mapDismissed(dismissed, (start: 3, end: 4), 0), isNull);
      expect(mapDismissed(dismissed, (start: 2, end: 4), 1), isNull);
    });

    test('an edit after it leaves it', () {
      expect(mapDismissed(dismissed, (start: 10, end: 12), 5), dismissed);
    });

    test('random edits never leave a range that ends before its trigger', () {
      var seed = 7;
      double random() {
        seed = (seed * 1103515245 + 12345) % 2147483648;
        return seed / 2147483648;
      }

      for (var run = 0; run < 2000; run++) {
        TriggerDismissal? range = (trigger: '@', start: 5, end: 9);
        for (var step = 0; step < 10 && range != null; step++) {
          final start = (random() * 20).floor();
          final end = start + (random() * 4).floor();
          range = mapDismissed(range, (
            start: start,
            end: end,
          ), (random() * 4).floor());
          if (range != null) {
            expect(range.end, greaterThanOrEqualTo(range.start + 1));
          }
        }
      }
    });

    test('an edit before a dismissed menu keeps it closed', () {
      final editor = TokenInputController();
      final menu = TriggerMenuController(editor, const [
        TriggerDefinition(
          '@',
          items: [SelectOption('ada', 'Ada'), SelectOption('alan', 'Alan')],
        ),
      ]);
      editor.insert([const TokenText('hi @al')]);
      menu.dismiss();
      expect(menu.open, isFalse);
      editor.replace(0, 0, const [TokenText('oh ')]);
      editor.select(editor.offsetText.length, editor.offsetText.length);
      expect(menu.open, isFalse);
      editor.insert([const TokenText('a')]);
      expect(menu.open, isFalse);
      menu.dispose();
    });
  });
}

String _json(String text) =>
    '"${text.replaceAll('\n', r'\n').replaceAll('￼', r'￼')}"';
