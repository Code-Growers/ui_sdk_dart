import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream navigation-menu.test.ts cases.
void main() {
  const items = [
    NavigationItem(
      'a',
      'A',
      links: [
        NavigationLink('a1', 'A1', '#a1'),
        NavigationLink('a2', 'A2', '#a2'),
        NavigationLink('a3', 'A3', '#a3'),
      ],
    ),
    NavigationItem('b', 'B', links: [NavigationLink('b1', 'B1', '#b1')]),
    NavigationItem('c', 'C', links: [NavigationLink('c1', 'C1', '#c1')]),
  ];

  /// Focus target after [key] on [from], or null when the key is not handled.
  String? press(
    NavigationMenuController c,
    String from,
    String key, {
    bool rtl = false,
  }) {
    c.focusTarget = null;
    return c.key(from, key, rtl: rtl) ? c.focusTarget ?? c.value : null;
  }

  group('keys', () {
    test(
      'a horizontal menu moves with left and right, mirrored right to left, and enters with down',
      () {
        final c = NavigationMenuController(items);
        expect(press(c, 'b', 'ArrowRight'), 'c');
        expect(press(c, 'b', 'ArrowLeft'), 'a');
        expect(press(c, 'b', 'ArrowLeft', rtl: true), 'c');
        expect(press(c, 'b', 'ArrowUp'), isNull);
        expect(press(c, 'b', 'ArrowDown'), 'b1');
        expect(c.value, 'b');
      },
    );

    test(
      'a vertical menu moves with up and down, and enters toward the inline end',
      () {
        final c = NavigationMenuController(items, vertical: true);
        expect(press(c, 'a', 'ArrowDown'), 'b');
        expect(press(c, 'b', 'ArrowUp', rtl: true), 'a');
        expect(press(c, 'a', 'ArrowLeft'), isNull);
        expect(press(c, 'a', 'ArrowRight'), 'a1');
        c.setValue(null);
        expect(press(c, 'b', 'ArrowLeft', rtl: true), 'b1');
      },
    );

    test('Home and End go to the ends of the list and of a panel', () {
      final c = NavigationMenuController(items, initial: 'a');
      expect(press(c, 'b', 'Home'), 'a');
      expect(press(c, 'a', 'End'), 'c');
      expect(press(c, 'a2', 'Home'), 'a1');
      expect(press(c, 'a2', 'End', rtl: true), 'a3');
    });

    test(
      'in a panel, down and the inline end go forward, mirrored right to left',
      () {
        final c = NavigationMenuController(items, initial: 'a');
        expect(press(c, 'a1', 'ArrowDown'), 'a2');
        expect(press(c, 'a1', 'ArrowRight'), 'a2');
        expect(press(c, 'a1', 'ArrowLeft', rtl: true), 'a2');
        expect(press(c, 'a2', 'ArrowUp'), 'a1');
        expect(press(c, 'a1', 'Tab'), isNull);
      },
    );

    test('steps stop at the ends instead of wrapping', () {
      final c = NavigationMenuController(items, initial: 'a');
      expect(press(c, 'a3', 'ArrowDown'), 'a3');
      expect(press(c, 'a1', 'ArrowUp'), 'a1');
      expect(press(c, 'c', 'ArrowRight'), 'c');
      expect(press(c, 'a', 'ArrowLeft'), 'a');
    });
  });

  group('motion', () {
    test(
      'moving to a later item enters from the end and leaves toward the start',
      () {
        final c = NavigationMenuController(items, initial: 'a')..setValue('b');
        expect(c.motion('b'), 'from-end');
        expect(c.motion('a'), 'to-start');
        expect(c.motion('c'), isNull);
      },
    );

    test(
      'moving to an earlier item enters from the start and leaves toward the end',
      () {
        final c = NavigationMenuController(items, initial: 'b')..setValue('a');
        expect(c.motion('a'), 'from-start');
        expect(c.motion('b'), 'to-end');
      },
    );

    test('opening from closed has no motion', () {
      final c = NavigationMenuController(items)..setValue('a');
      expect(c.motion('a'), isNull);
    });
  });

  group('state', () {
    test(
      'a menu open from the start renders its item open, with its trigger expanded',
      () {
        final menu = navigationMenuPrimitive.create(
          const SdkNavigationMenuOptions.declarative(
            id: 'nav',
            items: items,
            defaultValue: 'a',
          ),
        );
        addTearDown(menu.dispose);
        expect(menu.parts.trigger.resolve('a').open, isTrue);
        expect(menu.parts.trigger.resolve('b').open, isFalse);
        expect(menu.parts.content.resolve('a').open, isTrue);
        expect(menu.parts.content.resolve('b').open, isFalse);
      },
    );

    test('the controller opens, switches and closes items, with reasons', () {
      final changes = <String>[];
      final menu = navigationMenuPrimitive.create(
        SdkNavigationMenuOptions.declarative(
          id: 'nav',
          items: items,
          onValueChange: (change) =>
              changes.add('${change.value}: ${change.reason.name}'),
        ),
      );
      addTearDown(menu.dispose);
      menu.api.setValue('a');
      menu.api.setValue('b');
      menu.api.setValue(null);
      expect(changes, ['a: imperative', 'b: imperative', 'null: imperative']);
      expect(menu.api.controller.value, isNull);
    });

    test('a canceled change leaves the menu as it was', () {
      final menu = navigationMenuPrimitive.create(
        SdkNavigationMenuOptions.declarative(
          id: 'nav',
          items: items,
          onValueChange: (change) => change.cancel(),
        ),
      );
      addTearDown(menu.dispose);
      expect(menu.api.setValue('a'), isFalse);
      expect(menu.api.controller.value, isNull);
    });

    test("the current page's link says so", () {
      final menu = navigationMenuPrimitive.create(
        const SdkNavigationMenuOptions.declarative(
          id: 'nav',
          items: [
            NavigationItem(
              'a',
              'A',
              links: [
                NavigationLink('here', 'Here', '#here', current: true),
                NavigationLink('there', 'There', '#there'),
              ],
            ),
          ],
        ),
      );
      addTearDown(menu.dispose);
      expect(menu.parts.link.resolve('here').current, isTrue);
      expect(menu.parts.link.resolve('there').current, isFalse);
    });
  });
}
