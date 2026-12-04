import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

Widget _control(PaginationLinkState view, String text) => GestureDetector(
  onTap: view.press,
  child: Text('$text${view.current ? '*' : ''}${view.disabled ? '-' : ''}'),
);

void main() {
  testWidgets('authored pagination parts page through their range', (
    tester,
  ) async {
    final pages = <int>[];
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkPrimitive(
            definition: paginationPrimitive,
            options: SdkPaginationOptions.declarative(
              pageCount: 10,
              onPageChange: (change) => pages.add(change.page),
            ),
            builder: (instance) {
              final parts = instance.parts;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _control(parts.previous.resolve(null), 'prev'),
                  for (final page in parts.list.resolve(null).range)
                    if (page == null)
                      Text(parts.ellipsis.resolve(null).text)
                    else
                      _control(parts.link.resolve(page), '$page'),
                  _control(parts.next.resolve(null), 'next'),
                ],
              );
            },
          ),
        ),
      ),
    );
    expect(find.text('1*'), findsOneWidget);
    expect(find.text('prev-'), findsOneWidget);
    expect(find.text('…'), findsOneWidget);
    await tester.tap(find.text('5'));
    await tester.pump();
    expect(find.text('5*'), findsOneWidget);
    expect(find.text('…'), findsNWidgets(2));
    await tester.tap(find.text('next'));
    await tester.pump();
    await tester.pump(Duration.zero);
    expect(find.text('6*'), findsOneWidget);
    expect(pages, [5, 6]);
  });
}
