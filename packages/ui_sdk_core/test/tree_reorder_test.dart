import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

List<TreeReorderRow> outline(String source) => [
  for (final item in source.split(' '))
    (
      key: item.replaceFirst(RegExp(r'^\.+'), ''),
      depth: item.length - item.replaceFirst(RegExp(r'^\.+'), '').length,
    ),
];
void main() {
  test(
    'a held branch skips slots that cannot accommodate its deepest descendant',
    () {
      final changes = <TreeReorderChange>[];
      final initial = outline('plan .budget ..notes .dates next .team ..roles');
      final c = TreeReorderController(
        initial: initial,
        maxDepth: () => 2,
        onChange: changes.add,
      );
      expect(subtreeEnd(initial, 0), 4);
      expect(treePlaceOf(initial, 3), (parent: 'plan', index: 1));
      expect(c.move('next', 'dates', 0), false);
      c.handleKey('next', ' ');
      expect(c.draft!.keys, ['next', 'team', 'roles']);
      c.handleKey('next', 'ArrowUp');
      expect(c.rows, outline('next .team ..roles plan .budget ..notes .dates'));
      expect(c.value, initial);
      c.handleKey('next', 'Enter');
      expect(changes.single.place, (parent: null, index: 0));
      expect(changes.single.reason, ReorderReason.moveKey);
      expect(
        c.message!.describe('Next'),
        'Dropped Next at level 1, position 1 of 2.',
      );
    },
  );

  test(
    'collapsed rows travel with their parent and are skipped as keyboard targets',
    () {
      final c = TreeReorderController(
        initial: outline('inbox project .site ..copy .app archive'),
        visible: (key) => !{'site', 'copy', 'app'}.contains(key),
      );
      c.grab('inbox');
      c.handleKey('inbox', 'ArrowDown');
      c.handleKey('inbox', 'ArrowLeft', rtl: true);
      expect(c.rows, outline('project .site ..copy .app .inbox archive'));
      expect(
        c.message!.describe('Inbox', 'Project'),
        'Inbox, level 2 in Project, position 3 of 3.',
      );
      c.cancel();
      c.grab('project');
      expect(c.draft!.keys, ['project', 'site', 'copy', 'app']);
      expect(c.handleKey('project', 'Tab'), false);
      expect(c.draft, isNull);
      expect(c.move('project', 'copy', 1), false);
    },
  );

  test(
    'owner moves the target parent and adds descendants while a branch is held',
    () {
      final changes = <TreeReorderChange>[];
      final c = TreeReorderController(
        initial: outline('intro .welcome plans .budget .dates next'),
        onChange: changes.add,
      );
      c.grab('budget', pointer: true);
      c.place(4, 1);
      expect(c.rows, outline('intro .welcome plans .dates .budget next'));
      c.syncRows(outline('plans .budget ..tax .dates intro .welcome next'));
      expect(c.draft!.keys, ['budget', 'tax']);
      expect(c.rows, outline('plans .dates .budget ..tax intro .welcome next'));
      c.drop();
      expect(changes.single.place, (parent: 'plans', index: 1));
      expect(changes.single.reason, ReorderReason.drag);
      c.grab('budget');
      c.syncRows(outline('plans .dates intro .welcome next'));
      expect(c.draft, isNull);
      expect(changes, hasLength(1));
    },
  );

  test(
    'a controlled drop accepts an owner echo, while veto and no-op preserve the source',
    () {
      var veto = true;
      late TreeReorderController c;
      var requests = 0;
      c = TreeReorderController(
        initial: outline('a b c d'),
        controlled: true,
        onChange: (change) {
          requests++;
          c.syncRows(change.value);
          if (veto) change.cancel();
        },
      );
      c.grab('d');
      c.drop();
      expect(requests, 0);
      c.grab('d');
      c.handleKey('d', 'ArrowUp');
      c.syncRows(outline('a c d'));
      expect(c.rows, outline('a d c'));
      expect(c.drop(), false);
      expect(c.value, outline('a c d'));
      veto = false;
      expect(c.move('d', 'c', 1), true);
      expect(c.value, outline('a .d c'));
      expect(c.message!.parent, 'a');
      expect(c.move('a', 'd', 0), false);
    },
  );
}
