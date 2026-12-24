import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  for (final pointer in [false, true]) {
    testWidgets(
      'a card moves between columns and its handle retains focus (pointer=$pointer)',
      (tester) async {
        final changes = <TransferChange>[];
        final c = TransferController(
          initial: {
            'todo': ['a', 'b'],
            'done': [],
          },
          onChange: changes.add,
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xff333333),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Center(
                child: SdkTransferBoard(
                  controller: c,
                  label: 'Board',
                  itemWithHandle: (key, handle) => SizedBox(
                    width: 140,
                    height: 40,
                    child: handle(Text('Move $key')),
                  ),
                  listBuilder: (list, rows) => SizedBox(
                    key: ValueKey(list),
                    width: 150,
                    height: 160,
                    child: Column(children: rows),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        FocusNode handle() => Focus.of(tester.element(find.text('Move a')));
        handle().requestFocus();
        await tester.pump();
        if (pointer) {
          final g = await tester.startGesture(
            tester.getCenter(find.text('Move a')),
          );
          await g.moveTo(tester.getCenter(find.byKey(const ValueKey('done'))));
          await tester.pump();
          expect(c.lists['done'], ['a']);
          expect(c.value['done'], isEmpty);
          expect(find.byType(RawImage), findsOneWidget);
          await g.up();
        } else {
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.pump();
          expect(c.lists['done'], ['a']);
          expect(handle().hasPrimaryFocus, true);
          expect(
            find.bySemanticsLabel('Move a, done, position 1 of 1.'),
            findsOneWidget,
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        }
        await tester.pumpAndSettle();
        expect(c.draft, isNull);
        expect(find.byType(RawImage), findsNothing);
        expect(c.value['done'], ['a']);
        expect(
          changes.single.reason,
          pointer ? ReorderReason.drag : ReorderReason.moveKey,
        );
        expect(handle().hasPrimaryFocus, true);
        expect(c.move('a', 'todo', 1), true);
        await tester.pumpAndSettle();
        expect(handle().hasPrimaryFocus, true);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('todo')),
            matching: find.text('Move a'),
          ),
          findsOneWidget,
        );
      },
    );
  }

  for (final pointer in [false, true]) {
    testWidgets(
      'a group gathers under the card picked up and crosses lists as one block (pointer=$pointer)',
      (tester) async {
        final changes = <TransferChange>[];
        final c = TransferController(
          initial: {
            'todo': ['a', 'b', 'c'],
            'doing': ['d'],
          },
          group: (key) => ['a', 'c'].contains(key) ? ['a', 'c'] : [key],
          onChange: changes.add,
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xff333333),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Center(
                child: SdkTransferBoard(
                  controller: c,
                  label: 'Board',
                  itemBuilder: (key) => SizedBox(
                    width: 140,
                    height: 40,
                    child: Text('Card $key'),
                  ),
                  listBuilder: (list, rows) => SizedBox(
                    key: ValueKey(list),
                    width: 150,
                    height: 200,
                    child: Column(children: rows),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (pointer) {
          final g = await tester.startGesture(
            tester.getCenter(find.text('Card a')),
          );
          await g.moveBy(const Offset(10, 0));
          await tester.pump();
          expect(c.draft?.keys, ['a', 'c']);
          expect(c.dragging('c'), isTrue);
          final doing = tester.getRect(find.byKey(const ValueKey('doing')));
          await g.moveTo(Offset(doing.center.dx, doing.top + 60));
          await tester.pump();
          expect(c.lists, {
            'todo': ['b'],
            'doing': ['d', 'a', 'c'],
          });
          await g.up();
        } else {
          Focus.of(tester.element(find.text('Card a'))).requestFocus();
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pump();
          expect(c.lists['todo'], ['a', 'c', 'b']);
          expect(
            find.bySemanticsLabel('Picked up 2 items, todo, position 1 of 3.'),
            findsOneWidget,
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pump();
          expect(c.lists, {
            'todo': ['b'],
            'doing': ['d', 'a', 'c'],
          });
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        }
        await tester.pumpAndSettle();
        final change = changes.single;
        expect(change.to, 'doing');
        expect(change.index, 1);
        expect(change.moved, [
          (key: 'a', from: 'todo'),
          (key: 'c', from: 'todo'),
        ]);
        expect(c.value['doing'], ['d', 'a', 'c']);
      },
    );
  }

  testWidgets(
    'a pointer drop lands where it points in a list that builds only the items in view',
    (tester) async {
      final c = TransferController(
        initial: {
          'todo': [for (var i = 0; i < 10; i++) 't$i'],
          'doing': ['x'],
        },
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkTransferBoard(
                controller: c,
                label: 'Board',
                itemBuilder: (key) =>
                    SizedBox(width: 140, height: 40, child: Text('Card $key')),
                // Shows three rows from the fifth, as a scrolled lazy list does.
                listBuilder: (list, rows) => SizedBox(
                  width: 150,
                  height: 160,
                  child: Column(
                    children: list == 'todo'
                        ? rows.skip(4).take(3).toList()
                        : rows,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final target = tester.getRect(find.text('Card t5'));
      final g = await tester.startGesture(
        tester.getCenter(find.text('Card x')),
      );
      await g.moveTo(target.topLeft + const Offset(5, 5));
      await tester.pump();
      expect(c.lists['todo']!.indexOf('x'), 5);
      await g.up();
      await tester.pumpAndSettle();
      expect(c.value['todo']!.indexOf('x'), 5);
      expect(c.value['doing'], isEmpty);
    },
  );
}
