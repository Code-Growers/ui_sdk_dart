import 'package:intl/intl.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream match.test.ts cases. Upstream's
/// `setMatchLocale` corresponds to scoping with `Intl.withLocale`.
void main() {
  bool textMatches(String text, String query, {bool startsWith = false}) =>
      itemMatchesNeedle(
        text,
        const [],
        foldText(query.trim()),
        startsWith: startsWith,
      );

  group('folding', () {
    test(
      "keeps the text's length, so a match in it is a range of the text",
      () {
        for (final text in [
          'Łódź',
          'Crème brûlée',
          'İstanbul',
          'Smørrebrød',
          'Ångström',
          'naïve 🍐 pear',
        ]) {
          expect(foldText(text, locale: 'en').length, text.length);
        }
      },
    );

    test(
      "folds case and accents the way the collator does, letters NFD can't take apart included",
      () {
        expect(foldText('Łódź', locale: 'en'), 'lodz');
        expect(foldText('Smørrebrød', locale: 'en'), 'smorrebrod');
        expect(foldText('Crème Brûlée', locale: 'en'), 'creme brulee');
        expect(foldText('İstanbul', locale: 'en'), 'istanbul');
      },
    );

    test('keeps letters apart where the language does: Swedish ä is not a', () {
      expect(foldText('Älmhult', locale: 'sv'), 'älmhult');
      expect(foldText('Älmhult', locale: 'en'), 'almhult');
    });

    test('lowercases the Turkish way in Turkish', () {
      expect(foldText('ISPARTA', locale: 'tr'), 'ısparta');
      expect(foldText('ISPARTA', locale: 'en'), 'isparta');
    });

    test("filtering follows the user's language", () {
      Intl.withLocale('en', () {
        expect(textMatches('Älmhult', 'alm', startsWith: true), isTrue);
        expect(textMatches('Łódź', 'lodz'), isTrue);
      });
      Intl.withLocale('sv', () {
        expect(textMatches('Älmhult', 'alm', startsWith: true), isFalse);
        expect(textMatches('Älmhult', 'älm', startsWith: true), isTrue);
      });
    });
  });

  group('match ranges', () {
    test('contains marks where the text appears, in the original text', () {
      final ranges = matchRanges(
        'Crème brûlée',
        'brule',
        TextMatchMode.contains,
      );
      expect(ranges, [(start: 6, end: 11)]);
      expect(matchSegments('Crème brûlée', ranges), [
        (text: 'Crème ', match: false),
        (text: 'brûlé', match: true),
        (text: 'e', match: false),
      ]);
    });

    test("startsWith marks the start, past a label's leading space", () {
      expect(matchRanges('Apple', 'ap', TextMatchMode.startsWith), [
        (start: 0, end: 2),
      ]);
      expect(matchRanges('\n  Apple', 'ap', TextMatchMode.startsWith), [
        (start: 3, end: 5),
      ]);
      expect(matchRanges('Pineapple', 'ap', TextMatchMode.startsWith), []);
    });

    test(
      'fuzzy prefers a word start, then marks each letter, joining neighbours',
      () {
        expect(matchRanges('Git push', 'pu', TextMatchMode.fuzzy), [
          (start: 4, end: 6),
        ]);
        expect(matchRanges('Git push', 'gp', TextMatchMode.fuzzy), [
          (start: 0, end: 1),
          (start: 4, end: 5),
        ]);
        expect(matchRanges('Git push', 'gits', TextMatchMode.fuzzy), [
          (start: 0, end: 3),
          (start: 6, end: 7),
        ]);
        expect(matchRanges('Calendar', 'xyz', TextMatchMode.fuzzy), []);
      },
    );

    test('no query and no match leave the text whole', () {
      expect(matchRanges('Apple', '  ', TextMatchMode.contains), []);
      expect(matchSegments('Apple', []), [(text: 'Apple', match: false)]);
    });

    test('the fuzzy scorer and its ranges agree', () {
      for (final (text, query) in [
        ('Git push', 'gp'),
        ('Settings', 'set'),
        ('Łódź', 'lodz'),
      ]) {
        expect(
          fuzzyScore(text, query) > 0,
          matchRanges(text, query, TextMatchMode.fuzzy).isNotEmpty,
        );
      }
    });
  });

  group('announcements', () {
    test('say counts, nothing found, loading and removals', () {
      expect(
        describeListResults((count: 3, query: 'a', loading: false)),
        '3 results',
      );
      expect(
        describeListResults((count: 1, query: 'a', loading: false)),
        '1 result',
      );
      expect(
        describeListResults((count: 0, query: 'a', loading: false)),
        'No results',
      );
      expect(
        describeListResults((count: 0, query: 'a', loading: true)),
        'Loading',
      );
      // "Pear removed" is the renderers' default chip removal message; see
      // the Combobox removal announcement tests in ui_sdk_jaspr and
      // ui_sdk_flutter.
    });
  });

  group('10,000 items', () {
    const words = [
      'Café',
      'Crème',
      'Zürich',
      'São Paulo',
      'Łódź',
      'Smørrebrød',
      'Ångström',
      'Málaga',
    ];
    final many = [
      for (var index = 0; index < 10000; index++)
        SelectOption('item-$index', '${words[index % words.length]} $index'),
    ];

    test('filtering and marking every match stay well under a frame', () {
      Intl.withLocale('en', () {
        List<SelectOption> filter(String query) {
          // Choosing the highlight filters once more, and has its own test.
          final c = ComboboxController(many, autoHighlight: false)..edit(query);
          return c.visible;
        }

        filter('x');
        var kept = <SelectOption>[];
        var marked = <List<MatchRange>>[];
        final times = <int>[];
        for (var run = 0; run < 5; run++) {
          final watch = Stopwatch()..start();
          kept = filter('lodz');
          marked = [
            for (final item in kept)
              matchRanges(item.label, 'lodz', TextMatchMode.contains),
          ];
          times.add(watch.elapsedMicroseconds);
        }
        expect(kept, hasLength(1250));
        expect(marked.every((ranges) => ranges.length == 1), isTrue);
        expect(times.reduce((a, b) => a < b ? a : b), lessThan(16000));
      });
    });
  });
}
