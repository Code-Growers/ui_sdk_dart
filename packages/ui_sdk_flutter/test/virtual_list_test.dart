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
}
