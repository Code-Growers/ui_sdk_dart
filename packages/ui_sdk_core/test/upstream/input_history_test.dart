// Ported from upstream packages/core/test/input-history.test.ts.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A field like upstream's: a value, a selection, and the attributes the
/// history reads, with a history whose writes can be canceled.
final class _Field {
  _Field(this.type, {this.history, this.onValueChange}) {
    input = InputHistory<String>(
      entries: () => history,
      read: () => value,
      write: (next, key) {
        var canceled = false;
        onValueChange?.call(next, 'history-key', () => canceled = true);
        if (canceled) return false;
        value = next;
        return true;
      },
    );
  }

  final String type;
  List<String>? history;
  final void Function(String value, String reason, void Function() cancel)?
  onValueChange;
  late final InputHistory<String> input;
  String value = '';
  int start = 0, end = 0;
  bool readOnly = false, expanded = false, open = false;
  String? inputType;

  void type_(String next) {
    value = next;
    start = end = next.length;
  }

  void select(int a, int b) {
    start = a;
    end = b;
  }

  /// Returns whether the key's default was prevented.
  bool press(
    String key, {
    bool shift = false,
    bool alt = false,
    bool composing = false,
  }) => input.keydown(
    HistoryKey(
      key,
      shift: shift,
      alt: alt,
      composing: composing,
      field: HistoryField(
        type: inputType ?? type,
        value: value,
        selectionStart: start,
        selectionEnd: end,
        readOnly: readOnly,
        expanded: expanded,
        open: open,
        setCaret: (offset) => start = end = offset,
      ),
    ),
  );
}

void main() {
  group('createInputHistory in an input', () {
    test(
      'ArrowUp steps back, ArrowDown forward, and past the newest brings back '
      'the draft',
      () {
        final f = _Field('text', history: ['one', 'two']);
        f.type_('dra');
        expect(f.press('ArrowUp'), isTrue);
        expect(f.value, 'two');
        f.press('ArrowUp');
        expect(f.value, 'one');
        expect(f.press('ArrowUp'), isFalse);
        expect(f.value, 'one');
        f.press('ArrowDown');
        expect(f.value, 'two');
        f.press('ArrowDown');
        expect(f.value, 'dra');
        expect(f.press('ArrowDown'), isFalse);
      },
    );

    test('puts the caret at the end of the recalled value', () {
      final f = _Field('text', history: ['hello']);
      f.press('ArrowUp');
      expect([f.start, f.end], [5, 5]);
    });

    test('keeps edits to a recalled value while browsing', () {
      final f = _Field('text', history: ['one', 'two']);
      f.press('ArrowUp');
      f.type_('two!');
      f.press('ArrowUp');
      f.press('ArrowDown');
      expect(f.value, 'two!');
    });

    test('starts over from the newest when the entries change', () {
      final f = _Field('text', history: ['one']);
      f.press('ArrowUp');
      f.type_('two');
      f.history = ['one', 'two'];
      f.type_('');
      f.press('ArrowUp');
      expect(f.value, 'two');
      f.press('ArrowDown');
      expect(f.value, '');
    });

    test('notices entries added to the same array', () {
      final history = ['one'];
      final f = _Field('text', history: history);
      f.press('ArrowUp');
      history.add('two');
      f.type_('');
      f.press('ArrowUp');
      expect(f.value, 'two');
    });

    test('a canceled change keeps the value and the key', () {
      final calls = <(String, String)>[];
      final f = _Field(
        'text',
        history: ['one'],
        onValueChange: (value, reason, cancel) {
          calls.add((value, reason));
          cancel();
        },
      );
      expect(f.press('ArrowUp'), isFalse);
      expect(f.value, '');
      expect(calls, [('one', 'history-key')]);
    });

    test('leaves the keys alone with a modifier, while read-only, with a popup '
        'open, or on a number or email field', () {
      final f = _Field('text', history: ['one']);
      expect(f.press('ArrowUp', shift: true), isFalse);
      expect(f.press('ArrowUp', alt: true), isFalse);
      expect(f.press('ArrowUp', composing: true), isFalse);
      f.readOnly = true;
      expect(f.press('ArrowUp'), isFalse);
      f.readOnly = false;
      f.expanded = true;
      expect(f.press('ArrowUp'), isFalse);
      f.expanded = false;
      f.inputType = 'number';
      expect(f.press('ArrowUp'), isFalse);
      f.inputType = 'email';
      expect(f.press('ArrowUp'), isFalse);
      expect(f.value, '');
    });

    test('does nothing without entries', () {
      final f = _Field('text');
      expect(f.press('ArrowUp'), isFalse);
    });
  });

  group('createInputHistory in a textarea', () {
    test('reaches the entries only from the first line going up and the last '
        'going down', () {
      final f = _Field('textarea', history: ['one']);
      f.type_('first\nsecond');
      f.select(9, 9);
      expect(f.press('ArrowUp'), isFalse);
      f.select(2, 2);
      expect(f.press('ArrowDown'), isFalse);
      expect(f.press('ArrowUp'), isTrue);
      expect(f.value, 'one');
      f.press('ArrowDown');
      expect(f.value, 'first\nsecond');
    });

    test('leaves the keys alone while text is selected', () {
      final f = _Field('textarea', history: ['one']);
      f.type_('draft');
      f.select(0, 3);
      expect(f.press('ArrowUp'), isFalse);
    });

    test('leaves the keys to a menu open on the textarea, which marks it with '
        'data-open', () {
      final f = _Field('textarea', history: ['one']);
      f.open = true;
      expect(f.press('ArrowUp'), isFalse);
      expect(f.value, '');
      f.open = false;
      expect(f.press('ArrowUp'), isTrue);
      expect(f.value, 'one');
    });

    test('a wrapped line reaches the entries only from its first row', () {
      final f = _Field('textarea', history: ['one']);
      f.type_('a long line');
      f.select(6, 6);
      final input = f.input;
      bool press(bool Function(int, int) sameRow) => input.keydown(
        HistoryKey(
          'ArrowUp',
          field: HistoryField(
            type: 'textarea',
            value: f.value,
            selectionStart: 6,
            sameRow: sameRow,
          ),
        ),
      );
      expect(press((a, b) => false), isFalse);
      expect(press((a, b) => true), isTrue);
    });
  });

  group('createInputHistory with any value', () {
    test('steps through lists of tokens where its own edge says so', () {
      var value = <String>[];
      final history = InputHistory<List<String>>(
        entries: () => [
          ['a', 'b'],
        ],
        read: () => value,
        write: (next, _) {
          value = next;
          return null;
        },
        atEdge: (_, __) => true,
      );
      expect(history.keydown(HistoryKey('ArrowUp')), isTrue);
      expect(value, ['a', 'b']);
      history.reset();
      expect(history.keydown(HistoryKey('ArrowDown')), isFalse);
    });
  });

  group('entries with keys', () {
    test("values made again from the same messages keep their place, and a new "
        "one doesn't move it", () {
      final messages = [
        (id: 'm1', text: 'one'),
        (id: 'm2', text: 'two'),
        (id: 'm3', text: 'three'),
      ];
      var value = (id: 'draft', text: '');
      final written = <String>[];
      final history = InputHistory<({String id, String text})>(
        // Each read makes the values again, as upstream copies them.
        entries: () => [for (final m in messages) (id: m.id, text: m.text)],
        read: () => value,
        write: (next, _) {
          value = next;
          written.add(next.text);
          return null;
        },
        atEdge: (_, __) => true,
        getEntryKey: (m) => m.id,
      );
      history.keydown(HistoryKey('ArrowUp'));
      history.keydown(HistoryKey('ArrowUp'));
      messages.add((id: 'm4', text: 'four'));
      history.keydown(HistoryKey('ArrowUp'));
      expect(written, ['three', 'two', 'one']);
    });
  });
}
