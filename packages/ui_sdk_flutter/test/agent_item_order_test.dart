import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

// An agent reads a component's items in the order the screen shows them
// (upstream 9945702, 0f7dffc).
void main() {
  Widget page(ObservationRegistry registry, Widget child) => WidgetsApp(
    color: const Color(0xffffffff),
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => SdkObservationScope(
        registry: registry,
        child: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );

  List<String> labels(ObservationRegistry registry, String within) => [
    for (final item in registry.query(within: within).single.items) item.label,
  ];

  // Each label shows below the one before it.
  void expectShownTopToBottom(WidgetTester tester, List<String> shown) {
    for (var i = 1; i < shown.length; i++) {
      expect(
        tester.getTopLeft(find.text(shown[i]).last).dy,
        greaterThan(tester.getTopLeft(find.text(shown[i - 1]).last).dy),
        reason: '${shown[i]} shows below ${shown[i - 1]}',
      );
    }
  }

  testWidgets('composed toggle group items follow the toggles across moves', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final c = ToggleGroupController([], multiple: true);
    // A route builds its page once, so the toggles move in a plain tree.
    Future<void> render(List<String> keys) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkPrimitive(
          observer: registry,
          definition: toggleGroupPrimitive,
          options: ToggleGroupOptions(controller: c),
          observationLabel: 'Format',
          builder: (_) => SdkPrimitivePart(
            slot: 'group',
            builder: (_) => Row(
              children: [
                for (final key in keys)
                  SdkToggle(
                    key: ValueKey(key),
                    value: key,
                    disabled: key == 'Underline',
                    child: Text(key),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await render(['Bold', 'Italic', 'Underline']);
    await tester.pumpAndSettle();
    expect(labels(registry, 'Format'), ['Bold', 'Italic', 'Underline']);
    await render(['Underline', 'Bold', 'Italic']);
    await tester.pumpAndSettle();
    expect(labels(registry, 'Format'), ['Underline', 'Bold', 'Italic']);
    expect(registry.query(within: 'Format').single.items.first.disabled, true);
    await render(['Italic', 'Underline', 'Bold']);
    await tester.pumpAndSettle();
    expect(labels(registry, 'Format'), ['Italic', 'Underline', 'Bold']);
    expect(
      (await registry.act([
        AgentStep('Format', 'setValue', [
          ['Bold', 'Italic'],
        ]),
      ])).status,
      AgentStatus.completed,
    );
    expect(c.value, ['Italic', 'Bold']);
  });

  testWidgets('select items follow its shown options and groups', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final c = SelectController(const [
      SelectOption('ber', 'Berlin', group: 'Europe'),
      SelectOption('par', 'Paris', group: 'Europe'),
      SelectOption('tok', 'Tokyo', group: 'Asia'),
      SelectOption('lis', 'Lisbon', group: 'Europe'),
    ]);
    await tester.pumpWidget(
      page(
        registry,
        SdkSelect(
          label: 'City',
          controller: c,
          triggerBuilder: (_, _, _) => const Text('Choose'),
          optionBuilder: (option, _, _) => Text(option.label),
        ),
      ),
    );
    c.open();
    await tester.pumpAndSettle();
    final shown = labels(registry, 'City');
    expect(shown, ['Berlin', 'Paris', 'Tokyo', 'Lisbon']);
    expectShownTopToBottom(tester, shown);
  });

  testWidgets('combobox items follow its shown options', (tester) async {
    final registry = ObservationRegistry();
    final c = ComboboxController(const [
      SelectOption('mango', 'Mango'),
      SelectOption('apple', 'Apple'),
      SelectOption('kiwi', 'Kiwi'),
    ]);
    await tester.pumpWidget(
      page(registry, SdkCombobox(label: 'Fruit', controller: c)),
    );
    c.show();
    await tester.pumpAndSettle();
    final shown = labels(registry, 'Fruit');
    expect(shown, ['Mango', 'Apple', 'Kiwi']);
    expectShownTopToBottom(tester, shown);
  });

  testWidgets('menu items follow its shown entries', (tester) async {
    final registry = ObservationRegistry();
    final c = SdkMenuController(const [
      MenuEntry('rename', 'Rename'),
      MenuEntry('gap', '', kind: MenuEntryKind.separator),
      MenuEntry('archive', 'Archive'),
      MenuEntry('delete', 'Delete', disabled: true),
    ]);
    await tester.pumpWidget(
      page(registry, SdkMenu(label: 'File actions', controller: c)),
    );
    c.setOpen(true);
    await tester.pumpAndSettle();
    final shown = labels(registry, 'File actions');
    expect(shown, ['Rename', 'Archive', 'Delete']);
    expectShownTopToBottom(tester, shown);
  });

  testWidgets('command items follow its shown results, grouped and ranked', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final c = CommandController(const [
      CommandItem('new', 'New file', group: 'File'),
      CommandItem('theme', 'Toggle theme'),
      CommandItem('save', 'Save file', group: 'File'),
      CommandItem('help', 'Open help', group: 'Help'),
      CommandItem('close', 'Close file', group: 'File'),
    ]);
    await tester.pumpWidget(
      page(registry, SdkCommand(label: 'Tools', controller: c)),
    );
    await tester.pumpAndSettle();
    final shown = labels(registry, 'Tools');
    expect(shown, [
      'New file',
      'Save file',
      'Close file',
      'Toggle theme',
      'Open help',
    ]);
    expectShownTopToBottom(tester, shown);
    c.search('file');
    await tester.pumpAndSettle();
    expectShownTopToBottom(tester, labels(registry, 'Tools'));
  });

  testWidgets('navigation menu items follow its shown triggers', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final c = NavigationMenuController(const [
      NavigationItem('products', 'Products'),
      NavigationItem('pricing', 'Pricing', href: '#pricing'),
      NavigationItem('docs', 'Docs'),
    ]);
    await tester.pumpWidget(
      page(
        registry,
        SdkNavigationMenu(label: 'Main', controller: c, onNavigate: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(labels(registry, 'Main'), ['Products', 'Docs']);
    expect(
      tester.getTopLeft(find.text('Docs')).dx,
      greaterThan(tester.getTopLeft(find.text('Products')).dx),
    );
  });
}
