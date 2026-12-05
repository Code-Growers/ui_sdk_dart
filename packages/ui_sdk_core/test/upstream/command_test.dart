import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream command.test.ts cases.
const commands = [
  CommandItem('calendar', 'Calendar', group: 'Suggestions'),
  CommandItem(
    'emoji',
    'Search Emoji',
    keywords: ['smiley'],
    group: 'Suggestions',
  ),
  CommandItem('calculator', 'Calculator', disabled: true, group: 'Suggestions'),
  CommandItem('profile', 'Profile', shortcut: 'mod+p', group: 'Settings'),
  CommandItem(
    'theme',
    'Change theme…',
    group: 'Settings',
    children: [
      CommandItem('light', 'Light', shortcut: 'mod+shift+l'),
      CommandItem('dark', 'Dark'),
    ],
  ),
  CommandItem('settings', 'Settings', shortcut: 'mod+s', group: 'Settings'),
];

List<String> keys(CommandController c) => [
  for (final item in c.results) item.value,
];

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('fuzzy scores', () {
    test(
      'the whole text beats a prefix, which beats a word, a substring and scattered letters',
      () {
        final scores = [
          'Set',
          'Settings',
          'Quick setup',
          'Assets',
          'Show emoji teams',
        ].map((text) => fuzzyScore(text, 'set')).toList();
        expect(scores, [...scores]..sort((a, b) => b.compareTo(a)));
        expect(scores.every((score) => score > 0), isTrue);
      },
    );

    test('letters in order match across words, and word starts count most', () {
      expect(
        fuzzyScore('Git push', 'gp'),
        greaterThan(fuzzyScore('Grep', 'gp')),
      );
      expect(fuzzyScore('git push', 'git ps'), greaterThan(0));
      expect(fuzzyScore('Calendar', 'xyz'), 0);
      expect(fuzzyScore('Calendar', 'rac'), 0);
    });

    test('case and accents are ignored', () {
      expect(fuzzyScore('Éclair', 'ECL'), greaterThan(0.9));
    });
  });

  group('ranking', () {
    test(
      'data ranks best matches first, within groups and among them, without separators',
      () {
        final c = CommandController(commands);
        c.search('se');
        expect(
          [
            for (final group in c.resultGroups)
              '${group.key}: ${[for (final item in group.value) item.value].join(',')}',
          ],
          ['Settings: settings', 'Suggestions: emoji'],
        );
      },
    );

    test('an empty query keeps the source order', () {
      final c = CommandController(commands);
      c.search('se');
      c.search('');
      expect(keys(c), [for (final item in commands) item.value]);
    });

    test('a scoring function ranks, and 0 hides', () {
      final c = CommandController(const [
        CommandItem('a', 'a'),
        CommandItem('bb', 'bb'),
        CommandItem('ccc', 'ccc'),
      ], filterItem: (item, _) => item.label.length - 1);
      c.search('x');
      expect(keys(c), ['ccc', 'bb']);
    });

    // Dart command data has no separator entries; this ports the ordering.
    test('separators stay while scores move no entry', () {
      const items = [
        CommandItem('Apple', 'Apple'),
        CommandItem('Apricot', 'Apricot'),
        CommandItem('Avocado', 'Avocado'),
        CommandItem('Banana', 'Banana'),
      ];
      final startsWithA = CommandController(
        items,
        filterItem: (item, _) => item.label.startsWith('A'),
      )..search('a');
      expect(keys(startsWithA), ['Apple', 'Apricot', 'Avocado']);
      final avocadoFirst = CommandController(
        items,
        filterItem: (item, _) => item.label == 'Avocado' ? 2 : 1,
      )..search('a');
      expect(keys(avocadoFirst), ['Avocado', 'Apple', 'Apricot', 'Banana']);
    });

    test('10,000 items: a fuzzy keystroke stays well under a frame', () {
      final c = CommandController([
        for (var index = 0; index < 10000; index++)
          CommandItem(
            'item-$index',
            'Item $index ${index % 7 == 0 ? 'settings' : 'action'}',
          ),
      ]);
      double slowest() {
        c.search('');
        c.results;
        final times = <double>[];
        for (final next in ['s', 'se', 'set', 'sett', '99']) {
          final watch = Stopwatch()..start();
          c.search(next);
          c.results;
          times.add(watch.elapsedMicroseconds / 1000);
        }
        return times.reduce((a, b) => a > b ? a : b);
      }

      final runs = [slowest(), slowest(), slowest()];
      expect(runs.reduce((a, b) => a < b ? a : b), lessThan(50));
    });
  });

  group('command data', () {
    test('pages are the items of the command with that value', () {
      final c = CommandController(commands);
      expect(keys(c), [for (final item in commands) item.value]);
      expect(c.setPages(['theme']), isTrue);
      expect(c.results, hasLength(2));
      expect(c.setPages(['missing']), isFalse);
      expect(c.pages, ['theme']);
    });

    test('commands and shortcuts are found on every page', () async {
      final ran = <String>[];
      final c = CommandController(commands, onAction: ran.add);
      expect(await c.runAction('dark'), isTrue);
      expect(ran, ['dark']);
      final registry = SdkShortcutRegistry();
      c.registerShortcuts(registry);
      expect(
        [for (final binding in registry.active) binding.description],
        ['Profile', 'Light', 'Settings'],
      );
    });
  });

  group('command headless', () {
    test(
      'the first command is highlighted at first, without reporting a change',
      () {
        final changes = <String?>[];
        final c = CommandController(
          commands,
          onValueChange: (change) => changes.add(change.value),
        );
        expect(c.active, 'calendar');
        expect(changes, isEmpty);
      },
    );

    test('typing ranks the commands and highlights the best match', () {
      final changes = <(String?, CommandReason)>[];
      final c = CommandController(
        commands,
        onValueChange: (change) => changes.add((change.value, change.reason)),
      );
      c.search('se');
      expect(keys(c), ['settings', 'emoji']);
      expect(c.active, 'settings');
      expect(changes.last, ('settings', CommandReason.input));
    });

    test('arrow keys skip disabled commands and wrap', () {
      final c = CommandController(commands);
      c.key('ArrowDown');
      expect(c.active, 'emoji');
      c.key('ArrowDown');
      expect(c.active, 'profile');
      c.key('ArrowUp');
      c.key('ArrowUp');
      c.key('ArrowUp');
      expect(c.active, 'settings');
    });

    test(
      'Enter runs the highlighted command, and a Promise marks it pending',
      () async {
        final finish = Completer<void>();
        final ran = <String>[];
        final c = CommandController(
          commands,
          onAction: (value) {
            ran.add(value);
            return finish.future;
          },
        );
        expect(c.key('Enter'), isTrue);
        expect(ran, ['calendar']);
        expect(c.pending('calendar'), isTrue);
        unawaited(c.run('calendar'));
        expect(ran, hasLength(1));
        finish.complete();
        await settle();
        expect(c.pending('calendar'), isFalse);
      },
    );

    test(
      "a controller's run() hands onSelect a real select Event, whose preventDefault() skips onAction",
      () async {
        final ran = <String>[];
        ActionSelection<CommandReason>? received;
        final c = CommandController([
          CommandItem(
            'profile',
            'Profile',
            onSelect: (selection) {
              received = selection;
              selection.cancel();
            },
          ),
        ], onAction: ran.add);
        await c.run('profile');
        expect(received!.value, 'profile');
        expect(received!.reason, CommandReason.run);
        expect(received!.cancelled, isTrue);
        expect(received!.details.input.event, isNull);
        expect(ran, isEmpty);
      },
    );

    test(
      "a rejected action keeps its reason as the command's error until it runs again",
      () async {
        var fail = true;
        final c = CommandController(
          commands,
          onAction: (_) => fail ? Future<void>.error('offline') : null,
        );
        await c.run('profile');
        expect(c.error('profile'), 'offline');
        fail = false;
        await c.run('profile');
        expect(c.error('profile'), isNull);
      },
    );

    test(
      'a command that fails while another runs leaves the other pending',
      () async {
        final failure = Completer<void>();
        final c = CommandController(
          commands,
          onAction: (value) =>
              value == 'profile' ? failure.future : Completer<void>().future,
        );
        unawaited(c.run('profile'));
        unawaited(c.run('settings'));
        failure.completeError('offline');
        await settle();
        expect(c.pending('settings'), isTrue);
        expect(c.pending('profile'), isFalse);
        expect(c.error('profile'), 'offline');
      },
    );

    test('a pending command waits while another command runs', () async {
      final finishes = <Completer<void>>[];
      var calls = 0;
      final c = CommandController(
        commands,
        onAction: (_) {
          calls++;
          return (finishes..add(Completer<void>())).last.future;
        },
      );
      unawaited(c.run('profile'));
      unawaited(c.run('settings'));
      unawaited(c.run('profile'));
      expect(calls, 2);
      expect(c.pending('profile'), isTrue);
      expect(c.pending('settings'), isTrue);
      finishes[0].complete();
      await settle();
      expect(c.pending('profile'), isFalse);
      expect(c.pending('settings'), isTrue);
      unawaited(c.run('profile'));
      expect(calls, 3);
    });

    test(
      'a command with items opens its page, and Backspace in the empty field goes back with the text',
      () async {
        final pageChanges = <(String, CommandReason)>[];
        final c = CommandController(
          commands,
          onPagesChange: (change) =>
              pageChanges.add((change.value.join('/'), change.reason)),
        );
        c.search('them');
        await c.run('theme');
        expect(c.pages, ['theme']);
        expect(c.query, '');
        expect(keys(c), ['light', 'dark']);
        expect(c.active, 'light');
        expect(c.key('Backspace'), isTrue);
        expect(pageChanges.last, ('', CommandReason.back));
        expect(c.query, 'them');
      },
    );

    test(
      'Escape clears the text, then goes back a page, then leaves the key alone',
      () {
        final c = CommandController(commands, initialPages: ['theme']);
        c.search('da');
        expect(c.key('Escape'), isTrue);
        expect(c.query, '');
        c.key('Escape');
        expect(c.pages, isEmpty);
        expect(c.key('Escape'), isFalse);
      },
    );

    test('results that keep the highlighted command keep the highlight', () {
      final c = CommandController(const [
        CommandItem('Alpha', 'Alpha'),
        CommandItem('Beta', 'Beta'),
      ]);
      c.highlight('Beta');
      c.replaceItems(const [
        CommandItem('Gamma', 'Gamma'),
        CommandItem('Beta', 'Beta'),
      ]);
      expect(c.active, 'Beta');
      c.replaceItems(const [CommandItem('Gamma', 'Gamma')]);
      expect(c.active, 'Gamma');
    });

    test(
      'without autoHighlight, nothing is highlighted until the keys move',
      () {
        final c = CommandController(commands, autoHighlight: false);
        expect(c.active, isNull);
        c.search('cal');
        expect(c.active, isNull);
        c.key('ArrowDown');
        expect(c.active, 'calendar');
      },
    );

    test('a controlled value moves the highlight only when it comes back', () {
      final changes = <String?>[];
      final c = CommandController(
        commands,
        controlledValue: true,
        initialValue: 'profile',
        onValueChange: (change) => changes.add(change.value),
      );
      c.key('ArrowDown');
      expect(changes.last, 'theme');
      expect(c.active, 'profile');
      c.syncValue('theme');
      expect(c.active, 'theme');
    });

    test(
      'with the text and the value both controlled, typing asks for the best match with the text, once',
      () {
        final queries = <String>[];
        final changes = <(String?, CommandReason)>[];
        final c = CommandController(
          commands,
          controlledQuery: true,
          controlledValue: true,
          initialValue: 'calendar',
          onQueryChange: (change) => queries.add(change.value),
          onValueChange: (change) => changes.add((change.value, change.reason)),
        );
        c.search('se');
        expect(queries.last, 'se');
        expect(changes.last, ('settings', CommandReason.input));
        expect(c.query, '');
        expect(c.active, 'calendar');
        c.syncQuery('se');
        c.syncValue('settings');
        expect(changes, hasLength(1));
        expect(keys(c), ['settings', 'emoji']);
        expect(c.active, 'settings');
      },
    );

    test(
      'an app that takes the value but keeps its text is asked for the highlight its text has',
      () async {
        final changes = <String?>[];
        final c = CommandController(
          commands,
          controlledQuery: true,
          controlledValue: true,
          initialValue: 'calendar',
          onValueChange: (change) => changes.add(change.value),
        );
        c.search('se');
        expect(changes.last, 'settings');
        // The primitive re-syncs the owner's unchanged text with the value.
        c.syncQuery('');
        c.syncValue('settings');
        await settle();
        expect(changes.last, 'calendar');
      },
    );
    test(
      'with filter off, the highlight waits for the items the app sends for the text',
      () {
        final changes = <String?>[];
        final c = CommandController(
          commands,
          filter: CommandFilter.none,
          controlledQuery: true,
          controlledValue: true,
          initialValue: 'profile',
          onQueryChange: (_) {},
          onValueChange: (change) => changes.add(change.value),
        );
        c.search('se');
        expect(changes, isEmpty);
      },
    );
    test(
      'two items with one value warn in development, naming the component and the value',
      () {
        final printed = <String>[];
        runZoned(
          () {
            final c = CommandController(const [
              CommandItem('https://example.com/docs', 'Docs'),
            ]);
            // The same list again is the same items.
            c.replaceItems(c.items);
            expect(printed, isEmpty);
            c.replaceItems(const [
              CommandItem('https://example.com/docs', 'Docs'),
              CommandItem('https://example.com/docs', 'Docs again'),
            ]);
          },
          zoneSpecification: ZoneSpecification(
            print: (_, _, _, line) => printed.add(line),
          ),
        );
        expect(printed, [
          contains(
            'command: Two items have the value "https://example.com/docs"',
          ),
        ]);
      },
    );
  });
}
