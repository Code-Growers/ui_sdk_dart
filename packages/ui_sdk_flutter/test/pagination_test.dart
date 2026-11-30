import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'links request navigation after controlled acceptance and respect a veto',
    (tester) async {
      final visited = <Uri>[];
      final c = PaginationController(
        pageCount: 4,
        controlled: true,
        onPageChange: (e) {
          if (e.value == 3) e.cancel();
        },
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkPagination(
            controller: c,
            getHref: (page) => Uri.parse('/reports/$page'),
            onNavigate: visited.add,
          ),
        ),
      );
      await tester.tap(find.text('Next page'));
      expect(visited.single.path, '/reports/2');
      expect(c.page, 1);
      c.syncPage(2);
      await tester.pump();
      await tester.tap(find.text('Next page'));
      expect(visited.length, 1);
      c.updateCount(total: 3, pageSize: 3);
      await tester.pump();
      expect(c.page, 1);
      await tester.tap(find.text('Next page'));
      expect(visited.length, 1);
    },
  );
}
