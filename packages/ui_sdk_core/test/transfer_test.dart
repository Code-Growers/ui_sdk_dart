import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'keyboard skips rejected columns, preserves height and reports one drop',
    () {
      final changes = <TransferChange>[];
      final c = TransferController(
        initial: {
          'backlog': ['a', 'b', 'c'],
          'locked': [],
          'done': ['x', 'y'],
        },
        disabled: (key) => key == 'a',
        accepts: (_, list) => list != 'locked',
        onChange: changes.add,
      );
      expect(c.grab('a'), false);
      expect(c.handleKey('b', 'Enter'), true);
      c.handleKey('b', 'ArrowLeft', rtl: true);
      expect(c.lists['done'], ['x', 'b', 'y']);
      expect(
        c.message!.describe('Report', 'Done'),
        'Report, Done, position 2 of 3.',
      );
      c.handleKey('b', 'End');
      expect(c.value['backlog'], ['a', 'b', 'c']);
      c.handleKey('b', ' ');
      final change = changes.single;
      expect(
        (change.key, change.from, change.to, change.index, change.reason),
        ('b', 'backlog', 'done', 2, ReorderReason.moveKey),
      );
      expect(c.value['done'], ['x', 'y', 'b']);
      expect(
        c.message!.describe('Report', 'Done'),
        'Dropped Report in Done, position 3 of 3.',
      );
      expect(c.drop(), false);
    },
  );

  test(
    'rebases held items on owner edits and cancels if the destination disappears',
    () {
      final changes = <TransferChange>[];
      final c = TransferController(
        initial: {
          'a': ['held'],
          'b': ['one', 'two'],
          'c': [],
        },
        onChange: changes.add,
      );
      c.grab('held', pointer: true);
      c.moveTo('b', 2);
      c.syncLists({
        'a': [],
        'b': ['two', 'new'],
        'c': ['held'],
      });
      expect(c.draft!.from, 'c');
      expect(c.lists['b'], ['two', 'held', 'new']);
      final source = Object();
      c.drop(input: ActionInput(event: source));
      expect(changes.single.details.input.event, same(source));
      expect(changes.single.reason, ReorderReason.drag);
      c.grab('held');
      c.moveTo('a', 0);
      c.syncLists({
        'b': ['two', 'held', 'new'],
        'c': [],
      });
      expect(c.draft, isNull);
      expect(c.value['b'], contains('held'));
      c.grab('held');
      c.syncLists({
        'c': ['new', 'held'],
      });
      expect(c.lists, c.value);
      expect(c.draft!.from, 'c');
      c.syncLists({
        'c': ['new'],
      });
      expect(c.draft, isNull);
    },
  );

  test(
    'veto discards synchronous echo and controlled drops wait for acknowledgment',
    () async {
      late TransferController c;
      var veto = true;
      final initial = {
        'one': ['item'],
        'two': <String>[],
      };
      c = TransferController(
        initial: initial,
        controlled: true,
        onChange: (change) {
          if (veto) {
            c.syncLists(change.value);
            change.cancel();
          }
        },
      );
      c.grab('item');
      c.moveTo('two', 100);
      expect(c.drop(), false);
      expect(c.value, initial);
      expect(c.draft, isNull);
      expect(c.message!.type, ReorderEvent.cancel);
      veto = false;
      c.grab('item');
      c.moveTo('two', 0);
      c.drop();
      expect(c.draft, isNull);
      expect(c.drop(), false);
      await Future<void>.delayed(Duration.zero);
      expect(c.lists['two'], ['item']);
      await Future<void>.delayed(const Duration(seconds: 1));
      expect(c.lists, initial);
      c.grab('item');
      c.moveTo('two', 0);
      c.drop();
      c.syncLists(c.lists);
      expect(c.draft, isNull);
      expect(c.value['two'], ['item']);
      expect(c.grab('item'), true);
      expect(c.handleKey('item', 'Tab'), false);
    },
  );

  test('destination lookup, programmatic moves and immutable snapshots', () {
    final input = ['key'];
    final c = TransferController(
      initial: {'from': input},
      accepts: (_, list) => list != 'no',
    );
    input.clear();
    expect(c.move('key', 'no', 0), false);
    expect(c.move('key', 'new', 0), true);
    expect(c.value, {
      'from': [],
      'new': ['key'],
    });
    expect(() => c.value['new']!.clear(), throwsUnsupportedError);
    expect(
      () => c.syncLists({
        'x': ['key'],
        'y': ['key'],
      }),
      throwsArgumentError,
    );
    final boxes = <String, CanvasRect>{
      'x': (left: 0, top: 0, right: 10, bottom: 10),
      'y': (left: 30, top: 0, right: 50, bottom: 8),
    };
    expect(transferListAt(boxes, (x: 30, y: 0)), 'y');
    expect(transferListAt(boxes, (x: 22, y: 20)), 'y');
    expect(transferListAt(boxes, (x: 20, y: 5)), 'x');
    expect(transferListAt({}, (x: 2, y: 5)), isNull);
  });
}
