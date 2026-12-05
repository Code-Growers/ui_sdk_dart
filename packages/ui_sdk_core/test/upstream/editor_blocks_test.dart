import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream editor-blocks.test.ts cases that run without
/// a DOM: owner edits during a span drag, cell ranges and their text, and a
/// swipe cut short by its component going away. Strings stand in for the
/// rendered elements, and the elements under the pointer are passed in.

// Three days side by side, each 1440 pixels tall: a pixel a minute.
const days = <String, CanvasRect>{
  'mon': (left: 0, top: 0, right: 100, bottom: 1440),
  'tue': (left: 100, top: 0, right: 200, bottom: 1440),
  'wed': (left: 200, top: 0, right: 300, bottom: 1440),
};
const standup = TrackSpan<String>(
  id: 'a',
  track: 'mon',
  start: 540,
  end: 570,
  data: 'Standup',
);
CanvasPoint at(double x, double y) => (x: x, y: y);
Object shape(TrackSpan<String> s) => (s.id, s.track, s.start, s.end, s.data);

void main() {
  group('createSpans', () {
    test(
      'a drop keeps the spans the owner changed during the drag, and a deleted span ends it',
      () {
        const review = TrackSpan<String>(
          id: 'b',
          track: 'wed',
          start: 600,
          end: 660,
          data: 'Review',
        );
        final changes = <SpanChange<String>>[];
        final spans = SpansController<String>(
          initial: [standup],
          max: 1440,
          step: 15,
          onChange: changes.add,
        );
        final drag = spans.press('mon', days['mon']!, at(50, 550), id: 'a')!;
        drag.move(at(150, 612), days);
        spans.syncSpans([standup, review]);
        drag.end();
        expect(changes.single.value.map(shape), [
          shape(standup.copyWith(track: 'tue', start: 600, end: 630)),
          shape(review),
        ]);

        final second = spans.press('tue', days['tue']!, at(150, 610), id: 'a')!;
        second.move(at(250, 700), days);
        spans.syncSpans([review]);
        expect(spans.draftId, isNull);
        second.end();
        expect(changes, hasLength(1));
        expect(spans.value.map(shape), [shape(review)]);
      },
    );

    test(
      'a span the owner puts where a drag would drop ends the drag when overlap is off',
      () {
        const review = TrackSpan<String>(
          id: 'b',
          track: 'tue',
          start: 600,
          end: 660,
          data: 'Review',
        );
        final changes = <SpanChange<String>>[];
        final spans = SpansController<String>(
          initial: [standup],
          max: 1440,
          step: 15,
          overlap: false,
          onChange: changes.add,
        );
        final drag = spans.press('mon', days['mon']!, at(50, 550), id: 'a')!;
        drag.move(at(150, 612), days);
        spans.syncSpans([standup, review]);
        expect(spans.draftId, isNull);
        drag.end();
        expect(changes, isEmpty);
      },
    );
  });

  group('createCellRange', () {
    ({
      GridFocus<String> grid,
      CellRangeController<String> range,
      List<(CellRange?, CellRangeDetails)> calls,
    })
    mount() {
      final grid = GridFocus<String>(
        rows: () => 5,
        cols: () => 4,
        focusElement: (_) {},
      );
      final calls = <(CellRange?, CellRangeDetails)>[];
      late CellRangeController<String> range;
      range = CellRangeController<String>(
        grid: grid,
        rows: () => 5,
        cols: () => 4,
        set: (value, details) {
          calls.add((value, details));
          range.sync(value);
          return true;
        },
      );
      grid.focus((row: 1, col: 1));
      return (grid: grid, range: range, calls: calls);
    }

    test(
      'Shift with the arrows grows the range from the active cell, which keeps focus',
      () {
        final (:grid, :range, :calls) = mount();
        expect(range.bounds, (top: 1, left: 1, bottom: 1, right: 1));
        range.keydown('ArrowRight', shift: true);
        range.keydown('ArrowDown', shift: true);
        expect(range.bounds, (top: 1, left: 1, bottom: 2, right: 2));
        // Back past the anchor flips the range around it.
        range.keydown('ArrowLeft', shift: true);
        range.keydown('ArrowLeft', shift: true);
        expect(range.bounds, (top: 1, left: 0, bottom: 2, right: 1));
        expect(grid.active, (row: 1, col: 1));
        // Control goes to the grid's edge.
        range.keydown('ArrowDown', shift: true, control: true);
        expect(range.bounds, (top: 1, left: 0, bottom: 4, right: 1));
        expect(calls.first.$2.reason, CellRangeReason.listNavigation);
      },
    );

    test(
      'an arrow alone moves the active cell and drops the range, and Escape drops it too',
      () {
        final (:grid, :range, calls: _) = mount();
        range.keydown('ArrowRight', shift: true);
        expect(range.keydown('ArrowDown'), true);
        expect(grid.active, (row: 2, col: 1));
        expect(range.range, isNull);
        range.keydown('ArrowRight', shift: true);
        range.keydown('Escape');
        expect(range.bounds, (top: 2, left: 1, bottom: 2, right: 1));
        // Escape with nothing to drop is left to whatever else handles it.
        expect(range.keydown('Escape'), false);
      },
    );

    test(
      'Space with Shift takes rows, with Control columns, and Control+A every cell',
      () {
        final (:grid, :range, calls: _) = mount();
        range.keydown('ArrowDown', shift: true);
        range.keydown(' ', shift: true);
        expect(range.bounds, (top: 1, left: 0, bottom: 2, right: 3));
        range.keydown('Escape');
        range.keydown(' ', control: true);
        expect(range.bounds, (top: 0, left: 1, bottom: 4, right: 1));
        // Command on a Mac arrives as control.
        range.keydown('a', control: true);
        expect(range.bounds, (top: 0, left: 0, bottom: 4, right: 3));
        expect(grid.active, (row: 1, col: 1));
      },
    );

    test('Control+A announces every cell when the range is controlled', () {
      final grid = GridFocus<String>(
        rows: () => 5,
        cols: () => 4,
        focusElement: (_) {},
      );
      final heard = <String>[];
      final range = CellRangeController<String>(
        grid: grid,
        rows: () => 5,
        cols: () => 4,
        set: (_, _) => true,
        announce: heard.add,
      );
      grid.focus((row: 1, col: 1));
      range.keydown('a', control: true);
      expect(heard, ['5 rows by 4 columns selected']);
    });

    test(
      "cells say whether they're selected and which sides of the range they sit on",
      () {
        final (grid: _, :range, calls: _) = mount();
        // The active cell alone isn't a range.
        expect(range.cellAttrs((row: 1, col: 1)), {'aria-selected': 'false'});
        range.select((anchor: (row: 1, col: 1), end: (row: 3, col: 2)));
        expect(range.cellAttrs((row: 1, col: 1)), {
          'aria-selected': 'true',
          'data-selected': '',
          'data-range-edge': 'top left',
        });
        expect(range.cellAttrs((row: 2, col: 2))['data-range-edge'], 'right');
        expect(range.cellAttrs((row: 2, col: 1))['data-range-edge'], 'left');
        expect(range.cellAttrs((row: 0, col: 1)), {'aria-selected': 'false'});
        // Ranges past the grid are kept inside it.
        range.select((anchor: (row: -2, col: 1), end: (row: 9, col: 9)));
        expect(range.bounds, (top: 0, left: 1, bottom: 4, right: 3));
      },
    );

    // Cells 50 wide and 20 tall; what's under a point is its cell's element.
    List<String> under(double x, double y) {
      final row = y ~/ 20, col = x ~/ 50;
      return row < 5 && col < 4 ? ['$row:$col'] : [];
    }

    void bindAll(CellRangeController<String> range) {
      for (var row = 0; row < 5; row++) {
        for (var col = 0; col < 4; col++) {
          range.bind('$row:$col', (row: row, col: col));
        }
      }
    }

    test(
      'a drag paints the range to the cell under the pointer, and Shift with a press stretches it',
      () {
        final (:grid, :range, :calls) = mount();
        bindAll(range);
        final drag = range.press((row: 0, col: 0))!;
        expect(grid.active, (row: 0, col: 0));
        expect(drag.moveOver(under(120, 50)), true);
        expect(range.bounds, (top: 0, left: 0, bottom: 2, right: 2));
        expect(calls.last.$2.reason, CellRangeReason.drag);

        expect(range.press((row: 4, col: 1), shift: true), isNull);
        expect(range.bounds, (top: 0, left: 0, bottom: 4, right: 1));
        expect(grid.active, (row: 0, col: 0));
      },
    );

    test(
      "a drag paints from a press inside a cell, when the event's currentTarget is the document",
      () {
        // The press names its cell, so where the event was caught doesn't
        // matter; an element that didn't join, like a label inside a cell,
        // is passed over on the way to the cell under it.
        final (grid: _, :range, calls: _) = mount();
        bindAll(range);
        final drag = range.press((row: 0, col: 0), event: 'document')!;
        expect(drag.moveOver(['label', ...under(120, 50)]), true);
        expect(range.bounds, (top: 0, left: 0, bottom: 2, right: 2));
      },
    );

    test('a range reads as tab-separated text, which reads back as cells', () {
      final (grid: _, :range, calls: _) = mount();
      range.select((anchor: (row: 0, col: 0), end: (row: 1, col: 1)));
      final text = range.text(
        (cell) => cell.row == 1 && cell.col == 1
            ? 'a "b"\tc'
            : '${cell.row}${cell.col}',
      );
      expect(text, '00\t01\n10\t"a ""b""\tc"');
      expect(textToCells(text), [
        ['00', '01'],
        ['10', 'a "b"\tc'],
      ]);
      // Spreadsheets end a copy with a newline, and Windows with a return too.
      expect(textToCells('1\t2\r\n3\t4\r\n'), [
        ['1', '2'],
        ['3', '4'],
      ]);
      expect(
        cellsToText([
          ['one'],
        ]),
        'one',
      );
    });
  });

  group('createSwipeActions', () {
    test('a swipe cut short by its component going away puts the row back', () {
      final swipe = SwipeActionsController<String>();
      swipe.bindRow(
        'a',
        measure: () => (width: 400.0, start: 0.0, end: 160.0, rtl: false),
      );
      final drag = swipe.begin('a', x: 300, y: 30, time: 0)!;
      drag.move(260, 30, 50);
      expect(swipe.draft, isNotNull);
      swipe.dispose();
      expect(swipe.draft, isNull);
      // The pointer no longer reaches it.
      expect(drag.move(200, 30, 100), false);
      expect(swipe.draft, isNull);
      expect(swipe.begin('a', x: 300, y: 30, time: 150), isNull);
    });
  });
}
