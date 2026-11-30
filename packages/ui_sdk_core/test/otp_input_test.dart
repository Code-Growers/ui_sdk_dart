import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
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
