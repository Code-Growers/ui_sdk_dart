import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('links report only safe addresses', (tester) async {
    Future<List<Uri>> urls(String href) async {
      final popover = PopoverController<void, void>();
      final menu = NavigationMenuController([
        NavigationItem('item', 'Item', href: href),
      ]);
      await tester.pumpWidget(
        WidgetsApp(
          key: UniqueKey(),
          color: const Color(0xffffffff),
          builder: (_, _) => Column(
            children: [
              SdkNavigationMenu(
                label: 'Site',
                controller: menu,
                onNavigate: (_) {},
              ),
              SdkPopoverTrigger(
                controller: popover,
                href: href,
                child: const Text('Popover'),
              ),
              SdkPagination(
                controller: PaginationController(pageCount: 2),
                getHref: (_) => Uri.parse(href),
              ),
            ],
          ),
        ),
      );
      return [
        for (final node in tester.widgetList<Semantics>(find.byType(Semantics)))
          ?node.properties.linkUrl,
      ];
    }

    for (final href in [
      '/reports',
      'https://example.com',
      'mailto:ada@example.com',
      'tel:+123',
      'sms:+123',
      'my-app://reports/1',
    ]) {
      final found = await urls(href);
      expect(found.toSet(), {Uri.parse(href)});
      expect(found.length, greaterThan(3));
    }
    for (final href in [
      'javascript:void(0)',
      'data:text/html,a',
      'vbscript:a',
    ]) {
      expect(await urls(href), isEmpty);
    }
    await tester.pumpWidget(const SizedBox());
  });
}
