import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream submenu-pointer-typeahead.test.ts cases. One
/// controller holds every level, so typing always searches the deepest one.
void main() {
  SdkMenuController mount() {
    final c = SdkMenuController(const [
      MenuEntry('apple', 'Apple'),
      MenuEntry('carrot', 'Carrot'),
      MenuEntry(
        'more',
        'More',
        kind: MenuEntryKind.submenu,
        children: [
          MenuEntry('banana', 'Banana'),
          MenuEntry('cherry', 'Cherry'),
        ],
      ),
    ], hoverDelay: Duration.zero);
    addTearDown(c.dispose);
    c.triggerFrom('trigger');
    return c;
  }

  test('typing after a hover opens a submenu searches the submenu', () async {
    final c = mount();
    c.hover('more');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(c.path, ['more']);
    expect(c.type('c'), isTrue);
    expect(c.active, 'cherry');
  });

  test('typing after a click opens a submenu searches the submenu', () async {
    final c = mount();
    await c.choose('more');
    expect(c.path, ['more']);
    expect(c.type('c'), isTrue);
    expect(c.active, 'cherry');
  });
}
