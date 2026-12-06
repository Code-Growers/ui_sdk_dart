import 'dart:math';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream token-input-model.test.ts cases. The model
/// helpers live on [TokenInputController] and [TokenCodec] in Dart.
void main() {
  const alice = InputToken(
    type: 'mention',
    value: 'alice',
    label: '@Alice',
    id: 'a',
  );
  const file = InputToken(
    type: 'file',
    value: 'src/a.ts',
    label: 'a.ts',
    id: 'f',
  );
  const unnamed = InputToken(type: 'file', value: 'src/a.ts', label: 'a.ts');
  InputToken withId(String id) =>
      InputToken(type: file.type, value: file.value, label: file.label, id: id);
  List<TokenInputSegment> normalize(List<TokenInputSegment> parts) =>
      TokenInputController(initial: parts).value;
  List<Object> plain(Iterable<TokenInputSegment> value) => [
    for (final s in value)
      if (s is InputToken) (s.type, s.value, s.label) else s.label,
  ];

  group('values and offsets', () {
    test(
      'normalizing merges strings, drops empty ones and gives tokens ids',
      () {
        final value = normalize([
          const TokenText('a'),
          const TokenText(''),
          const TokenText('b'),
          const InputToken(type: 'x', value: '1', label: 'One'),
          const TokenText(''),
          const TokenText('c'),
        ]);
        expect(value, hasLength(3));
        expect(value[0].label, 'ab');
        expect((value[1] as InputToken).id, matches(RegExp(r'^t\d+$')));
        expect(normalize([alice])[0], same(alice));
      },
    );

    test(
      'a repeated id stays with the first token, and the next gets a new one',
      () {
        final value = normalize([alice, alice]);
        expect(value[0], same(alice));
        expect((value[1] as InputToken).id, isNot('a'));
      },
    );

    test('a generated id skips one a token supplies', () {
      final generated = normalize([unnamed]).single as InputToken;
      final next = 't${int.parse(generated.id!.substring(1)) + 1}';
      final value = normalize([unnamed, withId(next)]);
      expect((value[1] as InputToken).id, next);
      expect((value[0] as InputToken).id, isNot(next));
    });

    test(
      'a supplied id too large to count past leaves generated ids unique',
      () {
        normalize([withId('t99999999999999999999')]);
        final first = normalize([unnamed]).single as InputToken;
        final second = normalize([unnamed]).single as InputToken;
        expect(first.id, isNot(second.id));
      },
    );

    test('a token counts as one offset', () {
      final c = TokenInputController(
        initial: [
          const TokenText('hi '),
          alice,
          const TokenText(' and '),
          file,
        ],
      );
      expect(c.length, 10);
      expect(c.offsetText, 'hi ￼ and ￼');
      expect(c.slice(3, 4).single, same(alice));
      expect(c.slice(9, 10).single, same(file));
    });

    test('slicing keeps whole tokens', () {
      final c = TokenInputController(
        initial: [const TokenText('hi '), alice, const TokenText('!')],
      );
      expect(plain(c.slice(2, 4)), [' ', ('mention', 'alice', '@Alice')]);
      expect(c.slice(2, 4)[1], same(alice));
      expect(plain(c.slice(4, c.length)), ['!']);
    });

    test(
      'an edit over a token removes all of it, and edits before it shift it',
      () {
        List<TokenInputSegment> initial() => [
          const TokenText('ab'),
          alice,
          const TokenText('cd'),
        ];
        final c = TokenInputController(initial: initial())
          ..replace(1, 3, [const TokenText('X')]);
        expect(plain(c.value), ['aXcd']);
        final shifted = TokenInputController(initial: initial())
          ..replace(0, 0, [const TokenText('zz')]);
        expect(shifted.slice(4, 5).single, same(alice));
        final removed = TokenInputController(initial: initial())
          ..replace(2, 3, []);
        expect(removed.value.whereType<InputToken>(), isEmpty);
      },
    );

    test(
      "word deletion stops at tokens, and removes just the token when it's next",
      () {
        int boundary(int at, {bool backward = true}) {
          final c = TokenInputController(
            initial: [
              const TokenText('one '),
              alice,
              const TokenText('two three'),
            ],
          )..select(at, at);
          c.delete(backward: backward, unit: TokenDeletionUnit.word);
          return backward ? c.start : at + (14 - c.length);
        }

        expect(boundary(14), 9);
        expect(boundary(8), 5);
        expect(boundary(5), 4);
        expect(boundary(4), 0);
        expect(boundary(4, backward: false), 5);
      },
    );

    test('line deletion goes to the start of the line', () {
      int boundary(int at, {bool backward = true}) {
        final c = TokenInputController(initial: [const TokenText('one\ntwo')])
          ..select(at, at);
        c.delete(backward: backward, unit: TokenDeletionUnit.line);
        return backward ? c.start : at + (7 - c.length);
      }

      expect(boundary(7), 4);
      expect(boundary(4), 3);
      expect(boundary(0, backward: false), 3);
    });
  });

  group('codec', () {
    test('tokens are written as links and labels as text', () {
      final c = TokenInputController(
        initial: [
          const TokenText('Summarize '),
          file,
          const TokenText(' for '),
          alice,
        ],
      );
      expect(
        c.text,
        'Summarize [@a.ts](file:src/a.ts) for [@@Alice](mention:alice)',
      );
      expect(c.label, 'Summarize a.ts for @Alice');
    });

    test('labels and values with brackets and parentheses round-trip', () {
      const codec = TokenCodec();
      const token = InputToken(
        type: 'file',
        value: 'a (copy).ts',
        label: r'[draft] a\b',
        id: 'x',
      );
      final parsed = codec.parse(codec.encode([token]));
      expect(plain(parsed), [('file', 'a (copy).ts', r'[draft] a\b')]);
      expect((parsed.single as InputToken).id, isA<String>());
    });

    test('text that looks like a token stays text', () {
      const codec = TokenCodec();
      final value = normalize([
        const TokenText(r'see [@x](y:z) and \[@q](r:s)'),
      ]);
      expect(plain(codec.parse(codec.encode(value))), plain(value));
    });

    test('malformed links are text', () {
      const codec = TokenCodec();
      expect(plain(codec.parse('[@open](type:val')), ['[@open](type:val']);
      expect(plain(codec.parse('[@a](b c:d)')), ['[@a](b c:d)']);
    });

    test('any value round-trips through the codec', () {
      const codec = TokenCodec();
      final random = Random(42);
      const alphabet = [
        'a', 'b', ' ', '\n', '[', ']', '(', ')', '@', r'\', ':', 'é', '山', //
        '[@', r'\[@',
      ];
      String text() => List.generate(
        random.nextInt(8),
        (_) => alphabet[random.nextInt(alphabet.length)],
      ).join();
      const types = ['mention', 'file', 'skill-run', 'a_b'];
      for (var run = 0; run < 3000; run++) {
        final segments = <TokenInputSegment>[
          for (var i = random.nextInt(6); i > 0; i--)
            random.nextDouble() < 0.5
                ? TokenText(text())
                : InputToken(
                    type: types[random.nextInt(types.length)],
                    value: text(),
                    label: text(),
                    status: random.nextDouble() < 0.3 ? 'pending' : null,
                    data: random.nextDouble() < 0.3 ? {'run': 'running'} : null,
                  ),
        ];
        final value = normalize(segments);
        expect(
          plain(codec.parse(codec.encode(value))),
          plain(value),
          reason: '$segments',
        );
      }
    });

    test('a long run of backslashes round-trips without stalling', () {
      const codec = TokenCodec();
      final slashes = r'\' * 200000;
      final value = normalize([TokenText('${slashes}x[@'), alice]);
      final watch = Stopwatch()..start();
      final text = codec.encode(value);
      expect(watch.elapsedMilliseconds, lessThan(500));
      expect(codec.parse(text)[0].label, value[0].label);
    });

    test('a custom codec writes and reads its own format', () {
      final slack = _SlackCodec();
      final value = normalize([const TokenText('hi '), alice]);
      expect(slack.encode(value), 'hi <@alice>');
      expect(slack.encode(slack.parse('hi <@bob>')), 'hi <@bob>');
      expect(const TokenCodec().escapeText('[@', beforeToken: false), r'\[@');
    });
  });

  group('createUndoStack', () {
    test('typing within the delay joins one entry', () {
      var now = Duration.zero;
      final c = TokenInputController(clock: () => now);
      for (final (ms, text) in [(0, 'a'), (100, 'b'), (200, 'c')]) {
        now = Duration(milliseconds: ms);
        c.insert([TokenText(text)], reason: TokenChangeReason.input);
      }
      expect(c.history(), isTrue);
      expect(c.label, '');
      expect(c.canUndo, isFalse);
    });

    test('a pause starts a new entry', () {
      var now = Duration.zero;
      final c = TokenInputController(clock: () => now);
      c.insert([const TokenText('a')], reason: TokenChangeReason.input);
      now = const Duration(milliseconds: 700);
      c.insert([const TokenText('b')], reason: TokenChangeReason.input);
      expect(c.history(), isTrue);
      expect(c.label, 'a');
    });

    test('redo walks forward, and a new edit drops what was undone', () {
      final c = TokenInputController();
      c.replace(0, c.length, [const TokenText('a')]);
      c.replace(0, c.length, [const TokenText('b')]);
      expect(c.history(), isTrue);
      expect(c.label, 'a');
      expect(c.history(redo: true), isTrue);
      expect(c.label, 'b');
      c.history();
      c.replace(0, c.length, [const TokenText('c')]);
      expect(c.history(redo: true), isFalse);
    });

    test(
      'another kind of edit starts a new entry, and an edit without a group is its own',
      () {
        var now = Duration.zero;
        final c = TokenInputController(clock: () => now);
        void at(int ms) => now = Duration(milliseconds: ms);
        c.insert([const TokenText('ab')], reason: TokenChangeReason.input);
        at(10);
        c.delete();
        at(20);
        // A raw edit with no group, as upstream records "a@x"; insert would
        // also add the space after a lone token.
        c.replace(c.start, c.end, [alice]);
        at(30);
        c.insert([const TokenText('y')], reason: TokenChangeReason.input);
        expect(c.history(), isTrue);
        expect(c.label, 'a@Alice');
        expect(c.history(), isTrue);
        expect(c.label, 'a');
        expect(c.history(), isTrue);
        expect(c.label, 'ab');
      },
    );

    test('sealing ends the group', () {
      final c = TokenInputController(clock: () => Duration.zero);
      c.insert([const TokenText('a')], reason: TokenChangeReason.input);
      c.sealHistory();
      c.insert([const TokenText('b')], reason: TokenChangeReason.input);
      c.history();
      expect(c.label, 'a');
    });

    test('the limit drops the oldest entries', () {
      final c = TokenInputController(historyLimit: 2);
      for (var value = 1; value <= 5; value++) {
        c.replace(0, c.length, [TokenText('$value')]);
      }
      expect(c.history(), isTrue);
      expect(c.label, '4');
      expect(c.history(), isTrue);
      expect(c.label, '3');
      expect(c.history(), isFalse);
    });
  });
}

class _SlackCodec extends TokenCodec {
  @override
  String format(InputToken t) => '<@${t.value}>';

  @override
  List<TokenInputSegment> parse(String s) => [
    for (final part
        in s
            .splitMapJoin(
              RegExp(r'<@\w+>'),
              onMatch: (m) => '\u0000${m[0]}\u0000',
              onNonMatch: (n) => n,
            )
            .split('\u0000'))
      if (RegExp(r'^<@(\w+)>$').firstMatch(part) case final m?)
        InputToken(type: 'mention', value: m[1]!, label: '@${m[1]}')
      else if (part.isNotEmpty)
        TokenText(part),
  ];
}
