import 'dart:async';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'tree action details survive asynchronous work and share pending state',
    () async {
      final work = Completer<void>();
      final actions = <ActionDetails>[];
      final tree = TreeController(
        [TreeItem('a', 'Row')],
        onActionWithDetails: (_, details) async {
          await work.future;
          actions.add(details);
        },
      );
      final event = Object();
      withChangeSource(
        ChangeSource.agent,
        () => tree.press('a', input: ActionInput(event: event)),
      );
      expect(tree.pending('a'), isTrue);
      tree.press('a');
      work.complete();
      await Future<void>.delayed(Duration.zero);
      expect(actions.single.source, ChangeSource.agent);
      expect(actions.single.input.event, same(event));
      expect(tree.pending('a'), isFalse);
      tree.dispose();
    },
  );

  test(
    'observed expansion waits for children and respects cancellation',
    () async {
      final results = <Completer<List<TreeItem>>>[];
      final tree = TreeController(
        [TreeItem('remote', 'Remote files', children: [])],
        loadChildren: (_, _) {
          final next = Completer<List<TreeItem>>();
          results.add(next);
          return next.future;
        },
      );
      final actions = tree.observationActions();
      final expand = actions['expand']!;
      final collapse = actions['collapse']!;
      final first = expand(['Remote files']);
      expect(tree.loading('remote'), isTrue);
      expect(tree.expanded, isEmpty);
      expect(await collapse(['remote']), isTrue);
      expect(await first, isFalse);
      results.first.complete([TreeItem('old', 'Stale')]);

      final retry = expand(['remote']);
      results.last.completeError(StateError('offline'));
      expect(await retry, isFalse);
      final success = expand(['Remote files']);
      results.last.complete([TreeItem('new', 'Loaded')]);
      expect(await success, isTrue);
      expect(tree.expanded, ['remote']);
      expect(tree.visible, ['remote', 'new']);
      expect(await expand(['new']), isFalse);
      expect(await expand(['remote']), isTrue);
      expect(results, hasLength(3));
    },
  );

  test(
    'tree announcements track pending requests and skip cancelled or synchronous loads',
    () async {
      final results = <Completer<List<TreeItem>>>[];
      final tree = TreeController(
        [
          TreeItem('sync', 'Local', children: []),
          TreeItem('async', 'Remote', children: []),
        ],
        loadChildren: (value, _) {
          if (value == 'sync') return [TreeItem('local', 'Local child')];
          final pending = Completer<List<TreeItem>>();
          results.add(pending);
          return pending.future;
        },
      );
      final messages = <String>[];
      void collect(TreeAnnouncement event) =>
          messages.add('${event.value}: ${event.defaultText}');
      tree.addAnnouncementListener(collect);
      tree.expand('sync');
      await Future<void>.delayed(Duration.zero);
      expect(messages, isEmpty);
      tree.expand('async');
      tree.collapse('async');
      tree.expand('async');
      results.first.completeError(StateError('cancelled'));
      await Future<void>.delayed(Duration.zero);
      expect(messages, ['async: Loading', 'async: Loading']);
      results.last.completeError(StateError('offline'));
      await Future<void>.delayed(Duration.zero);
      expect(messages.last, "async: Couldn't load Remote.");
      tree.expand('async');
      results.last.complete([]);
      await Future<void>.delayed(Duration.zero);
      expect(messages.last, 'async: Loading');
      tree.collapse('async');
      expect(messages.last, 'async: Collapsed');
      tree.removeAnnouncementListener(collect);
      tree.expand('async');
      expect(messages.last, 'async: Collapsed');
    },
  );

  test(
    'bulk expansion follows new branches until collapseAll and leaves lazy rows unloaded',
    () {
      final requests = <List<String>>[];
      final initial = treeFromPaths(['a/one', 'empty/']);
      final tree = TreeController(
        initial,
        onExpand: (event) => requests.add(event.value),
        loadChildren: (_, _) => fail('Bulk expansion triggered a load'),
      );
      expect(tree.expandAll(), true);
      expect(tree.expanded, ['a']);
      final more = [
        ...initial,
        ...treeFromPaths(['b/nested/two']),
      ];
      tree.replaceItems(more);
      expect(requests, [
        ['a'],
        ['a', 'b', 'b/nested'],
      ]);
      expect(tree.collapseAll(), true);
      tree.replaceItems([
        ...more,
        ...treeFromPaths(['c/three']),
      ]);
      expect(tree.expanded, isEmpty);
      expect(tree.expand('b'), true);
      expect(tree.expand('b'), false);
      expect(tree.collapse('b'), true);
      expect(tree.expand('a/one'), false);
    },
  );

  test(
    'observed bulk expansion follows enabled loaded branches until collapse',
    () async {
      final initial = [
        ...treeFromPaths(['a/one', 'lazy/']),
        TreeItem(
          'disabled',
          'Disabled',
          disabled: true,
          children: [TreeItem('x', 'X')],
        ),
      ];
      final tree = TreeController(
        initial,
        loadChildren: (_, _) => fail('Bulk action fetched children'),
      );
      final actions = tree.observationActions();
      expect(await actions['expandAll']!([]), isTrue);
      expect(tree.expanded, ['a']);
      final more = [
        ...initial,
        ...treeFromPaths(['b/nested/two']),
        TreeItem(
          'other',
          'Other disabled',
          disabled: true,
          children: [TreeItem('y', 'Y')],
        ),
      ];
      tree.replaceItems(more);
      expect(tree.expanded, ['a', 'b', 'b/nested']);
      tree.syncExpanded([...tree.expanded, 'disabled']);
      expect(await actions['collapseAll']!([]), isTrue);
      expect(tree.expanded, ['disabled']);
      tree.replaceItems([
        ...more,
        ...treeFromPaths(['c/three']),
      ]);
      expect(tree.expanded, ['disabled']);
    },
  );

  test('vetoing bulk expansion does not enroll future branches', () {
    final roots = treeFromPaths(['a/one']);
    var veto = true;
    final tree = TreeController(
      roots,
      onExpand: (event) {
        if (veto) event.cancel();
      },
    );
    expect(tree.expandAll(), false);
    veto = false;
    tree.replaceItems([
      ...roots,
      ...treeFromPaths(['b/two']),
    ]);
    expect(tree.expanded, isEmpty);
  });

  test('sibling expansion skips disabled and unloaded branches', () {
    final tree = TreeController([
      TreeItem('a', 'A', children: [TreeItem('a1', 'A1')]),
      TreeItem('b', 'B', children: [TreeItem('b1', 'B1')]),
      TreeItem('lazy', 'Lazy', children: []),
      TreeItem(
        'disabled',
        'Disabled',
        children: [TreeItem('d', 'D')],
        disabled: true,
      ),
    ], loadChildren: (_, _) => fail('Sibling expansion started a load'));
    expect(tree.key('*'), true);
    expect(tree.expanded, ['a', 'b']);
    tree.focus('disabled');
    expect(tree.key('ArrowRight'), false);
  });

  test('unhandled shortcuts leave selection and actions alone', () {
    final calls = <String>[];
    final tree = TreeController(
      [TreeItem('a', 'A')],
      mode: TreeMode.multiple,
      onAction: calls.add,
    );
    expect(tree.key('Enter', modifier: true), false);
    expect(tree.key('a', modifier: true, shift: true), false);
    expect(calls, isEmpty);
    expect(tree.selected, isEmpty);
    expect(
      TreeController([TreeItem('a', 'A')], mode: TreeMode.none).key(' '),
      false,
    );
  });
  test('queued child navigation waits for controlled expansion', () async {
    final children = Completer<Iterable<TreeItem>>();
    final c = TreeController(
      [TreeItem('remote', 'Remote', children: [])],
      automatic: true,
      controlledExpansion: true,
      loadChildren: (_, _) => children.future,
    );
    c.key('ArrowRight');
    c.key('ArrowRight');
    children.complete([TreeItem('child', 'Child')]);
    await Future<void>.delayed(Duration.zero);
    expect(c.active, 'remote');
    expect(c.selected, isEmpty);
    c.syncExpanded(['remote']);
    expect(c.active, 'child');
    expect(c.selected, ['child']);
  });
  test('cancelling a load drops its queued child navigation', () async {
    var pending = Completer<Iterable<TreeItem>>();
    final requests = <TreeLoadRequest>[];
    final c = TreeController(
      [TreeItem('remote', 'Remote', children: [])],
      automatic: true,
      controlledExpansion: true,
      loadChildren: (_, request) {
        requests.add(request);
        return pending.future;
      },
    );
    c.key('ArrowRight');
    c.key('ArrowRight');
    expect(requests, hasLength(1));
    expect(requests.single.cancelled, false);
    c.toggleBranch('remote');
    expect(requests.single.cancelled, true);
    pending.complete([TreeItem('stale', 'Stale')]);
    pending = Completer<Iterable<TreeItem>>();
    c.key('ArrowRight');
    pending.complete([TreeItem('child', 'Child')]);
    await Future<void>.delayed(Duration.zero);
    c.syncExpanded(['remote']);
    expect(c.active, 'remote');
    expect(c.selected, isEmpty);
    c.key('ArrowRight');
    expect(c.active, 'child');
    expect(c.selected, ['child']);
  });
  test(
    'recursive expansion opens known loaded branches together and leaves lazy descendants for later',
    () async {
      final pending = Completer<Iterable<TreeItem>>();
      final loaded = <String>[];
      final requests = <List<String>>[];
      final c = TreeController(
        [TreeItem('root', 'Root', children: [])],
        loadChildren: (key, _) {
          loaded.add(key);
          return pending.future;
        },
        onExpand: (event) => requests.add(event.value),
      );
      c.toggleBranch('root', recursive: true);
      expect(c.loading('root'), true);
      expect(requests, isEmpty);
      pending.complete([
        TreeItem('folder', 'Folder', children: [TreeItem('file', 'File')]),
        TreeItem('lazy', 'Lazy', children: []),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(loaded, ['root']);
      expect(requests, [
        ['root', 'folder'],
      ]);
      expect(c.expanded, ['root', 'folder']);
    },
  );

  test(
    'path branches precede files, load cancellation discards stale children and failure retries',
    () async {
      final roots = treeFromPaths(['readme', 'src/a', 'src/a', 'docs/']);
      expect(roots.map((n) => n.value), ['src', 'docs', 'readme']);
      final answers = <Completer<List<TreeItem>>>[],
          requests = <TreeLoadRequest>[];
      final c = TreeController(
        roots,
        loadChildren: (key, request) {
          requests.add(request);
          answers.add(Completer());
          return answers.last.future;
        },
      );
      c.toggleBranch('docs');
      c.toggleBranch('docs');
      expect(requests.first.cancelled, true);
      c.toggleBranch('docs');
      answers.first.complete([TreeItem('old', 'Old')]);
      answers.last.completeError(StateError('offline'));
      await Future<void>.delayed(Duration.zero);
      expect(c.loadError('docs'), isA<StateError>());
      c.toggleBranch('docs');
      answers.last.complete([TreeItem('new', 'New')]);
      await Future<void>.delayed(Duration.zero);
      expect(c.visible, contains('new'));
      expect(c.visible, isNot(contains('old')));
      c.dispose();
    },
  );
  test('item actions announce after a second and ignore duplicate presses', () {
    fakeAsync((time) {
      final done = Completer<void>();
      var calls = 0;
      final c = TreeController(
        [TreeItem('a', 'A')],
        onAction: (_) {
          calls++;
          return done.future;
        },
      );
      c.press('a');
      c.press('a');
      expect(calls, 1);
      expect(c.pending('a'), true);
      expect(c.announcement, '');
      time.elapse(const Duration(seconds: 1));
      expect(c.announcement, 'Loading');
      done.complete();
      time.flushMicrotasks();
      expect(c.announcement, '');
      expect(c.pending('a'), false);
      c.dispose();
    });
  });
}
