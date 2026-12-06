import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

Widget app(Widget board, FocusNode elsewhere) => WidgetsApp(
  color: const Color(0xff333333),
  onGenerateRoute: (_) => PageRouteBuilder<void>(
    pageBuilder: (_, _, _) => Column(
      children: [
        board,
        Focus(
          focusNode: elsewhere,
          child: const SizedBox(width: 40, height: 40),
        ),
      ],
    ),
  ),
);

Widget card(String key) =>
    SizedBox(width: 120, height: 30, child: Text('Card $key'));

void main() {
  testWidgets(
    'focus moving to another control puts a keyboard move back, as Tab does',
    (tester) async {
      final changes = <ReorderChange>[];
      final c = ReorderController(
        initial: ['a', 'b', 'c'],
        onChange: changes.add,
      );
      final elsewhere = FocusNode();
      addTearDown(elsewhere.dispose);
      await tester.pumpWidget(
        app(
          SdkReorderList(label: 'List', controller: c, itemBuilder: card),
          elsewhere,
        ),
      );
      Focus.of(tester.element(find.text('Card a'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(c.order, ['b', 'a', 'c']);
      expect(
        Focus.of(tester.element(find.text('Card a'))).hasPrimaryFocus,
        isTrue,
      );
      elsewhere.requestFocus();
      await tester.pump();
      expect(c.draft, isNull);
      expect(c.order, ['a', 'b', 'c']);
      expect(changes, isEmpty);
      expect(elsewhere.hasPrimaryFocus, isTrue);
    },
  );

  testWidgets('focus moving to another row puts the picked-up row back', (
    tester,
  ) async {
    final c = TreeReorderController(
      initial: [
        (key: 'inbox', depth: 0),
        (key: 'projects', depth: 0),
        (key: 'app', depth: 1),
      ],
    );
    final elsewhere = FocusNode();
    addTearDown(elsewhere.dispose);
    await tester.pumpWidget(
      app(
        SdkReorderTree(label: 'Outline', controller: c, itemBuilder: card),
        elsewhere,
      ),
    );
    Focus.of(tester.element(find.text('Card app'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(c.rows.last, (key: 'app', depth: 0));
    Focus.of(tester.element(find.text('Card inbox'))).requestFocus();
    await tester.pump();
    expect(c.draft, isNull);
    expect(c.rows.last, (key: 'app', depth: 1));
  });

  testWidgets(
    'an item picked up from code keeps the move however focus moves',
    (tester) async {
      final c = ReorderController(initial: ['a', 'b', 'c']);
      final elsewhere = FocusNode();
      addTearDown(elsewhere.dispose);
      await tester.pumpWidget(
        app(
          SdkReorderList(label: 'List', controller: c, itemBuilder: card),
          elsewhere,
        ),
      );
      c.grab('b');
      elsewhere.requestFocus();
      await tester.pump();
      expect(c.draft?.key, 'b');
      c.cancel();
    },
  );

  testWidgets(
    'focus leaving a card picked up with the keyboard puts it back, after it crossed lists',
    (tester) async {
      final changes = <TransferChange>[];
      final c = TransferController(
        initial: {
          'todo': ['a', 'b'],
          'done': [],
        },
        onChange: changes.add,
      );
      final elsewhere = FocusNode();
      addTearDown(elsewhere.dispose);
      await tester.pumpWidget(
        app(
          SdkTransferBoard(label: 'Board', controller: c, itemBuilder: card),
          elsewhere,
        ),
      );
      Focus.of(tester.element(find.text('Card a'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(c.lists['done'], ['a']);
      expect(c.draft, isNotNull);
      expect(
        Focus.of(tester.element(find.text('Card a'))).hasPrimaryFocus,
        isTrue,
      );
      elsewhere.requestFocus();
      await tester.pump();
      expect(c.draft, isNull);
      expect(c.lists['todo'], ['a', 'b']);
      expect(changes, isEmpty);
      expect(elsewhere.hasPrimaryFocus, isTrue);
    },
  );
}
