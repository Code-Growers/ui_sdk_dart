import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('resizing a retained row preserves the last visible row', (
    tester,
  ) async {
    final c = Virtualizer(
      keys: List.generate(30, (i) => 'row-$i'),
      estimate: (_) => 20,
    )..keep(['row-0']);
    final height = ValueNotifier<double>(20);
    addTearDown(height.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SdkVirtualList(
            controller: c,
            label: 'Rows',
            extent: 100,
            itemBuilder: (r) => ValueListenableBuilder<double>(
              valueListenable: height,
              builder: (_, value, _) => SizedBox(
                height: r.index == 0 ? value : 20,
                child: Text(r.key),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    c.scrollToIndex(29, align: VirtualAlign.end);
    await tester.pumpAndSettle();
    final last = find.text('row-29');
    final before = tester.getTopLeft(last).dy;
    height.value = 50.5;
    await tester.pumpAndSettle();
    expect(c.offset, 530.5);
    expect(tester.getTopLeft(last).dy, before);
  });

  testWidgets(
    'scroll request mounts the distant row without building the whole list',
    (tester) async {
      final c = Virtualizer(
        keys: List.generate(200, (i) => 'k$i'),
        estimate: (_) => 30,
        overscan: 1,
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SdkVirtualList(
              label: 'Rows',
              controller: c,
              extent: 90,
              itemBuilder: (r) => SizedBox(height: 30, child: Text(r.key)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('k0'), findsOneWidget);
      expect(find.byType(IndexedSemantics), findsNWidgets(4));
      c.scrollToIndex(150, align: VirtualAlign.start);
      await tester.pumpAndSettle();
      expect(find.text('k150'), findsOneWidget);
      expect(find.text('k0'), findsNothing);
      c.dispose();
    },
  );

  for (final (axis, direction) in [
    (Axis.vertical, TextDirection.ltr),
    (Axis.horizontal, TextDirection.ltr),
    (Axis.horizontal, TextDirection.rtl),
  ]) {
    testWidgets(
      'a jump reaches the last row when rows are bigger than their estimate ($axis, $direction)',
      (tester) async {
        final horizontal = axis == Axis.horizontal;
        final c = Virtualizer(
          keys: List.generate(200, (i) => 'row-$i'),
          estimate: (_) => 32,
        );
        await tester.pumpWidget(
          Directionality(
            textDirection: direction,
            child: Center(
              child: SdkVirtualList(
                controller: c,
                label: 'Rows',
                extent: 384,
                horizontal: horizontal,
                itemBuilder: (r) => SizedBox(
                  width: horizontal ? 95 : null,
                  height: horizontal ? 20 : 95,
                  child: Text(r.key),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        c.scrollToIndex(199);
        await tester.pumpAndSettle();
        final list = tester.getRect(find.byType(SdkVirtualList));
        final row = tester.getRect(
          find.ancestor(
            of: find.text('row-199'),
            matching: find.byType(IndexedSemantics),
          ),
        );
        if (!horizontal) {
          expect(row.bottom, list.bottom);
        } else if (direction == TextDirection.ltr) {
          expect(row.right, list.right);
        } else {
          expect(row.left, list.left);
        }
        // A press on the list lets the row go, so a row that grows in view
        // moves it.
        await tester.tap(find.text('row-198'), warnIfMissed: false);
        final before = c.offset;
        c.measure({'row-198': 120});
        expect(c.offset, before);
        c.dispose();
      },
    );
  }

  for (final (name, jump) in <(String, void Function(Virtualizer))>[
    (
      'two jumps in one frame',
      (c) => c
        ..scrollToIndex(100)
        ..scrollToIndex(199),
    ),
    (
      'a jump after a frame, before the list measures',
      (c) => WidgetsBinding.instance.addPostFrameCallback(
        (_) => c.scrollToIndex(199),
      ),
    ),
  ]) {
    testWidgets('$name reaches the last row', (tester) async {
      final c = Virtualizer(
        keys: List.generate(200, (i) => 'row-$i'),
        estimate: (_) => 32,
      );
      addTearDown(c.dispose);
      Widget list() => Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SdkVirtualList(
            controller: c,
            label: 'Rows',
            extent: 384,
            itemBuilder: (r) => SizedBox(height: 95, child: Text(r.key)),
          ),
        ),
      );
      await tester.pumpWidget(list());
      await tester.pumpAndSettle();
      jump(c);
      await tester.pumpWidget(list());
      await tester.pumpAndSettle();
      final last = find.ancestor(
        of: find.text('row-199'),
        matching: find.byType(IndexedSemantics),
      );
      expect(
        tester.getRect(last).bottom,
        tester.getRect(find.byType(SdkVirtualList)).bottom,
      );
    });
  }
}
