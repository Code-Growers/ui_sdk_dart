import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream navigation-menu-pending-focus.test.ts cases:
/// an arrow key's open moves focus in once a controlled value arrives.
void main() {
  NavigationMenuController setup() {
    final c = NavigationMenuController(const [
      NavigationItem(
        'learn',
        'Learn',
        links: [NavigationLink('docs', 'Docs', '#docs')],
      ),
    ], controlled: true);
    c.focus('learn');
    expect(c.key('learn', 'ArrowDown'), isTrue);
    expect(c.value, isNull);
    return c;
  }

  test('focus moves into the panel once the item it opened is open', () async {
    final c = setup();
    final request = c.focusRequest;
    c.sync('learn');
    expect(c.focusRequest, request + 1);
    expect(c.focusTarget, 'docs');
  });

  test(
    'focus stays put when the item opens after focus left its trigger',
    () async {
      final c = setup();
      // A renderer reports focus leaving the menu as a focusOut close.
      c.setValue(null, reason: NavigationReason.focusOut);
      final request = c.focusRequest;
      c.sync('learn');
      expect(c.focusRequest, request);
      expect(c.focusTarget, 'learn');
    },
  );
}
