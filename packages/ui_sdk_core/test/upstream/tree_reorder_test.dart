import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream tree-reorder.test.ts cases. Upstream drives
/// `createTreeReorder` with key events on rendered rows; Dart drives
/// [TreeReorderController.handleKey]. Upstream reports a parent's index and a
/// position, Dart [treePlaceOf] the parent key and a zero-based index.
List<TreeReorderRow> rows(String text) => [
  for (final line in text.trim().split('\n'))
    (key: line.trim(), depth: (line.length - line.trimLeft().length) ~/ 2),
];

String outlineOf(List<TreeReorderRow> list) =>
    list.map((r) => '${'  ' * r.depth}${r.key}').join('\n');

final notes = rows('''
inbox
projects
  site
    copy
  app
archive
''');

void main() {
  group('the pure pieces', () {
    test('subtreeEnd and placeOf read the outline', () {
      expect(subtreeEnd(notes, 1), 5);
      expect(subtreeEnd(notes, 0), 1);
      expect(treePlaceOf(notes, 4), (parent: 'projects', index: 1));
      expect(treePlaceOf(notes, 5), (parent: null, index: 2));
    });

    test(
      'movedRows moves an item with its children, shifting their depths',
      () {
        final c = TreeReorderController(initial: notes);
        expect(c.move('site', 'inbox', 0), isTrue);
        expect(
          outlineOf(c.value),
          outlineOf(
            rows('''
site
  copy
inbox
projects
  app
archive
'''),
          ),
        );
        final unchanged = TreeReorderController(initial: notes);
        final before = unchanged.value;
        expect(unchanged.move('app', 'archive', 1), isFalse);
        expect(unchanged.value, same(before));
      },
    );
  });

  group('createTreeReorder with the keyboard', () {
    test(
      'Up and Down move an item and its children between rows, and Space drops it in one change',
      () {
        final changes = <TreeReorderChange>[];
        final c = TreeReorderController(initial: notes, onChange: changes.add);
        c.handleKey('site', ' ');
        expect(c.draft?.keys, ['site', 'copy']);
        c.handleKey('site', 'ArrowDown');
        expect(
          outlineOf(c.rows),
          outlineOf(
            rows('''
inbox
projects
  app
  site
    copy
archive
'''),
          ),
        );
        c.handleKey('site', ' ');
        expect(changes, hasLength(1));
        expect(changes.single.reason, ReorderReason.moveKey);
        expect(changes.single.key, 'site');
        expect(changes.single.place, (parent: 'projects', index: 1));
        expect(c.draft, isNull);
      },
    );

    test(
      'Left and Right take an item out a level and in one, as far as the rows around it allow',
      () {
        final c = TreeReorderController(initial: notes);
        c.handleKey('app', ' ');
        c.handleKey('app', 'ArrowLeft');
        expect(
          outlineOf(c.rows),
          contains('projects\n  site\n    copy\napp\narchive'),
        );
        c.handleKey('app', 'ArrowLeft');
        expect(outlineOf(c.rows), contains('\napp\narchive'));
        c.handleKey('app', 'ArrowRight');
        c.handleKey('app', 'ArrowRight');
        c.handleKey('app', 'ArrowRight');
        expect(outlineOf(c.rows), contains('    copy\n      app\narchive'));
        c.handleKey('app', 'Escape');
        expect(outlineOf(c.rows), outlineOf(notes));
      },
    );

    test(
      "an item never takes another's children: above a deeper row it goes in as deep",
      () {
        final c = TreeReorderController(initial: notes);
        c.handleKey('inbox', ' ');
        c.handleKey('inbox', 'ArrowDown');
        expect(outlineOf(c.rows), contains('projects\n  inbox\n  site'));
        c.handleKey('inbox', 'ArrowDown');
        expect(outlineOf(c.rows), contains('  site\n    inbox\n    copy'));
        c.handleKey('inbox', 'ArrowLeft');
        expect(outlineOf(c.rows), contains('  site\n    inbox\n    copy'));
        c.handleKey('inbox', 'Escape');
      },
    );

    test(
      'moving through a deeper branch comes back out at the depth it aimed for',
      () {
        final c = TreeReorderController(initial: notes);
        c.handleKey('inbox', ' ');
        for (var i = 0; i < 5; i++) {
          c.handleKey('inbox', 'ArrowDown');
        }
        expect(
          outlineOf(c.rows),
          outlineOf(
            rows('''
projects
  site
    copy
  app
archive
inbox
'''),
          ),
        );
      },
    );

    test(
      'rows inside a collapsed item are skipped, and dropping in one goes after its children',
      () {
        final c = TreeReorderController(
          initial: notes,
          visible: (key) => !{'site', 'copy', 'app'}.contains(key),
        );
        c.handleKey('inbox', ' ');
        c.handleKey('inbox', 'ArrowDown');
        c.handleKey('inbox', 'ArrowRight');
        expect(
          outlineOf(c.rows),
          outlineOf(
            rows('''
projects
  site
    copy
  app
  inbox
archive
'''),
          ),
        );
      },
    );

    test("keys a picked-up row swallows don't reach the page", () {
      final c = TreeReorderController(initial: notes);
      c.handleKey('site', ' ');
      expect(
        c.handleKey('site', 'z', input: const ActionInput(control: true)),
        isTrue,
      );
      expect(c.handleKey('site', 'x'), isTrue);
      expect(outlineOf(c.rows), outlineOf(notes));
      expect(c.draft?.key, 'site');
    });

    test('maxDepth caps how deep an item goes', () {
      final c = TreeReorderController(initial: notes, maxDepth: () => 1);
      c.handleKey('archive', ' ');
      c.handleKey('archive', 'ArrowRight');
      c.handleKey('archive', 'ArrowRight');
      expect(outlineOf(c.rows), contains('  app\n  archive'));
    });

    test('maxDepth counts the rows under an item too', () {
      final c = TreeReorderController(initial: notes, maxDepth: () => 2);
      c.handleKey('site', ' ');
      c.handleKey('site', 'ArrowDown');
      c.handleKey('site', 'ArrowRight');
      expect(outlineOf(c.rows), contains('  app\n  site\n    copy'));
      c.handleKey('site', 'Escape');
      expect(c.move('site', 'archive', 2), isTrue);
      expect(outlineOf(c.rows), contains('  app\n  site\n    copy\narchive'));
    });

    test(
      'a block as deep as maxDepth allows skips a slot where it would adopt the row below',
      () {
        final deep = rows('''
plans
  budget
    notes
  schedule
next
  hiring
    roles
''');
        final changes = <TreeReorderChange>[];
        final c = TreeReorderController(
          initial: deep,
          maxDepth: () => 2,
          onChange: changes.add,
        );
        expect(c.move('next', 'schedule', 0), isFalse);
        expect(changes, isEmpty);
        c.handleKey('next', ' ');
        c.handleKey('next', 'ArrowUp');
        expect(
          outlineOf(c.rows),
          'next\n  hiring\n    roles\nplans\n  budget\n    notes\n  schedule',
        );
      },
    );

    test('move() commits at once and reports the new parent', () {
      final changes = <TreeReorderChange>[];
      final c = TreeReorderController(initial: notes, onChange: changes.add);
      expect(c.move('archive', 'site', 1), isTrue);
      expect(changes.single.reason, ReorderReason.imperative);
      expect(changes.single.place, (parent: 'projects', index: 0));
      expect(c.move('projects', 'copy', 0), isFalse);
    });
  });

  group('createTreeReorder with rows the owner changes mid-move', () {
    test("a row dropped where it was keeps the owner's rows", () {
      final changes = <TreeReorderChange>[];
      final c = TreeReorderController(
        initial: notes,
        controlled: true,
        onChange: changes.add,
      );
      c.grab('site');
      final next = notes.where((r) => r.key != 'inbox').toList();
      c.syncRows(next);
      expect(outlineOf(c.rows), outlineOf(next));
      c.drop();
      expect(changes, isEmpty);
    });

    test("a moved row lands where the user put it, among the owner's rows", () {
      final changes = <TreeReorderChange>[];
      final c = TreeReorderController(
        initial: notes,
        controlled: true,
        onChange: changes.add,
      );
      c.grab('app');
      c.place(0, 0);
      c.syncRows(
        rows('''
inbox
projects
  site
  app
archive
todo
'''),
      );
      c.drop();
      expect(
        outlineOf(changes.single.value),
        outlineOf(
          rows('''
app
inbox
projects
  site
archive
todo
'''),
        ),
      );
    });

    test(
      'a held row stays under its parent when the owner moves that parent',
      () {
        final outline = rows('''
intro
  welcome
plans
  budget
  schedule
next
''');
        final changes = <TreeReorderChange>[];
        final c = TreeReorderController(
          initial: outline,
          controlled: true,
          onChange: changes.add,
        );
        c.handleKey('budget', ' ');
        c.handleKey('budget', 'ArrowDown');
        expect(outlineOf(c.rows), contains('plans\n  schedule\n  budget'));
        c.syncRows(
          rows('''
plans
  budget
  schedule
intro
  welcome
next
'''),
        );
        expect(
          outlineOf(c.rows),
          contains('plans\n  schedule\n  budget\nintro'),
        );
        c.handleKey('budget', ' ');
        expect(changes.single.key, 'budget');
        expect(changes.single.place.parent, 'plans');
      },
    );

    test(
      'a held row keeps its place when the owner deletes the sibling before it',
      () {
        final c = TreeReorderController(
          initial: rows('a\nb\nc\nd'),
          controlled: true,
        );
        c.handleKey('d', ' ');
        c.handleKey('d', 'ArrowUp');
        c.syncRows(rows('a\nc\nd'));
        expect(outlineOf(c.rows), contains('a\nd\nc'));
      },
    );

    test('a row the owner deletes ends the move', () {
      final changes = <TreeReorderChange>[];
      final c = TreeReorderController(
        initial: notes,
        controlled: true,
        onChange: changes.add,
      );
      c.grab('site');
      c.place(0, 0);
      c.syncRows(notes.where((r) => r.key != 'site' && r.key != 'copy'));
      expect(c.draft, isNull);
      c.drop();
      expect(changes, isEmpty);
    });
  });
}
