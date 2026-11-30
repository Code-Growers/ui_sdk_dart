import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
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
