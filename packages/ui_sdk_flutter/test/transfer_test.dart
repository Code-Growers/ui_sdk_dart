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
}
