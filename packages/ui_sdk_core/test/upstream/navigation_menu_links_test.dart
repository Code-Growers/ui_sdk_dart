import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream navigation-menu-links.test.ts cases.
void main() {
  test(
    "a link whose own handler unmounts the menu doesn't close it afterward",
    () {
      final changes = <String?>[];
      final menu = navigationMenuPrimitive.create(
        SdkNavigationMenuOptions.declarative(
          id: 'nav',
          defaultValue: 'learn',
          items: const [
            NavigationItem(
              'learn',
              'Learn',
              links: [NavigationLink('docs', 'Docs', '#docs')],
            ),
          ],
          onValueChange: (change) => changes.add(change.value),
        ),
      );
      final link = menu.parts.link.resolve('docs');
      menu.dispose();
      link.select();
      expect(changes, isEmpty);
    },
  );
}
