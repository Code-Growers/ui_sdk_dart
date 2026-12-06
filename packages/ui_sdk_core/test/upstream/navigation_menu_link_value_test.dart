import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream navigation-menu-link-value.test.ts: a top-level link
/// opens no panel, from code or from an agent.
void main() {
  const pricing = NavigationItem('pricing', 'Pricing', href: '#pricing');
  late ObservationRegistry registry;

  NavigationMenuController render([
    List<NavigationItem> items = const [
      NavigationItem(
        'products',
        'Products',
        links: [NavigationLink('billing', 'Billing', '#billing')],
      ),
      pricing,
    ],
  ]) {
    registry = ObservationRegistry();
    final menu = NavigationMenuController(items);
    menu.bindObservation(
      ValueObservationBinding<String?>(),
      registry,
      label: 'Main',
    );
    return menu;
  }

  Future<AgentStatus> act(String ref, String action, [List<Object?>? args]) =>
      registry
          .act([AgentStep(ref, action, args ?? const [])])
          .then((outcome) => outcome.status);

  // The controller's `setValue` takes a `String?`, so the number case is an
  // agent case only.
  for (final value in ['pricing', 'careers']) {
    test('setValue with "$value" opens nothing and returns false', () {
      final menu = render();
      expect(menu.setValue(value), isFalse);
      expect(menu.value, isNull);
    });
  }

  for (final Object value in ['pricing', 'careers', 3]) {
    test(
      "an agent's setValue with ${value is String ? '"$value"' : value} fails and opens nothing",
      () async {
        final menu = render();
        expect(
          await act('Main', 'setValue', [value]),
          isNot(AgentStatus.completed),
        );
        expect(menu.value, isNull);
      },
    );
  }

  test("an agent's query lists only the items that open a panel", () {
    render();
    expect(registry.query(within: 'Main').single.items.map((i) => i.value), [
      'products',
    ]);
  });

  test('an agent still opens an item with a panel', () async {
    final menu = render();
    expect(await act('Main', 'setValue', ['products']), AgentStatus.completed);
    expect(menu.value, 'products');
  });

  test(
    "an agent's press on a top-level link no longer opens its item",
    () async {
      final menu = render();
      expect(await act('Pricing', 'press'), isNot(AgentStatus.completed));
      expect(menu.value, isNull);
    },
  );

  test('setValue opens nothing in a menu of links only', () {
    final menu = render(const [pricing]);
    expect(menu.setValue('pricing'), isFalse);
    expect(menu.value, isNull);
  });
}
