import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  for (final pointer in [false, true]) {
    testWidgets(
      'a branch nests under the previous parent with its descendants (pointer=$pointer)',
      (tester) async {
        final changes = <TreeReorderChange>[];
        final c = TreeReorderController(
          initial: [
            (key: 'parent', depth: 0),
            (key: 'branch', depth: 0),
            (key: 'child', depth: 1),
          ],
          onChange: changes.add,
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xff333333),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Center(
                child: SdkReorderTree(
                  controller: c,
                  label: 'Outline',
                  preview: pointer,
                  itemWithHandle: (key, handle) => SizedBox(
                    width: 120,
                    height: 40,
                    child: handle(Text('Move $key')),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final item = find.text('Move branch');
        Focus.of(tester.element(item)).requestFocus();
        await tester.pump();
        final start = tester.getCenter(item);
        if (pointer) {
          final drag = await tester.startGesture(start);
          await drag.moveTo(start + const Offset(26, 0));
          await tester.pump();
          expect(find.byType(RawImage), findsOneWidget);
          await drag.up();
        } else {
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.pump();
          expect(
            find.bySemanticsLabel(
              'Move branch, level 2 in Move parent, position 1 of 1.',
            ),
            findsOneWidget,
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        }
        await tester.pumpAndSettle();
        expect(changes.single.place, (parent: 'parent', index: 0));
        expect(
          changes.single.reason,
          pointer ? ReorderReason.drag : ReorderReason.moveKey,
        );
        expect(c.rows.last.depth, 2);
        expect(tester.getCenter(item).dx, greaterThan(start.dx));
        expect(Focus.of(tester.element(item)).hasPrimaryFocus, true);
      },
    );
  }
  testWidgets(
    'a keyboard grab groups items, announces moves and keeps focus on its handle',
    (tester) async {
      final changes = <ReorderChange>[];
      final c = ReorderController(
        initial: ['a', 'b', 'c', 'd'],
        group: (_) => ['b', 'd'],
        onChange: changes.add,
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => Center(
            child: SdkReorderList(
              label: 'Files',
              controller: c,
              itemWithHandle: (key, handle) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [Text('File $key'), handle(Text('Move $key'))],
              ),
            ),
          ),
        ),
      );
      Focus.of(tester.element(find.text('Move a'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(
        Focus.of(tester.element(find.text('Move b'))).hasPrimaryFocus,
        true,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(c.order, ['a', 'c', 'b', 'd']);
      expect(
        find.bySemanticsLabel('2 items, position 3 of 4.'),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(changes.single.details.source, ChangeSource.keyboard);
      expect(
        Focus.of(tester.element(find.text('Move b'))).hasPrimaryFocus,
        true,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(c.order, ['a', 'c', 'b', 'd']);
    },
  );

  for (final preview in [false, true]) {
    testWidgets(
      'a pointer drop commits once and releases its visual (preview=$preview)',
      (tester) async {
        final changes = <ReorderChange>[];
        final c = ReorderController(
          initial: ['a', 'b', 'c'],
          onChange: changes.add,
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xff333333),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Center(
                child: SdkReorderList(
                  controller: c,
                  label: 'Files',
                  preview: preview,
                  itemBuilder: (key) => SizedBox(
                    width: 120,
                    height: 40,
                    child: Text('File $key'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final start = tester.getCenter(find.text('File a'));
        final drag = await tester.startGesture(start);
        await drag.moveBy(const Offset(0, 1));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(c.draft, isNull);
        await drag.moveTo(start + const Offset(0, 90));
        await tester.pump();
        await tester.pump();
        expect(c.value, ['a', 'b', 'c']);
        expect(c.order, ['b', 'c', 'a']);
        expect(find.byType(RawImage), preview ? findsOneWidget : findsNothing);
        final drawn = preview ? find.byType(RawImage) : find.text('File a');
        expect(tester.getCenter(drawn).dy, closeTo(start.dy + 90, .01));
        await drag.up();
        await tester.pumpAndSettle();
        expect(changes.single.details.source, ChangeSource.touch);
        expect(changes.single.reason, ReorderReason.drag);
        expect(c.draft, isNull);
        expect(c.value, ['b', 'c', 'a']);
        expect(find.byType(RawImage), findsNothing);
      },
    );
  }

  testWidgets(
    'edge scrolling changes a held row target without additional pointer movement',
    (tester) async {
      final c = ReorderController(initial: [for (var i = 0; i < 30; i++) '$i']);
      final page = ScrollController();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 150,
                height: 150,
                child: SingleChildScrollView(
                  controller: page,
                  child: SdkReorderList(
                    controller: c,
                    label: 'Files',
                    preview: true,
                    itemBuilder: (key) => SizedBox(
                      width: 150,
                      height: 40,
                      child: Text('File $key'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final drag = await tester.startGesture(const Offset(70, 10));
      await drag.moveTo(const Offset(70, 145));
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(page.offset, greaterThan(80));
      expect(c.order.indexOf('0'), greaterThanOrEqualTo(6));
      await drag.up();
      final offset = page.offset;
      await tester.pumpAndSettle();
      expect(page.offset, offset);
      expect(c.value.indexOf('0'), greaterThanOrEqualTo(6));
    },
  );

  testWidgets(
    "a dragged row takes the next row's place once its edge passes the middle",
    (tester) async {
      final c = ReorderController(initial: ['a', 'b', 'c']);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkReorderList(
                controller: c,
                label: 'Files',
                itemBuilder: (key) =>
                    SizedBox(width: 120, height: 40, child: Text('File $key')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Held near its top, the pointer is still inside the row's own place.
      final start =
          tester.getTopLeft(find.text('File a')) + const Offset(10, 2);
      final drag = await tester.startGesture(start);
      await drag.moveTo(start + const Offset(0, 16));
      await tester.pump();
      await tester.pump();
      expect(c.order, ['a', 'b', 'c']);
      await drag.moveTo(start + const Offset(0, 24));
      await tester.pump();
      await tester.pump();
      expect(c.order, ['b', 'a', 'c']);
      await drag.up();
      await tester.pumpAndSettle();
      expect(c.value, ['b', 'a', 'c']);
    },
  );
}
