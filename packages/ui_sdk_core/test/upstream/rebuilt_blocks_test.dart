import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream rebuilt-blocks.test.ts cases that run
/// without a DOM. Plain objects stand in for elements, and the renderer's
/// observers are called directly where the browser would call them.

Future<void> settle() => Future<void>.delayed(Duration.zero);

/// A focusable element that is also a text input.
class Node implements InlineEditInput {
  Node(this.focused);
  final List<Node?> focused;
  bool connected = true;
  bool? selectedAll;
  @override
  String text = '';
  @override
  void focus() => focused[0] = this;
  @override
  void select({required bool all}) => selectedAll = all;
}

class Row {}

/// A scroller of a fixed size whose scroll position can be set and whose
/// rows sit [rowHeight] apart, as jsdom has no layout either.
class FakeScroller implements StickToBottomScroller<Row> {
  FakeScroller(this.clientHeight, this.content, {this.rowHeight = 50});
  @override
  final double clientHeight;
  double Function() content;
  final double rowHeight;
  double _top = 0;
  @override
  final rows = <Row>[];

  @override
  double get scrollTop => _top;
  @override
  set scrollTop(double value) =>
      _top = value.clamp(0, math.max(0, content() - clientHeight)).toDouble();
  @override
  double get scrollHeight => math.max(clientHeight, content());
  @override
  void smoothScrollTo(double top) => scrollTop = top;
  @override
  ({double top, double bottom})? rowBox(Row row) {
    final index = rows.indexOf(row);
    if (index < 0) return null;
    final top = index * rowHeight - _top;
    return (top: top, bottom: top + rowHeight);
  }

  double topOf(Row row) => rowBox(row)!.top;
  @override
  bool contains(Row row) => rows.contains(row);
}

void main() {
  group('createVirtualizer', () {
    test(
      'items keeps its identity until something changes, and subscribers hear changes',
      () {
        final rows = Virtualizer(
          keys: List.generate(100, (i) => '$i'),
          estimate: (_) => 20,
        );
        rows.setViewport(offset: 0, extent: 100);
        var heard = 0;
        rows.addListener(() => heard++);
        final first = rows.items;
        expect(rows.items, same(first));
        rows.setViewport(offset: 400, extent: 100);
        expect(heard, greaterThan(0));
        expect(rows.items, isNot(same(first)));
      },
    );

    test(
      'scrollToIndex puts a row below scrollMargin, as under a sticky header',
      () {
        final rows = Virtualizer(
          keys: List.generate(1000, (i) => '$i'),
          estimate: (_) => 20,
          scrollMargin: 40,
        );
        rows.setViewport(offset: 0, extent: 100);
        rows.scrollToIndex(10, align: VirtualAlign.start);
        expect(rows.offset, 200);
        // The middle of what shows under the header: 40 to 100.
        rows.scrollToIndex(20, align: VirtualAlign.center);
        expect(rows.offset, 40 + 400 + 10 - 70);
        rows.scrollToIndex(30, align: VirtualAlign.end);
        expect(rows.offset, 40 + 600 + 20 - 100);
      },
    );
  });

  group('createGridFocus', () {
    // The owner's options, replaced as a whole like setOptions does.
    ({GridFocus<Object> focus, List<GridCell> reveals, List<Object> moves})
    grid({
      bool Function(GridCell cell)? disabled,
      void Function(void Function(bool Function(GridCell)?) set)? options,
      void Function(Object element)? focusElement,
    }) {
      Object current = (disabled: disabled);
      final reveals = <GridCell>[];
      final moves = <Object>[];
      options?.call((next) => current = (disabled: next));
      final focus = GridFocus<Object>(
        rows: () => 100,
        cols: () => 4,
        pageSize: () => 10,
        disabled: (cell) =>
            (current as ({bool Function(GridCell)? disabled})).disabled?.call(
              cell,
            ) ??
            false,
        tabStopKey: () => current,
        reveal: reveals.add,
        onMove: (cell, details) =>
            moves.add((cell: cell, shift: details.shift)),
        focusElement: focusElement ?? (_) {},
      );
      return (focus: focus, reveals: reveals, moves: moves);
    }

    test(
      'the first cell has the tab stop, then arrows, Home, End and pages move it',
      () {
        final (:focus, reveals: _, moves: _) = grid();
        expect(focus.isTabStop((row: 0, col: 0)), isTrue);
        expect(focus.isTabStop((row: 0, col: 1)), isFalse);
        focus.keydown('ArrowRight');
        expect(focus.active, (row: 0, col: 1));
        focus.keydown('End');
        expect(focus.active, (row: 0, col: 3));
        focus.keydown('PageDown');
        expect(focus.active, (row: 10, col: 3));
        focus.keydown('End', control: true);
        expect(focus.active, (row: 99, col: 3));
        focus.keydown('Home', control: true);
        expect(focus.active, (row: 0, col: 0));
        focus.keydown('ArrowUp');
        expect(focus.active, (row: 0, col: 0));
      },
    );

    test('Command on a Mac is Control, for Home and End', () {
      final (:focus, reveals: _, moves: _) = grid();
      focus.focus((row: 5, col: 2));
      expect(focus.keydown('End', meta: true), isTrue);
      expect(focus.active, (row: 99, col: 3));
      expect(focus.keydown('Home', meta: true), isTrue);
      expect(focus.active, (row: 0, col: 0));
    });

    test(
      "before the grid is entered, the first cell that isn't disabled has the tab stop and keys start there",
      () {
        bool corner(GridCell cell) => cell.row == 0 && cell.col == 0;
        final (:focus, reveals: _, moves: _) = grid(disabled: corner);
        expect(focus.isTabStop((row: 0, col: 0)), isFalse);
        expect(focus.isTabStop((row: 0, col: 1)), isTrue);
        expect(focus.keydown('ArrowLeft'), isTrue);
        expect(focus.active, (row: 0, col: 1));
        final fresh = grid(disabled: corner).focus;
        expect(fresh.keydown('ArrowRight'), isTrue);
        expect(fresh.active, (row: 0, col: 2));
      },
    );

    test(
      'a first row of disabled cells passes the tab stop to the next row, and follows new options',
      () {
        late void Function(bool Function(GridCell)?) setOptions;
        final (:focus, reveals: _, moves: _) = grid(
          disabled: (cell) => cell.row == 0,
          options: (set) => setOptions = set,
        );
        expect(focus.isTabStop((row: 0, col: 0)), isFalse);
        expect(focus.isTabStop((row: 1, col: 0)), isTrue);
        setOptions((cell) => cell.row < 2 && cell.col < 3);
        expect(focus.isTabStop((row: 1, col: 0)), isFalse);
        expect(focus.isTabStop((row: 0, col: 3)), isTrue);
        expect(focus.keydown('ArrowDown'), isTrue);
        expect(focus.active, (row: 1, col: 3));
      },
    );

    test('the tab stop is found once for all the cells, not once per cell', () {
      var calls = 0;
      final (:focus, reveals: _, moves: _) = grid(
        disabled: (cell) {
          calls++;
          return cell.row < 50;
        },
      );
      final stops = <String>[];
      for (var row = 0; row < 100; row++) {
        for (var col = 0; col < 4; col++) {
          if (focus.isTabStop((row: row, col: col))) stops.add('$row:$col');
        }
      }
      expect(stops, ['50:0']);
      expect(calls, lessThanOrEqualTo(400));
    });

    test('skips disabled cells, reveals the target and reports Shift', () {
      final (:focus, :reveals, :moves) = grid(
        disabled: (cell) => cell.row == 1,
      );
      focus.focus((row: 0, col: 2));
      focus.keydown('ArrowDown', shift: true);
      expect(focus.active, (row: 2, col: 2));
      expect(reveals.last, (row: 2, col: 2));
      expect(moves.last, (cell: (row: 2, col: 2), shift: true));
    });

    test('focus lands on a cell that binds after it was moved to', () async {
      Object? focused;
      final (:focus, reveals: _, moves: _) = grid(
        focusElement: (element) => focused = element,
      );
      focus.focus((row: 50, col: 1));
      expect(focused, isNull);
      final el = Object();
      focus.bind(el, (row: 50, col: 1));
      await settle();
      expect(focused, same(el));
    });
  });

  group('createInlineEdit', () {
    ({
      InlineEdit<Node> edit,
      Map<String, String> values,
      List<Node?> focused,
      Node cell,
      Node input,
    })
    mount({bool Function(String text)? valid}) {
      final focused = <Node?>[null];
      final values = {'a': 'Alpha', 'b': 'Beta'};
      final edit = InlineEdit<Node>(
        value: (id) => values[id]!,
        commit: (id, text, _) {
          if (valid != null && !valid(text)) return false;
          values[id] = text;
          return true;
        },
        activeElement: () => focused[0],
        focusElement: (node) => node.focus(),
        isConnected: (node) => node.connected,
      );
      final cell = Node(focused), input = Node(focused);
      cell.focus();
      return (
        edit: edit,
        values: values,
        focused: focused,
        cell: cell,
        input: input,
      );
    }

    test(
      'Enter starts with the text selected, Enter saves and focus goes back',
      () async {
        final (:edit, :values, :focused, :cell, :input) = mount();
        expect(edit.keydown('Enter', 'a'), isTrue);
        expect(edit.editing, 'a');
        edit.bindInput(input);
        expect(input.text, 'Alpha');
        expect(input.selectedAll, isTrue);
        expect(focused[0], same(input));
        input.text = 'Alpha 2';
        edit.inputKeydown('Enter');
        expect(values['a'], 'Alpha 2');
        expect(edit.editing, isNull);
        // The adapter takes the input out once editing ends.
        input.connected = false;
        await settle();
        expect(focused[0], same(cell));
      },
    );

    test(
      "an Enter that confirms an input method's text doesn't save, even Safari's",
      () {
        final (:edit, :values, focused: _, cell: _, :input) = mount();
        edit.keydown('Enter', 'a');
        edit.bindInput(input);
        input.text = '東京';
        expect(edit.inputKeydown('Enter', composing: true), isFalse);
        // Safari ends the composition first, so its Enter says it isn't
        // composing and has key code 229.
        expect(edit.inputKeydown('Enter', keyCode: 229), isFalse);
        expect(edit.editing, 'a');
        edit.inputKeydown('Enter');
        expect(values['a'], '東京');
      },
    );

    test(
      'typing starts over with the character, and Escape puts the text back',
      () {
        final (:edit, :values, focused: _, cell: _, :input) = mount();
        edit.keydown('x', 'b');
        edit.bindInput(input);
        expect(input.text, 'x');
        expect(input.selectedAll, isFalse);
        edit.inputKeydown('Escape');
        expect(values['b'], 'Beta');
        expect(edit.editing, isNull);
      },
    );

    test("text that doesn't save keeps editing", () {
      final (:edit, values: _, focused: _, cell: _, :input) = mount(
        valid: (text) => text.isNotEmpty,
      );
      edit.start('a');
      edit.bindInput(input);
      input.text = '';
      expect(edit.end(InlineEditReason.enterKey), isFalse);
      expect(edit.editing, 'a');
    });

    // A row whose Rename button is swapped for the input, as a menu item
    // that closes would be.
    ({
      InlineEdit<Node> edit,
      Node row,
      List<Node?> focused,
      Node Function() start,
    })
    renameFromRow() {
      final (:edit, values: _, :focused, cell: _, input: _) = mount();
      final row = Node(focused), rename = Node(focused);
      Node start() {
        rename.focus();
        edit.start('a');
        rename.connected = false;
        final input = Node(focused);
        edit.bindInput(input, holder: row);
        return input;
      }

      return (edit: edit, row: row, focused: focused, start: start);
    }

    for (final pressed in ['Enter', 'Escape']) {
      test(
        '$pressed after the button that started editing left goes to the focusable element around the input',
        () async {
          final (:edit, :row, :focused, :start) = renameFromRow();
          final input = start();
          input.text = 'Alpha 2';
          edit.inputKeydown(pressed);
          expect(edit.editing, isNull);
          input.connected = false;
          await settle();
          expect(focused[0], same(row));
        },
      );
    }

    test(
      'focus moved on purpose stays put when the button that started editing left',
      () async {
        final (:edit, row: _, :focused, :start) = renameFromRow();
        final next = Node(focused);
        final input = start();
        expect(edit.inputKeydown('Tab'), isTrue);
        next.focus();
        input.connected = false;
        await settle();
        expect(focused[0], same(next));
      },
    );
  });

  group('createStickToBottom', () {
    test(
      'starts at the end, stops following when scrolled up, and follows again from scrollToBottom',
      () {
        final el = FakeScroller(100, () => 500);
        final log = StickToBottom<Row>();
        log.connect(el);
        expect(el.scrollTop, 400);
        // The reader scrolls up.
        log.wheel(-50);
        el.scrollTop = 200;
        log.scrolled();
        expect(log.state.following, isFalse);
        expect(log.state.atBottom, isFalse);
        log.scrollToBottom();
        expect(log.state.following, isTrue);
        expect(el.scrollTop, 400);
      },
    );

    test(
      'a scroll up nobody made, as when content shrinks and grows back in one frame, keeps following',
      () {
        final el = FakeScroller(100, () => 500);
        final log = StickToBottom<Row>();
        log.connect(el);
        el.scrollTop = 300;
        log.scrolled(fromReader: false);
        expect(log.state.following, isTrue);
        expect(el.scrollTop, 400);
        el.scrollTop = 300;
        log.scrolled();
        expect(log.state.following, isFalse);
      },
    );

    test(
      'a key a field or a widget inside uses keeps following, and one for the scroller lets go',
      () {
        final el = FakeScroller(100, () => 500);
        final log = StickToBottom<Row>();
        log.connect(el);
        // In a field.
        log.keydown('ArrowUp', editing: true);
        log.keydown('Home', editing: true);
        // A widget that handles its own keys.
        log.keydown('PageUp', defaultPrevented: true);
        expect(log.state.following, isTrue);
        log.keydown('PageUp');
        expect(log.state.following, isFalse);
      },
    );

    test(
      'content that pushes the end out of view while not following is unseen',
      () {
        var content = 500.0;
        final el = FakeScroller(100, () => content);
        final log = StickToBottom<Row>();
        log.connect(el);
        log.release();
        expect(
          log.state,
          const StickToBottomState(
            following: false,
            atBottom: true,
            unseen: false,
          ),
        );
        content = 600;
        log.resized();
        expect(log.state.atBottom, isFalse);
        expect(log.state.unseen, isTrue);
      },
    );

    FakeScroller rowScroller({double rowHeight = 50, int count = 10}) {
      late final FakeScroller el;
      el = FakeScroller(
        100,
        () => el.rows.length * rowHeight,
        rowHeight: rowHeight,
      );
      for (var i = 0; i < count; i++) {
        el.rows.add(Row());
      }
      return el;
    }

    test(
      'rows removed or added above keep the rows in view still while not following',
      () {
        final el = rowScroller();
        final log = StickToBottom<Row>();
        log.connect(el);
        log.wheel(-50);
        el.scrollTop = 220;
        log.scrolled();
        final first = el.rows[4];
        el.rows
          ..removeAt(0)
          ..removeAt(0)
          ..add(Row());
        log.resized();
        expect(el.scrollTop, 120);
        expect(el.topOf(first), -20);
        expect(log.state.following, isFalse);
        expect(log.state.unseen, isTrue);
        el.rows.insert(0, Row());
        log.resized();
        expect(el.topOf(first), -20);
        expect(log.state.unseen, isTrue);
        // The page's own scroll as a row arrives stays where it went.
        el.scrollTop = 50;
        el.rows.add(Row());
        log.resized();
        expect(el.scrollTop, 50);
        // Near the end, rows going above pull the scroll position back first.
        el.scrollTop = 370;
        log.scrolled();
        final last = el.rows[8];
        el.rows
          ..removeAt(0)
          ..removeAt(0);
        // The platform clamps to the shorter content.
        el.scrollTop = el.scrollTop;
        expect(el.scrollTop, 350);
        log.resized();
        expect(el.scrollTop, 270);
        expect(el.topOf(last), 30);
      },
    );

    test('one row alone stays still when a row goes in above it', () {
      final el = rowScroller(rowHeight: 300, count: 1);
      final first = el.rows.single;
      final log = StickToBottom<Row>();
      log.connect(el);
      log.wheel(-50);
      el.scrollTop = 100;
      log.scrolled();
      el.rows.insert(0, Row());
      log.resized();
      expect(el.topOf(first), -100);
    });

    test(
      'prepend called after older rows went in above leaves them where they are',
      () {
        final el = rowScroller();
        final log = StickToBottom<Row>(initial: false);
        log.connect(el);
        el.scrollTop = 200;
        log.scrolled();
        final first = el.rows[4];
        el.rows.insertAll(0, [Row(), Row(), Row()]);
        log.prepend();
        log.resized();
        expect(el.topOf(first), 0);
      },
    );

    test('prepend keeps the distance from the end', () {
      var content = 500.0;
      final el = FakeScroller(100, () => content);
      final log = StickToBottom<Row>(initial: false);
      log.connect(el);
      el.scrollTop = 100;
      log.scrolled();
      log.prepend();
      content = 800;
      // Older messages arrive; the observer reads the new height.
      log.resized();
      expect(el.scrollTop, 400);
    });

    test(
      'prepend while a change is still unmeasured keeps the distance it last measured',
      () {
        var content = 500.0;
        final el = FakeScroller(100, () => content);
        final log = StickToBottom<Row>(initial: false);
        log.connect(el);
        el.scrollTop = 100;
        log.scrolled();
        content = 520;
        log.prepend();
        content = 820;
        log.resized();
        expect(el.scrollTop, 420);
      },
    );

    test(
      'prepend right after a scroll, before its event, keeps the new position',
      () {
        var content = 500.0;
        final el = FakeScroller(100, () => content);
        final log = StickToBottom<Row>(initial: false);
        log.connect(el);
        el.scrollTop = 100;
        log.scrolled();
        el.scrollTop = 250;
        log.prepend();
        content = 800;
        log.resized();
        expect(el.scrollTop, 550);
      },
    );
  });

  group('createTransfer', () {
    test('a list the owner fills mid-move ends the move into it', () {
      const limit = 1;
      final changes = <TransferChange>[];
      late final TransferController transfer;
      transfer = TransferController(
        initial: {
          'todo': ['a', 'b'],
          'done': [],
        },
        accepts: (_, list) => transfer.value[list]!.length < limit,
        onChange: changes.add,
      );
      transfer.grab('a');
      transfer.moveTo('done', 0);
      expect(transfer.lists['done'], ['a']);
      transfer.syncLists({
        'todo': ['a', 'b'],
        'done': ['c'],
      });
      expect(transfer.draft, isNull);
      expect(transfer.drop(), isFalse);
      expect(changes, isEmpty);
    });
  });

  group('createTransfer without a group', () {
    test(
      'without a group, the draft and the details name only the card picked up',
      () {
        final changes = <TransferChange>[];
        final transfer = TransferController(
          initial: {
            'todo': ['a', 'b'],
            'done': [],
          },
          onChange: changes.add,
        );
        transfer.grab('a');
        expect(transfer.draft?.key, 'a');
        expect(transfer.draft?.keys, ['a']);
        expect(transfer.draft?.lists, same(transfer.value));
        expect(transfer.moving('b'), isFalse);
        transfer.moveTo('done', 0);
        transfer.drop();
        final first = changes.single;
        expect(first.reason, ReorderReason.moveKey);
        expect(
          [first.key, first.from, first.to, first.index],
          ['a', 'todo', 'done', 0],
        );
        expect(first.moved, [(key: 'a', from: 'todo')]);
        transfer.move('b', 'done', 1);
        expect(changes.last.key, 'b');
        expect(changes.last.moved, [(key: 'b', from: 'todo')]);
      },
    );
  });

  group('createTransfer with a group', () {
    TransferController board(
      Map<String, List<String>> lists, {
      List<String> group = const [],
      List<String> blocked = const [],
      List<String> locked = const [],
      List<TransferChange>? changes,
    }) => TransferController(
      initial: lists,
      group: (key) => group.contains(key) ? group : [key],
      accepts: (key, list) => list != 'done' || !blocked.contains(key),
      disabled: locked.contains,
      onChange: changes?.add,
    );

    test(
      'Space gathers the group from every list under the card picked up, arrows carry it as one block, and Space drops it in one change',
      () {
        final changes = <TransferChange>[];
        final transfer = board(
          {
            'todo': ['a', 'b', 'c'],
            'doing': ['d', 'e'],
            'done': [],
          },
          group: ['a', 'e'],
          changes: changes,
        );
        transfer.handleKey('e', ' ');
        expect(transfer.draft?.key, 'e');
        expect(transfer.draft?.keys, ['a', 'e']);
        expect(transfer.draft?.from, 'doing');
        expect(transfer.lists, {
          'todo': ['b', 'c'],
          'doing': ['d', 'a', 'e'],
          'done': [],
        });
        expect(transfer.moving('a'), isTrue);
        expect(transfer.moving('b'), isFalse);
        transfer.handleKey('e', 'ArrowUp');
        expect(transfer.lists['doing'], ['a', 'e', 'd']);
        transfer.handleKey('e', 'ArrowRight');
        expect(transfer.lists, {
          'todo': ['b', 'c'],
          'doing': ['d'],
          'done': ['a', 'e'],
        });
        expect(changes, isEmpty);
        transfer.handleKey('e', ' ');
        final change = changes.single;
        expect(change.reason, ReorderReason.moveKey);
        expect(
          [change.key, change.from, change.to, change.index],
          ['e', 'doing', 'done', 1],
        );
        expect(change.moved, [
          (key: 'a', from: 'todo'),
          (key: 'e', from: 'doing'),
        ]);
        expect(transfer.value, {
          'todo': ['b', 'c'],
          'doing': ['d'],
          'done': ['a', 'e'],
        });
      },
    );

    test("a list that doesn't take every card in the group is skipped", () {
      final transfer = board(
        {
          'todo': ['a', 'b'],
          'done': [],
          'later': [],
        },
        group: ['a', 'b'],
        blocked: ['a'],
      );
      transfer.handleKey('b', ' ');
      expect(transfer.moveTo('done', 0), isFalse);
      transfer.handleKey('b', 'ArrowRight');
      expect(transfer.lists, {
        'todo': [],
        'done': [],
        'later': ['a', 'b'],
      });
      transfer.handleKey('b', 'Escape');
      expect(transfer.value['todo'], ['a', 'b']);
    });

    test(
      "cards in the group that are disabled, or that the picked-up card's list doesn't take, stay behind",
      () {
        final transfer = board(
          {
            'todo': ['a', 'b'],
            'done': ['c'],
          },
          group: ['a', 'b', 'c'],
          blocked: ['a'],
          locked: ['b'],
        );
        transfer.grab('c');
        expect(transfer.draft?.keys, ['c']);
        expect(transfer.lists, {
          'todo': ['a', 'b'],
          'done': ['c'],
        });
      },
    );

    test(
      'lists the owner changes mid-move stay changed, with the group where the user put it',
      () {
        final changes = <TransferChange>[];
        final transfer = board(
          {
            'todo': ['a', 'b'],
            'doing': ['c'],
            'later': [],
          },
          group: ['a', 'c'],
          changes: changes,
        );
        transfer.grab('a');
        transfer.moveTo('later', 0);
        transfer.syncLists({
          'todo': ['a', 'b', 'z'],
          'doing': ['c'],
          'later': ['y'],
        });
        transfer.drop();
        expect(changes.single.value, {
          'todo': ['b', 'z'],
          'doing': [],
          'later': ['a', 'c', 'y'],
        });
      },
    );

    test('announcements count the cards that move together', () {
      final transfer = board(
        {
          'todo': ['a'],
          'doing': ['b', 'c'],
        },
        group: ['a', 'b'],
      );
      transfer.grab('b');
      final message = transfer.message!;
      expect(message.count, 2);
      expect(
        message.describe('b', message.list),
        'Picked up 2 items, doing, position 2 of 3.',
      );
      expect(
        const TransferMessage(
          ReorderEvent.grab,
          'a',
          'done',
          1,
          3,
          count: 3,
        ).describe('Write tests', 'Done'),
        'Picked up 3 items, Done, position 1 of 3.',
      );
    });
  });

  group('createUndoStack', () {
    test(
      'undo and redo walk the recorded states, and mod+z matches per platform',
      () {
        final stack = UndoStack<Map<String, int>>({'a': 1});
        stack.record({'a': 2});
        stack.record({'a': 3});
        expect(stack.undo(), {'a': 2});
        expect(stack.redo(), {'a': 3});
        expect(stack.canRedo, isFalse);
        expect(
          matchesShortcut(
            const ShortcutPress('z', meta: true),
            'mod+z',
            apple: true,
          ),
          isTrue,
        );
        expect(
          matchesShortcut(
            const ShortcutPress('z', control: true),
            'mod+z',
            apple: false,
          ),
          isTrue,
        );
        expect(
          matchesShortcut(
            const ShortcutPress('z', control: true, shift: true),
            'mod+z',
            apple: false,
          ),
          isFalse,
        );
      },
    );

    test('edits of one group within the delay join one entry', () {
      final start = DateTime(2026);
      final stack = UndoStack<String>('');
      stack.record('a', group: 'insert', time: start);
      stack.record(
        'ab',
        group: 'insert',
        time: start.add(const Duration(milliseconds: 100)),
      );
      stack.record(
        'abc',
        group: 'insert',
        time: start.add(const Duration(seconds: 2)),
      );
      expect(stack.undo(), 'ab');
      expect(stack.undo(), '');
      expect(stack.canUndo, isFalse);
    });
  });
}
