import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'vertical movement stays a scroll, a short flick opens and a late release uses distance',
    () {
      final c = SwipeActionsController<String>();
      c.bindRow(
        'a',
        measure: () => (width: 200.0, start: 60.0, end: 90.0, rtl: false),
      );
      SwipeDrag<String> down() => c.begin('a', x: 0, y: 0, time: 0)!;
      var drag = down();
      expect(drag.move(4, 4, 2), false);
      expect(drag.move(8, 9, 10), false);
      expect(drag.move(80, 9, 30), false);
      drag.end(40);
      expect(c.open, isNull);
      drag = down();
      drag.move(15, 0, 20);
      drag.end(22);
      expect(c.open, (key: 'a', side: SwipeSide.start));
      expect(c.offset('a'), 60);
      down().end(20);
      expect(c.open, isNull);
      drag = down();
      drag.move(-35, 0, 22);
      drag.end(80);
      expect(c.open, isNull);
      drag = down();
      drag.move(-120, 0, 22);
      expect(c.draft!.x, lessThan(-90));
      expect(c.draft!.x, greaterThan(-120));
      drag.end(80);
      expect(c.open, (key: 'a', side: SwipeSide.end));
    },
  );

  test(
    'full swipes respect direction, cancellation, disabled rows and the action result',
    () {
      var performed = false, disabled = false;
      final calls = <Object?>[];
      final c = SwipeActionsController<String>(
        onFullSwipe: (key, side, event) {
          expect(side, SwipeSide.start);
          calls.add(event);
          return performed;
        },
      );
      final unbind = c.bindRow(
        'a',
        measure: () => (width: 200.0, start: 60.0, end: 0.0, rtl: true),
        disabled: () => disabled,
      );
      SwipeDrag<String> move() {
        final drag = c.begin('a', x: 0, y: 0, time: 0)!;
        drag.move(-125, 0, 50);
        expect(c.draft!.full, true);
        return drag;
      }

      move().end(120, event: 'one');
      expect(c.open, (key: 'a', side: SwipeSide.start));
      expect(c.offset('a'), -60);
      c.close();
      performed = true;
      move().end(120, event: 'two');
      expect(c.open, isNull);
      move().end(120, cancelled: true, event: 'cancel');
      expect(c.open?.side, SwipeSide.start);
      c.close();
      final pending = move();
      disabled = true;
      pending.end(120);
      expect(c.open, isNull);
      expect(c.begin('a', x: 0, y: 0, time: 0), isNull);
      expect(calls, ['one', 'two']);
      unbind();
      expect(c.show('a', SwipeSide.start), false);
    },
  );

  test(
    'keyboard opens one row, walks its actions in RTL, and returns focus to the row',
    () {
      final focus = <String>[];
      final c = SwipeActionsController<String>();
      for (final key in ['a', 'b']) {
        c.bindRow(
          key,
          measure: () => (width: 200.0, start: 60.0, end: 0.0, rtl: true),
          focusRow: () => focus.add(key),
          focusAction: (side, index) => focus.add('$key-$index'),
        );
      }
      expect(c.keydown('a', 'ArrowRight'), false);
      expect(c.keydown('a', 'ArrowLeft'), true);
      expect(focus, ['a-0']);
      c.keydown('a', 'ArrowLeft', actionIndex: 0, actionCount: 2);
      expect(focus.last, 'a-1');
      c.keydown('a', 'ArrowLeft', actionIndex: 1, actionCount: 2);
      expect(c.open, isNull);
      expect(focus.last, 'a');
      c.show('a', SwipeSide.start);
      c.show('b', SwipeSide.start);
      expect(c.offset('a'), 0);
      c.keydown('b', 'Escape');
      expect(focus.last, 'b');
    },
  );
}
