import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored navigation menu opens panels and follows links', (
    tester,
  ) async {
    final visited = <String>[];
    late NavigationMenuApi api;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Align(
            alignment: Alignment.topLeft,
            child: SdkPrimitive(
              definition: navigationMenuPrimitive,
              options: const SdkNavigationMenuOptions.declarative(
                id: 'nav',
                items: [
                  NavigationItem(
                    'learn',
                    'Learn',
                    links: [NavigationLink('docs', 'Docs', '/docs')],
                  ),
                ],
              ),
              builder: (instance) {
                api = instance.api;
                return SdkNavigationMenuPart(onNavigate: visited.add);
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    expect(api.controller.value, 'learn');
    await tester.tap(find.text('Docs'));
    await tester.pumpAndSettle();
    expect(visited, ['/docs']);
    expect(api.controller.value, isNull);
  });
}
