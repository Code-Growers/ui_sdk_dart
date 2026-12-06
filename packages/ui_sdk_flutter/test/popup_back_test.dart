import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

// Port of upstream ae79760a (close popups on Android back) for the Flutter
// popups that render their own overlay: route Back closes the open popup with
// the `back` reason and leaves the route, and a second Back pops the route.
void main() {
  Future<GlobalKey<NavigatorState>> pump(
    WidgetTester tester,
    Widget Function() child,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        navigatorKey: nav,
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => const Text('Home'),
        ),
      ),
    );
    nav.currentState!.push(
      PageRouteBuilder<void>(pageBuilder: (_, _, _) => Center(child: child())),
    );
    await tester.pumpAndSettle();
    return nav;
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('Back closes an open menu, then pops the route', (tester) async {
    final reasons = <MenuReason>[];
    final c = SdkMenuController(
      const [MenuEntry('edit', 'Edit')],
      onOpenChange: (change) {
        if (!change.value) reasons.add(change.reason);
      },
    );
    await pump(tester, () => SdkMenu(label: 'Tools', controller: c));
    c.show();
    await tester.pumpAndSettle();
    expect(c.open, isTrue);
    await back(tester);
    expect(c.open, isFalse);
    expect(reasons, [MenuReason.back]);
    expect(find.text('Home'), findsNothing);
    await back(tester);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('Back closes an open submenu before its menu', (tester) async {
    final c = SdkMenuController(const [
      MenuEntry(
        'more',
        'More',
        kind: MenuEntryKind.submenu,
        children: [MenuEntry('copy', 'Copy')],
      ),
    ]);
    await pump(tester, () => SdkMenu(label: 'Tools', controller: c));
    c.show();
    await tester.pumpAndSettle();
    expect(c.enter('more'), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    await back(tester);
    expect(find.text('Copy'), findsNothing);
    expect(c.open, isTrue);
    await back(tester);
    expect(c.open, isFalse);
  });

  testWidgets('Back closes an open select, then pops the route', (
    tester,
  ) async {
    final reasons = <PopupReason>[];
    final c = SelectController(
      const [SelectOption('a', 'Apple')],
      onOpenChange: (change) {
        if (!change.value) reasons.add(change.reason);
      },
    );
    await pump(
      tester,
      () => SdkSelect(
        label: 'Fruit',
        controller: c,
        triggerBuilder: (_, _, _) => const Text('Choose'),
        optionBuilder: (o, _, _) => Text(o.label),
      ),
    );
    c.open();
    await tester.pumpAndSettle();
    expect(c.isOpen, isTrue);
    await back(tester);
    expect(c.isOpen, isFalse);
    expect(reasons, [PopupReason.back]);
    expect(find.text('Home'), findsNothing);
    await back(tester);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('Back on a select that is not dismissible reports an attempt', (
    tester,
  ) async {
    final attempts = <PopupReason>[];
    final c = SelectController(
      const [SelectOption('a', 'Apple')],
      dismissible: false,
      onDismissAttempt: attempts.add,
    );
    await pump(
      tester,
      () => SdkSelect(
        label: 'Fruit',
        controller: c,
        triggerBuilder: (_, _, _) => const Text('Choose'),
        optionBuilder: (o, _, _) => Text(o.label),
      ),
    );
    c.open();
    await tester.pumpAndSettle();
    await back(tester);
    expect(c.isOpen, isTrue);
    expect(attempts, [PopupReason.back]);
    expect(find.text('Home'), findsNothing);
  });

  testWidgets('Back closes an open combobox, then pops the route', (
    tester,
  ) async {
    final reasons = <SuggestionReason>[];
    final c = ComboboxController(
      const [SelectOption('jp', 'Japan')],
      onOpenChange: (change) {
        if (!change.value) reasons.add(change.reason);
      },
    );
    await pump(tester, () => SdkCombobox(controller: c, label: 'Country'));
    c.show();
    await tester.pumpAndSettle();
    expect(c.isOpen, isTrue);
    await back(tester);
    expect(c.isOpen, isFalse);
    expect(reasons, [SuggestionReason.back]);
    expect(find.text('Home'), findsNothing);
    await back(tester);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('Back closes an open date picker, then pops the route', (
    tester,
  ) async {
    final reasons = <DatePopupReason>[];
    final c = DatePickerController(
      today: DateTime.utc(2026, 1, 15),
      onOpenChange: (change) {
        if (!change.value) reasons.add(change.reason);
      },
    );
    await pump(tester, () => SdkDatePicker(label: 'Day', controller: c));
    c.setOpen(true);
    await tester.pumpAndSettle();
    expect(c.isOpen, isTrue);
    await back(tester);
    expect(c.isOpen, isFalse);
    expect(reasons, [DatePopupReason.back]);
    expect(find.text('Home'), findsNothing);
    await back(tester);
    expect(find.text('Home'), findsOneWidget);
  });
}
