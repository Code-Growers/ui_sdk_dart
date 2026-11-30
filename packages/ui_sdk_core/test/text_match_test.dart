import 'package:intl/intl.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'locale-specific search keeps Nordic letters distinct and respects Turkish case',
    () {
      expect(foldText('Łódź', locale: 'en'), 'lodz');
      expect(foldText('ÅÄÖ', locale: 'sv-SE'), 'åäö');
      expect(foldText('İI', locale: 'tr-TR'), 'iı');
      expect(
        Intl.withLocale(
          'sv_SE',
          () => matchRanges('Räka', 'ra', TextMatchMode.startsWith),
        ),
        isEmpty,
      );
      expect(
        Intl.withLocale(
          'en_US',
          () => matchRanges('Räka', 'ra', TextMatchMode.startsWith),
        ),
        [(start: 0, end: 2)],
      );
      expect(foldText('𐐀Å', locale: 'sv').length, '𐐀Å'.length);
    },
  );
  test('folded UTF-16 offsets highlight complete original characters', () {
    const text = '⚡ Žluťoučký 🚀 start';
    final parts = matchSegments(
      text,
      matchRanges(text, 'zl 🚀', TextMatchMode.fuzzy),
    );
    expect(parts.where((p) => p.match).map((p) => p.text), ['Žl', '🚀']);
    expect(parts.map((p) => p.text).join(), text);
    expect(matchRanges('  Žlutá', 'zlu', TextMatchMode.startsWith), [
      (start: 2, end: 5),
    ]);
    expect(fuzzyScore('Příkaz', 'prikaz'), 1);
    expect(matchRanges('ax x', 'x', TextMatchMode.fuzzy), [(start: 3, end: 4)]);
  });
}
