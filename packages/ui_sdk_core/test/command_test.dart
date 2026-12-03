import 'dart:async';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'item and root receive the same action details and await both callbacks',
    () async {
      final done = Completer<void>();
      final selections = <ActionSelection<CommandReason>>[];
      final actions = <ActionDetails>[];
      final c = CommandController(
        [CommandItem('save', 'Save', onSelect: selections.add)],
        onActionWithDetails: (_, details) {
          actions.add(details);
          return done.future;
        },
      );
      final result = withChangeSource(
        ChangeSource.agent,
        () => c.runAction('save'),
      );
      expect(c.pending('save'), isTrue);
      expect(selections.single.source, ChangeSource.agent);
      expect(actions.single, same(selections.single.details));
      expect(actions.single.input.event, isNull);
      done.complete();
      expect(await result, isTrue);
      await c.runAction('save');
      expect(actions.last.source, ChangeSource.programmatic);
      c.dispose();
    },
  );

  test(
    'controlled search requests its ranked highlight before the owner echoes',
    () {
      final changes = <String>[];
      final rows = [
        const CommandItem('original', 'Original'),
        const CommandItem('blocked', 'Disabled', disabled: true),
        const CommandItem('best', 'Best'),
      ];
      final c = CommandController(
        rows,
        controlledQuery: true,
        controlledValue: true,
        initialValue: 'original',
        filterItem: (row, query) =>
            query == 'q' && row.value != 'original' ? 1 : 0,
        onQueryChange: (event) {
          changes.add(event.value);
          if (event.value == 'veto') event.cancel();
        },
        onValueChange: (event) =>
            changes.add('${event.reason.name}=${event.value}'),
      );
      c.search('q');
      expect(changes, ['q', 'input=best']);
      expect(c.query, '');
      expect(c.active, 'original');
      c.syncQuery('q');
      c.syncValue('best');
      changes.clear();
      c.search('veto');
      expect(changes, ['veto']);
      changes.clear();
      c.search('z', composing: true);
      expect(changes, ['z']);
      c.syncQuery('z', composing: true);
      c.endComposition('z');
      expect(changes, ['z', 'z', 'input=null']);
      c.dispose();
    },
  );

  test(
    'a controlled owner can normalize a query during or after the request',
    () async {
      late CommandController c;
      var immediate = true;
      final values = <String?>[];
      c = CommandController(
        const [CommandItem('one', 'One'), CommandItem('two', 'Two')],
        controlledQuery: true,
        controlledValue: true,
        initialValue: 'one',
        onQueryChange: (_) {
          if (immediate) c.syncQuery('One');
        },
        onValueChange: (event) {
          values.add(event.value);
          c.syncValue(event.value);
        },
      );
      c.search('Two');
      expect(c.query, 'One');
      expect(values, isEmpty);
      immediate = false;
      c.search('Two');
      expect(values, ['two']);
      c.syncQuery('One');
      await Future<void>.delayed(Duration.zero);
      expect(values, ['two', 'one']);
      expect(c.active, 'one');
      c.dispose();
    },
  );

  test(
    'server filtering leaves a controlled highlight to the supplied data',
    () {
      final changes = <String?>[];
      final c = CommandController(
        const [CommandItem('a', 'A'), CommandItem('b', 'B')],
        filter: CommandFilter.none,
        controlledQuery: true,
        controlledValue: true,
        initialValue: 'b',
        onValueChange: (event) => changes.add(event.value),
      );
      c.search('query');
      expect(changes, isEmpty);
      expect(c.active, 'b');
      c.dispose();
    },
  );

  test(
    'controlled command IME edits keep the prior results until committed',
    () {
      late CommandController c;
      final changes = <(String, bool)>[];
      c = CommandController(
        const [CommandItem('old', 'London'), CommandItem('new', '東京')],
        controlledQuery: true,
        onQueryChange: (event) {
          changes.add((event.value, event.composing));
          c.syncQuery(event.value);
        },
      );
      c.search('Lon');
      c.search('東', composing: true);
      expect(c.query, '東');
      expect(c.filterQuery, 'Lon');
      expect(c.active, 'old');
      expect(c.results.single.value, 'old');
      c.endComposition('東');
      c.endComposition('東');
      expect(c.filterQuery, '東');
      expect(c.active, 'new');
      expect(changes, [('Lon', false), ('東', true), ('東', false)]);
    },
  );

  test(
    'editor navigation pages by enabled commands and leaves caret keys alone',
    () {
      final command = CommandController([
        for (var i = 0; i < 15; i++)
          CommandItem('$i', 'Item $i', disabled: i == 2),
      ]);
      command.key('PageDown');
      expect(command.active, '11');
      command.key('PageDown');
      expect(command.active, '14');
      command.key('PageUp');
      expect(command.active, '4');
      command.key('ArrowUp', meta: true);
      expect(command.active, '0');
      command.key('ArrowDown', meta: true);
      expect(command.active, '14');
      expect(command.key('n', control: true), isFalse);
      expect(
        command.key('n', control: true, apple: true, shift: true),
        isFalse,
      );
      command.key('n', control: true, apple: true);
      expect(command.active, '0');
      command.key('p', control: true, apple: true);
      expect(command.active, '14');
      for (final key in ['Home', 'End']) {
        expect(command.key(key), isFalse);
      }
      expect(command.key('ArrowUp', alt: true), isFalse);
      expect(command.active, '14');
    },
  );

  test(
    'custom search ranks groups and standalone commands with stable ties',
    () {
      final inputs = <String>[];
      final command = CommandController(
        const [
          CommandItem('a', 'First'),
          CommandItem('b', 'Second', group: 'Tools'),
          CommandItem('c', 'Third', group: 'Tools'),
          CommandItem('d', 'Fourth'),
          CommandItem('e', 'Fifth'),
        ],
        filterItem: (item, query) {
          inputs.add(query);
          return switch (item.value) {
            'a' || 'c' => 3,
            'b' => true,
            'd' => 4,
            _ => false,
          };
        },
      );
      Iterable<String> ids() => command.results.map((item) => item.value);
      expect(ids(), ['a', 'b', 'c', 'd', 'e']);
      command.search('  ');
      expect(inputs, isEmpty);
      command.search(' É ');
      expect(ids(), ['d', 'a', 'c', 'b']);
      expect(command.resultGroups.map((s) => s.key), [null, null, 'Tools']);
      expect(inputs.toSet(), {' É '});
      expect(command.active, 'd');
      command.move(1);
      expect(command.active, 'a');
      command.move(1);
      expect(command.active, 'c');
    },
  );

  test(
    'literal filters give a keyword match the same weight as a label match',
    () {
      for (final filter in [CommandFilter.contains, CommandFilter.startsWith]) {
        final command = CommandController(const [
          CommandItem('key', 'Make', keywords: ['Build']),
          CommandItem('label', 'Build project'),
        ], filter: filter);
        command.search('bui');
        expect(command.results.map((item) => item.value), ['key', 'label']);
      }
    },
  );

  test(
    'runs resolve visible commands before approval and recheck the key',
    () async {
      const commands = [
        CommandItem('a', 'Résumé'),
        CommandItem('b', 'Other'),
        CommandItem('c', 'Other'),
        CommandItem('Other', 'Exact key'),
        CommandItem('off', 'Disabled', disabled: true),
        CommandItem(
          'page',
          'Page',
          children: [CommandItem('nested', 'Nested')],
        ),
      ];
      final ran = <String>[];
      final command = CommandController(commands, onAction: ran.add);
      final registry = ObservationRegistry();
      command.bindObservation(
        ValueObservationBinding<String?>(),
        registry,
        label: 'Tools',
      );
      Future<AgentStatus> act(String action, List<Object?> args) async =>
          (await registry.act([AgentStep('Tools', action, args)])).status;
      expect(await act('setValue', ['exact KEY']), AgentStatus.completed);
      expect(command.active, 'Other');
      for (final args in [
        <Object?>[],
        [null],
        ['Other'],
        ['resume'],
      ]) {
        final allow = Completer<bool>();
        final expected = args.firstOrNull == 'resume' ? 'a' : 'Other';
        command.highlight('Other');
        final pending = registry.act(
          [AgentStep('Tools', 'run', args)],
          allow: (_, step) {
            expect(step.arguments, [expected]);
            return allow.future;
          },
        );
        command.highlight('b');
        allow.complete(true);
        expect((await pending).status, AgentStatus.completed);
        expect(ran.last, expected);
      }
      for (final input in [
        'OTHER',
        'Disabled',
        'Nested',
        'nested',
        2,
        ['a'],
      ]) {
        expect(await act('run', [input]), AgentStatus.refused);
      }
      for (final change in [
        () => command.search('other'),
        () => command.replaceItems([
          const CommandItem('a', 'Disabled now', disabled: true),
        ]),
        () => command.replaceItems([const CommandItem('replacement', 'a')]),
      ]) {
        command.replaceItems(commands);
        command.search('');
        final allow = Completer<bool>();
        final pending = registry.act([
          AgentStep('Tools', 'run', ['resume']),
        ], allow: (_, _) => allow.future);
        change();
        allow.complete(true);
        expect((await pending).status, AgentStatus.refused);
      }
      expect(ran, ['Other', 'Other', 'Other', 'a']);
    },
  );

  test(
    'agent setPages accepts one page and refuses malformed paths atomically',
    () async {
      final changes = <List<String>>[];
      final command = CommandController(const [
        CommandItem('edit', 'Edit', children: [CommandItem('cut', 'Cut')]),
      ], onPagesChange: (event) => changes.add(event.value));
      final registry = ObservationRegistry();
      command.bindObservation(
        ValueObservationBinding<String?>(),
        registry,
        label: 'Tools',
      );
      Future<AgentStatus> setPages(Object? input) async => (await registry.act([
        AgentStep('Tools', 'setPages', [input]),
      ])).status;
      expect(await setPages('edit'), AgentStatus.completed);
      for (final invalid in [
        true,
        3,
        {'value': 'edit'},
        ['edit', 3],
        ['edit', 'unknown'],
      ]) {
        expect(await setPages(invalid), AgentStatus.refused);
      }
      expect(command.pages, ['edit']);
      expect(changes, [
        ['edit'],
      ]);
      expect(await setPages([]), AgentStatus.completed);
    },
  );

  test(
    'app-owned pagination coalesces requests and retries a failed cursor',
    () async {
      final c = CommandController(const [CommandItem('first', 'First')]);
      final request = Completer<void>();
      var attempts = 0;
      Future<void> more() async {
        attempts++;
        await request.future;
      }

      c.syncOptionStatus(AsyncOptionsStatus.idle, onLoadMore: more);
      c.move(1);
      c.loadMore();
      await Future<void>.delayed(Duration.zero);
      expect(attempts, 1);
      expect(c.active, 'first');
      request.complete();
      await Future<void>.delayed(Duration.zero);
      c.syncOptionStatus(
        AsyncOptionsStatus.error,
        error: StateError('offline'),
        onLoadMore: more,
      );
      expect(c.status, AsyncOptionsStatus.error);
      expect(c.canRetry, true);
      c.retry();
      await Future<void>.delayed(Duration.zero);
      expect(attempts, 2);
      c.dispose();
    },
  );

  test(
    'an async command is announced only after a second and clears when settled',
    () {
      fakeAsync((clock) {
        final done = Completer<void>();
        final c = CommandController(const [
          CommandItem('save', 'Save'),
        ], onAction: (_) => done.future);
        unawaited(c.run('save'));
        expect(c.pending('save'), true);
        clock.elapse(const Duration(milliseconds: 999));
        expect(c.announcePending, false);
        clock.elapse(const Duration(milliseconds: 1));
        expect(c.announcePending, true);
        done.complete();
        clock.flushMicrotasks();
        expect(c.pending('save'), false);
        expect(c.announcePending, false);
        c.dispose();
      });
    },
  );

  test(
    'vetoed acknowledgements leave the command query, active item and pages unchanged',
    () async {
      late final CommandController c;
      var veto = true;
      c = CommandController(
        [
          CommandItem(
            'parent',
            'Parent',
            children: const [CommandItem('child', 'Child')],
            onSelect: (_) => c.syncPages(['parent']),
          ),
          const CommandItem('other', 'Other'),
        ],
        controlledQuery: true,
        controlledValue: true,
        controlledPages: true,
        onQueryChange: (event) {
          c.syncQuery(event.value);
          if (veto) event.cancel();
        },
        onValueChange: (event) {
          c.syncValue(event.value);
          if (veto) event.cancel();
        },
        onPagesChange: (event) {
          c.syncPages(event.value);
          if (veto) event.cancel();
        },
      );
      expect(c.search('ot'), false);
      expect(c.query, '');
      expect(c.highlight('other'), false);
      expect(c.active, 'parent');
      expect(await c.runAction('parent'), false);
      expect(c.pages, isEmpty);
      veto = false;
      expect(c.highlight('other'), true);
      expect(c.search('ot'), true);
      expect(await c.runAction('parent'), true);
      expect(c.query, 'ot');
      expect(c.active, 'other');
      expect(c.pages, ['parent']);
      c.dispose();
    },
  );

  test(
    'controlled command state and dynamic registrations track owner updates',
    () async {
      final registry = SdkShortcutRegistry(), calls = <String>[];
      final c = CommandController(
        const [
          CommandItem('folder', 'Folder', children: [CommandItem('a', 'A')]),
        ],
        controlledQuery: true,
        controlledValue: true,
        controlledPages: true,
        onQueryChange: (e) => calls.add(e.value),
        onPagesChange: (e) => calls.add(e.value.join('/')),
        onAction: calls.add,
      );
      c.search('f');
      expect(c.query, '');
      expect(calls, ['f']);
      c.syncQuery('fol');
      await c.run('folder');
      expect(c.pages, isEmpty);
      expect(calls.last, 'folder');
      c.syncPages(['folder']);
      c.syncQuery('');
      c.syncValue('a');
      expect(c.active, 'a');
      final remove = c.registerShortcuts(registry);
      c.replaceItems(const [
        CommandItem('new', 'New', shortcut: 'alt+n', group: 'Files'),
      ]);
      expect(c.pages, isEmpty);
      expect(
        registry.dispatch(const ShortcutPress('n', alt: true), apple: false),
        true,
      );
      expect(calls.last, 'new');
      remove();
      expect(registry.active, isEmpty);
    },
  );
  test(
    'pages append grouped commands and preserve the current highlight',
    () async {
      final source = AsyncOptions<CommandItem>(
        (q, r) => OptionsPage([
          CommandItem('p${r.page}', 'Page ${r.page}', group: 'Pages'),
        ], hasMore: r.page == 0),
      );
      final c = CommandController(
        [],
        source: source,
        filter: CommandFilter.none,
      );
      await source.reload();
      expect(c.hasMore, true);
      expect(c.active, 'p0');
      c.loadMore();
      await Future<void>.delayed(Duration.zero);
      expect(c.groups['Pages']!.length, 2);
      expect(c.hasMore, false);
      expect(c.active, 'p0');
      c.dispose();
    },
  );
  test(
    'ranking, disabled navigation and back restore the parent query',
    () async {
      final c = CommandController(const [
        CommandItem(
          'repo',
          'Repository',
          keywords: ['git'],
          children: [
            CommandItem('disabled', 'Unavailable', disabled: true),
            CommandItem('push', 'Git push'),
          ],
        ),
        CommandItem('status', 'Git status'),
      ]);
      c.search('git');
      expect(c.results.map((i) => i.value), ['repo', 'status']);
      await c.run('repo');
      expect(c.active, 'push');
      expect(c.query, '');
      c.search('gp');
      expect(c.active, 'push');
      c.key('Escape');
      expect(c.query, '');
      c.key('Backspace');
      expect(c.pages, isEmpty);
      expect(c.query, 'git');
      expect(c.active, 'repo');
    },
  );
  test(
    'pending command waits for item selection and root action together',
    () async {
      final selected = Completer<void>(), executed = Completer<void>();
      final c = CommandController([
        CommandItem('save', 'Save', onSelect: (_) => selected.future),
      ], onAction: (_) => executed.future);
      final run = c.runAction('save');
      expect(c.pending('save'), isTrue);
      executed.complete();
      await Future<void>.delayed(Duration.zero);
      expect(c.pending('save'), isTrue);
      expect(await c.runAction('save'), isFalse);
      selected.complete();
      expect(await run, isTrue);
      expect(c.pending('save'), isFalse);
      c.dispose();
    },
  );

  test(
    'page selection can veto, fail and retry while other commands run',
    () async {
      var selecting = Completer<void>();
      var veto = true;
      final actions = <String>[];
      final c = CommandController([
        CommandItem(
          'page',
          'Tools',
          children: const [CommandItem('nested', 'Nested')],
          onSelect: (change) {
            if (veto) change.cancel();
            return selecting.future;
          },
        ),
        const CommandItem('other', 'Other'),
      ], onAction: actions.add);
      final cancelled = c.runAction('page');
      expect(c.pages, isEmpty);
      expect(c.pending('page'), isTrue);
      expect(await c.runAction('other'), isTrue);
      selecting.completeError(StateError('failed selection'));
      expect(await cancelled, isFalse);
      expect(c.error('page'), isA<StateError>());
      selecting = Completer<void>();
      veto = false;
      final retried = c.runAction('page');
      expect(c.pages, ['page']);
      expect(c.pending('page'), isTrue);
      expect(c.error('page'), isNull);
      selecting.complete();
      expect(await retried, isTrue);
      expect(actions, ['other']);
      c.dispose();
    },
  );

  test(
    'a synchronous root failure releases a still-pending item selection',
    () async {
      final selected = Completer<void>();
      final c = CommandController([
        CommandItem('save', 'Save', onSelect: (_) => selected.future),
      ], onAction: (_) => throw StateError('failed root'));
      expect(await c.runAction('save'), isFalse);
      expect(c.pending('save'), isFalse);
      expect(c.error('save').toString(), contains('failed root'));
      selected.completeError(StateError('late item failure'));
      await Future<void>.delayed(Duration.zero);
      c.dispose();
    },
  );

  test(
    'a pending command rejects reentry and becomes retryable after failure',
    () async {
      final f = Completer<void>();
      int runs = 0;
      final c = CommandController(
        const [CommandItem('run', 'Run')],
        onAction: (_) {
          runs++;
          return f.future;
        },
      );
      final work = c.run();
      await c.run();
      expect(runs, 1);
      expect(c.pending('run'), true);
      f.completeError(StateError('failed'));
      await work;
      expect(c.error('run'), isA<StateError>());
      expect(c.pending('run'), false);
    },
  );
}
