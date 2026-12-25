import 'dart:async';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('an owner can restore a vetoed edit with its intended caret', () {
    final editor = TokenInputController(
      controlledValue: const [TokenText('ab')],
      onChange: (event) => event.cancel(),
    );
    editor.select(1, 1);
    expect(editor.insert([const TokenText('x')]), false);
    expect((editor.label, editor.start, editor.end), ('ab', 1, 1));
    editor.syncValue(const [TokenText('ab')]);
    editor.syncValue(const [TokenText('axb')]);
    expect((editor.label, editor.start, editor.end), ('axb', 2, 2));
    expect(editor.canUndo, false);
  });

  test(
    'controlled edits honor a synchronous veto and record acknowledged edits',
    () {
      late TokenInputController editor;
      var veto = true;
      editor = TokenInputController(
        controlledValue: const [],
        onChange: (change) {
          editor.syncValue(change.value);
          if (veto) change.cancel();
        },
      );
      expect(editor.insert([const TokenText('no')]), false);
      expect(editor.value, isEmpty);
      expect(editor.canUndo, false);
      veto = false;
      expect(editor.insert([const TokenText('yes')]), true);
      expect((editor.label, editor.start), ('yes', 3));
      expect(editor.history(), true);
      expect(editor.value, isEmpty);
      expect(editor.canRedo, true);
    },
  );

  test(
    'token resolving before its controlled owner accepts is settled on acknowledgement',
    () async {
      List<TokenInputSegment>? next;
      final owner = TokenInputController(
        controlledValue: const [],
        onChange: (e) => next = e.value,
      );
      final result = Completer<InputToken?>();
      owner.replacePending(
        0,
        0,
        const InputToken(type: 'mention', value: 'ada', label: 'Loading'),
        result.future,
      );
      expect(owner.value, isEmpty);
      result.complete(
        const InputToken(type: 'mention', value: 'ada', label: 'Ada'),
      );
      await Future<void>.delayed(Duration.zero);
      owner.syncValue(next!);
      await Future<void>.delayed(Duration.zero);
      expect((next!.first as InputToken).label, 'Ada');
      owner.syncValue(next!);
      expect(owner.label, 'Ada ');
      expect(owner.history(), true);
      owner.syncValue(next!);
      expect(owner.value, isEmpty);
    },
  );

  test('word and line deletion stop at tokens and line breaks', () {
    final c = TokenInputController(
      initial: [
        const TokenText('one '),
        const InputToken(type: 'person', value: 'ada', label: 'Ada'),
        const TokenText('  two\nthree'),
      ],
    );
    c.delete(unit: TokenDeletionUnit.line);
    expect(c.label, 'one Ada  two\n');
    c.delete(unit: TokenDeletionUnit.line);
    expect(c.label, 'one Ada  two');
    c.delete(unit: TokenDeletionUnit.word);
    c.delete(unit: TokenDeletionUnit.word);
    expect(c.label, 'one Ada');
    c.delete(unit: TokenDeletionUnit.word);
    expect(c.label, 'one ');
    c.select(0, 0);
    c.delete(unit: TokenDeletionUnit.line, backward: false);
    expect(c.label, '');
  });

  test(
    'clipboard can expose a readable label while retaining escaped token data',
    () {
      final c = TokenInputController(
        copyAsLabel: true,
        initial: [
          const InputToken(type: 'file', value: 'src/a&b', label: 'A "<&>'),
        ],
      );
      c.select(0, 1);
      final transfer = c.clipboard();
      expect(transfer.plain, 'A "<&>');
      expect(transfer.html, contains('&quot;'));
      final dest = TokenInputController();
      expect(dest.pasteClipboard(transfer.plain, html: transfer.html), true);
      final t = dest.value.whereType<InputToken>().single;
      expect(t.label, transfer.plain);
      expect(t.value, 'src/a&b');
    },
  );
  test('typing groups end after a pause, whitespace or caret jump', () {
    var elapsed = Duration.zero;
    final c = TokenInputController(clock: () => elapsed);
    void type(String value) =>
        c.insert([TokenText(value)], reason: TokenChangeReason.input);
    type('a');
    elapsed += const Duration(milliseconds: 499);
    type('b');
    elapsed += const Duration(milliseconds: 500);
    type('c');
    type(' ');
    type('d');
    type('e');
    c.history();
    expect(c.label, 'abc ');
    c.history();
    expect(c.label, 'abc');
    c.history();
    expect(c.label, 'ab');
    c.history();
    expect(c.label, '');
    c.history(redo: true);
    c.select(0, 0);
    type('x');
    expect(c.canRedo, false);
    c.history();
    expect(c.label, 'ab');
  });
  test(
    'settlement rewrites undo entries and rejects only the original token',
    () async {
      final c = TokenInputController(initial: [const TokenText('A')]);
      final success = Completer<InputToken?>();
      c.replacePending(
        1,
        1,
        const InputToken(value: 'x', type: 'file', label: 'Loading'),
        success.future,
      );
      final id = c.value.whereType<InputToken>().single.id;
      // The pending token got a space after it; delete the token itself.
      c.select(1, 2);
      c.delete();
      success.complete(
        const InputToken(value: 'server', type: 'file', label: 'Ready'),
      );
      await Future<void>.delayed(Duration.zero);
      c.history();
      final restored = c.value.whereType<InputToken>().single;
      expect(
        (restored.id, restored.label, restored.status),
        (id, 'Ready', null),
      );
      final failure = Completer<InputToken?>();
      c.replacePending(
        0,
        0,
        const InputToken(value: 'y', type: 'file', label: 'Another'),
        failure.future,
      );
      c.select(c.length, c.length);
      c.insert([const TokenText('Z')]);
      failure.completeError(StateError('rejected'));
      await Future<void>.delayed(Duration.zero);
      // The rejected token leaves the space it was given.
      expect(c.label, ' AReady Z');
      expect(c.end, 5);
      c.history();
      expect(c.label, ' AReady ');
      expect(c.end, 4);
    },
  );
  const ada = InputToken(type: 'person', value: 'a(b)', label: '[Ada]');
  test('codec round trips literal links, escapes and tokens', () {
    final c = TokenInputController(
      initial: [const TokenText(r'Ask \[@Ada](person:a)\'), ada],
    );
    final parsed = c.codec.parse(c.text);
    expect(parsed.first.label, c.value.first.label);
    expect((parsed.last as InputToken).value, 'a(b)');
    expect(parsed.last.label, '[Ada]');
    expect(c.codec.encode(parsed), c.text);
  });
  test('atomic deletion, selection and history restore token identity', () {
    final c = TokenInputController(
      initial: [const TokenText('Ask '), ada, ada],
      deletion: TokenDeletion.select,
    );
    final ids = c.value.whereType<InputToken>().map((v) => v.id).toSet();
    expect(ids.length, 2);
    c.delete();
    expect((c.start, c.end), (5, 6));
    c.delete();
    expect(c.length, 5);
    c.history();
    expect(c.value.whereType<InputToken>().map((v) => v.id).toSet(), ids);
    c.history(redo: true);
    expect(c.length, 5);
  });
  test('cancelled changes preserve undo history', () {
    final c = TokenInputController(
      onChange: (e) {
        if (e.reason == TokenChangeReason.undo) e.cancel();
      },
    );
    c.insert([ada]);
    expect(c.history(), false);
    expect(c.label, '[Ada] ');
  });

  test('text with many unfinished tokens parses in one pass', () {
    const codec = TokenCodec();
    final watch = Stopwatch()..start();
    for (final text in ['[@' * 100000, '${'[@' * 100000}](x']) {
      expect(codec.parse(text).single.label, text);
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    // Unfinished openers join the label of the token they lead into.
    final token = codec.parse(r'a [@b [@c\] d](user:1)').last as InputToken;
    expect((token.label, token.value), ('b [@c] d', '1'));
    final next = codec.parse('[@a] [@b](user:2)');
    expect(next.first.label, '[@a] ');
    expect((next.last as InputToken).value, '2');
  });

  test('marked tokens paste only when they read like the plain text', () {
    const html =
        '<p>Hi</p><span data-ui-tokens="[@Ada](user:1)&#47;\nx">Ada</span>';
    List<TokenInputSegment> pasted(String plain) {
      final c = TokenInputController()..pasteClipboard(plain, html: html);
      return c.value;
    }

    expect(pasted('Ada/\r\nx').whereType<InputToken>().single.value, '1');
    expect(pasted('[@Ada](user:1)/\nx').first, isA<InputToken>());
    expect(pasted('Grace').single.label, 'Grace');
  });
}
