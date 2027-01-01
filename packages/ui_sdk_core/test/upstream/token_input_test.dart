import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream token-input.test.ts cases.
void main() {
  const file = InputToken(type: 'file', value: 'src/a.ts', label: 'a.ts');
  InputToken withLabel(InputToken t, String label, {String? id}) =>
      InputToken(type: t.type, value: t.value, label: label, id: id ?? t.id);
  List<InputToken> tokens(TokenInputController c) =>
      c.value.whereType<InputToken>().toList();
  Future<void> settle(Future<void> failed) async {
    await failed.catchError((_) {});
    await Future<void>.delayed(Duration.zero);
  }

  group('token ids', () {
    test(
      'a repeated id names one token, so updating or removing it touches only that one',
      () {
        final c = TokenInputController(
          initial: [
            withLabel(file, 'a.ts', id: 'a'),
            const TokenText(' '),
            withLabel(file, 'a.ts', id: 'a'),
          ],
        );
        expect(tokens(c).map((t) => t.id).toSet(), hasLength(2));
        expect(c.updateToken('a', (t) => withLabel(t, 'b.ts')), isTrue);
        expect(tokens(c).map((t) => t.label), ['b.ts', 'a.ts']);
        expect(c.canUndo, isFalse, reason: 'An update adds no undo step.');
        c.removeToken('a');
        expect(tokens(c), hasLength(1));
      },
    );

    test(
      'a token that fails to load leaves a supplied token with the id it would have generated',
      () async {
        final generated = tokens(
          TokenInputController(initial: [file]),
        ).single.id!;
        final next = 't${int.parse(generated.substring(1)) + 1}';
        final c = TokenInputController(
          initial: [withLabel(file, 'b.ts', id: next)],
        );
        final failed = Future<InputToken?>.error(StateError('offline'));
        c.replacePending(c.length, c.length, file, failed);
        await settle(failed);
        expect(tokens(c).map((t) => t.label), ['b.ts']);
      },
    );

    test(
      'a loading token inserted with an id the value has settles itself, not the other token',
      () async {
        final c = TokenInputController(
          initial: [withLabel(file, 'b.ts', id: 'a')],
        );
        final failed = Future<InputToken?>.error(StateError('offline'));
        c.replacePending(
          c.length,
          c.length,
          withLabel(file, 'a.ts', id: 'a'),
          failed,
        );
        expect(tokens(c), hasLength(2));
        await settle(failed);
        expect(tokens(c).map((t) => t.label), ['b.ts']);
      },
    );

    test(
      "a loading token settles itself when onValueChange replaces the value as it's inserted",
      () async {
        var replaced = false;
        late final TokenInputController c;
        c = TokenInputController(
          onChange: (_) {
            if (replaced) return;
            replaced = true;
            // The Dart counterpart of upstream's setValue from the callback.
            c.syncValue([withLabel(file, 'b.ts', id: 'b')]);
          },
        );
        final failed = Future<InputToken?>.error(StateError('offline'));
        c.replacePending(c.length, c.length, file, failed);
        await settle(failed);
        expect(tokens(c).map((t) => t.label), ['b.ts']);
      },
    );
  });

  group('setValue', () {
    test('writing the value the editor holds leaves the caret where it is', () {
      final c = TokenInputController(initial: const [TokenText('Plan now')]);
      c.select(2, 2);
      expect(c.setValue(c.value), isFalse);
      expect(c.setValue(const [TokenText('Plan now')]), isFalse);
      expect((c.start, c.end), (2, 2));
      expect(c.setValue(const [TokenText('Plan later')]), isTrue);
      expect((c.start, c.end), (10, 10));
    });

    test("writing back an edit the owner canceled keeps the edit's caret", () {
      final c = TokenInputController(
        initial: const [TokenText('Plan now')],
        onChange: (change) {
          if (change.reason == TokenChangeReason.input) change.cancel();
        },
      );
      expect(
        c.replace(
          0,
          c.length,
          const [TokenText('PlXan now')],
          reason: TokenChangeReason.input,
          selection: (3, 3),
        ),
        isFalse,
      );
      expect(c.text, 'Plan now');
      expect(c.setValue(const [TokenText('PlXan now')]), isTrue);
      expect(c.text, 'PlXan now');
      expect((c.start, c.end), (3, 3));
      expect(c.setValue(const [TokenText('Plan later')]), isTrue);
      expect((c.start, c.end), (10, 10));
    });

    // Dart's controller takes typed segments, so upstream's malformed values
    // don't compile there; the untyped agent actions take the same values and
    // refuse them before anything changes.
    for (final (method, value) in <(String, Object?)>[
      (
        'setValue',
        [
          {'type': 'mention', 'value': 'ada'},
        ],
      ),
      ('setValue', [3]),
      ('insert', {'type': 'mention', 'value': 'ada'}),
      ('insert', 3),
      ('insert', null),
    ]) {
      test('$method with $value throws before the value changes', () {
        final seen = <Object?>[];
        final c = TokenInputController(
          initial: const [TokenText('Ask ')],
          onChange: (change) => seen.add(change.value),
        );
        expect(c.agentActions()[method]!([value]), isFalse);
        expect(c.text, 'Ask ');
        expect(seen, isEmpty);
      });
    }
  });

  group('pending tokens', () {
    for (final (name, controlled) in [
      ('the owner empties the value', true),
      ('its token is removed', false),
    ]) {
      test('a loading token inserted after $name settles', () async {
        late final TokenInputController c;
        c = TokenInputController(
          controlledValue: controlled ? const [] : null,
          onChange: (change) {
            if (controlled) c.syncValue(change.value);
          },
        );
        c.insert([file]);
        final (from, to) = (c.start, c.end);
        if (controlled) {
          c.syncValue(const []);
        } else {
          c.removeToken(tokens(c).single.id!);
        }
        expect(from, greaterThan(c.length));
        final loaded = Future<InputToken?>.value(file);
        expect(c.replacePending(from, to, file, loaded), isTrue);
        expect(tokens(c).single.status, 'pending');
        await settle(loaded);
        expect(tokens(c).single.status, isNull);
      });
    }
  });
}
