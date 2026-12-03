import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'native updates normalize partial codes once and preserve valid custom characters',
    () {
      final requests = <String>[];
      final c = OtpController(
        onChange: (event) {
          requests.add(event.value);
          if (event.value == '45') event.cancel();
        },
      );
      expect(c.edit('１２—٣', 4), true);
      expect(c.value, '123');
      expect(c.selection, (start: 3, end: 3));
      expect(c.edit('４５', 2), false);
      expect(c.edit('１２３４５６７', 7), false);
      expect(c.edit('code 42', 7), false);
      expect(c.value, '123');
      expect(requests, ['123', '45']);
      final custom = OtpController(customPattern: RegExp('[０-９]'));
      expect(custom.edit('１２', 2), true);
      expect(custom.value, '１２');
    },
  );

  test(
    'rapid accepted edits retain their caret through an asynchronous owner echo',
    () async {
      late final OtpController c;
      c = OtpController(
        initial: '12345',
        controlled: true,
        onChange: (change) =>
            scheduleMicrotask(() => c.syncValue(change.value)),
      );
      c.pressSlot(1);
      expect(c.insert('8'), true);
      expect(c.value, '12345');
      expect(c.editingValue, '18345');
      expect(c.editingSelection, (start: 2, end: 3));
      expect(c.insert('9'), true);
      expect(c.editingValue, '18945');
      await Future<void>.delayed(Duration.zero);
      expect(c.value, '18945');
      expect(c.selection, (start: 3, end: 4));
    },
  );

  test('group boundaries preserve contiguous logical slot indexes', () {
    final c = OtpController();
    expect(c.slotGroups([]), [(start: 0, end: 6)]);
    expect(c.slotGroups([4, 2, 2, 0, 9, -1]), [
      (start: 0, end: 2),
      (start: 2, end: 4),
      (start: 4, end: 6),
    ]);
  });

  test(
    'a controlled owner echo waits for the OTP change and completion callbacks',
    () {
      final changes = <String>[], commits = <String>[];
      late final OtpController c;
      c = OtpController(
        initial: '12',
        length: 4,
        controlled: true,
        onChange: (event) {
          c.syncValue(event.value);
          if (event.value == '9999') event.cancel();
        },
        onCommit: (value, reason) {
          expect(c.value, value);
          commits.add(value);
        },
      );
      c.addListener(() => changes.add(c.value));
      c.pressSlot(0);
      final selection = c.selection;
      changes.clear();
      expect(c.insert('9999'), false);
      expect(c.value, '12');
      expect(c.selection, selection);
      expect(changes, isEmpty);
      expect(commits, isEmpty);
      expect(c.insert('1234'), true);
      expect(c.value, '1234');
      expect(commits, ['1234']);
      expect(c.reset(), true);
      expect(c.value, '12');
      expect(commits, ['1234']);
    },
  );

  test(
    'compatibility paste handles circled digits, superscripts and ligatures',
    () {
      expect(OtpController(length: 4).normalizeInsertion('① ²—３٤'), '1234');
      expect(
        OtpController(pattern: OtpPattern.letters).normalizeInsertion('ﬃ'),
        'ffi',
      );
    },
  );
  test(
    'paste replaces the selected slot or the entire code and commits once',
    () {
      final commits = <String>[];
      final c = OtpController(
        length: 4,
        initial: '12',
        onCommit: (value, reason) => commits.add(value),
      );
      c.didFocus(true);
      expect(c.slots[2].caret, isTrue);
      c.key('Home');
      c.insert('３');
      expect(c.value, '32');
      expect(c.insert('code 12'), isFalse);
      expect(c.value, '32');
      c.insert('٤٨-２１');
      expect(c.value, '4821');
      expect(commits, ['4821']);
      expect(c.slots.last.active, isTrue);
      c.key('ArrowRight', rtl: true);
      expect(c.selection, (start: 2, end: 3));
      c.reset();
      expect(c.value, '12');
      expect(commits, ['4821']);
    },
  );
  test('controlled code and canceled updates keep owner value', () {
    final c = OtpController(
      controlled: true,
      length: 2,
      onChange: (v) {
        if (v.value == '99') v.cancel();
      },
    );
    expect(c.edit('12', 2), isTrue);
    expect(c.value, isEmpty);
    c.syncValue('12');
    expect(c.complete, isTrue);
    expect(c.edit('99', 2), isFalse);
    expect(c.value, '12');
  });
}
