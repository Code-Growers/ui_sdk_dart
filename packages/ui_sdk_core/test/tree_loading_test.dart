import 'dart:async';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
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
