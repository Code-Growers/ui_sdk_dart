import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

Widget app(WidgetBuilder builder) => WidgetsApp(
  color: const Color(0xffffffff),
  onGenerateRoute: (_) =>
      PageRouteBuilder<void>(pageBuilder: (context, _, _) => builder(context)),
);

void main() {
  // Upstream's dialog-covered-close-focus.test.tsx.
  for (final modal in [true, false]) {
    testWidgets(
      'a dialog the owner closes keeps focus in one opened over it (modal: $modal)',
      (tester) async {
        final form = DialogController<void, void>(controlledOpen: false);
        final confirm = DialogController<void, void>(controlledOpen: false);
        final page = FocusNode(), code = FocusNode();
        addTearDown(page.dispose);
        addTearDown(code.dispose);
        await tester.pumpWidget(
          app(
            (_) => Column(
              children: [
                Focus(focusNode: page, child: const Text('Page')),
                SdkDialog<void, void>(
                  title: 'Form',
                  controller: form,
                  finalFocus: page,
                  content: (_) => const Text('Fields'),
                ),
                SdkDialog<void, void>(
                  title: 'Confirm',
                  modal: modal,
                  controller: confirm,
                  content: (_) =>
                      Focus(focusNode: code, child: const Text('Code')),
                ),
              ],
            ),
          ),
        );
        page.requestFocus();
        await tester.pump();
        form.syncOpen(true);
        await tester.pumpAndSettle();
        confirm.syncOpen(true);
        await tester.pumpAndSettle();
        code.requestFocus();
        await tester.pump();
        expect(code.hasPrimaryFocus, isTrue);
        form.syncOpen(false);
        await tester.pumpAndSettle();
        expect(code.hasPrimaryFocus, isTrue);
        confirm.syncOpen(false);
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets(
    'a dialog the owner closes leaves focus in a menu opened over it',
    (tester) async {
      final form = DialogController<void, void>(controlledOpen: false);
      final menu = SdkMenuController(const [
        MenuEntry('one', 'One'),
        MenuEntry('two', 'Two'),
      ]);
      final page = FocusNode();
      addTearDown(page.dispose);
      await tester.pumpWidget(
        app(
          (_) => Column(
            children: [
              Focus(focusNode: page, child: const Text('Page')),
              SdkDialog<void, void>(
                title: 'Form',
                controller: form,
                finalFocus: page,
                content: (_) => const Text('Fields'),
              ),
              SdkMenu(label: 'More', controller: menu),
            ],
          ),
        ),
      );
      page.requestFocus();
      await tester.pump();
      form.syncOpen(true);
      await tester.pumpAndSettle();
      menu.setOpen(true);
      await tester.pumpAndSettle();
      final focused = FocusManager.instance.primaryFocus;
      expect(focused, isNot(page));
      form.syncOpen(false);
      await tester.pumpAndSettle();
      expect(menu.open, isTrue);
      expect(FocusManager.instance.primaryFocus, same(focused));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(menu.active, isNotNull);
      menu.setOpen(false);
      await tester.pumpAndSettle();
    },
  );

  testWidgets('a focused toast keeps its Escape from a trigger shortcut', (
    tester,
  ) async {
    final toaster = Toaster();
    final popover = PopoverController<void, void>();
    var opened = 0;
    popover.addListener(() => opened += popover.isOpen ? 1 : 0);
    toaster.show('Kept', persistent: true, dismissible: false);
    final gone = toaster.show('Gone', persistent: true);
    await tester.pumpWidget(
      app(
        (_) => Column(
          children: [
            SdkPopover<void, void>(
              controller: popover,
              trigger: 'Panel',
              triggerShortcut: 'Escape',
              label: 'Panel',
              content: (_) => const Text('Body'),
            ),
            SdkToastRegion(toaster: toaster, shortcut: LogicalKeyboardKey.f6),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.f6);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(toaster.entries.any((t) => t.id == gone), isFalse);
    expect(opened, 0);
    // A toast that can't be dismissed leaves the key to the shortcut.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(popover.isOpen, isTrue);
    popover.close();
    await tester.pumpAndSettle();
  });

  // Upstream's popup-press-focus-nested.test.ts: focus that content took
  // while the popover opened stays there.
  testWidgets('a pressed popover leaves focus its content already took', (
    tester,
  ) async {
    final popover = PopoverController<void, void>();
    final first = FocusNode(), second = FocusNode();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await tester.pumpWidget(
      app(
        (_) => Center(
          child: SdkPopover<void, void>(
            controller: popover,
            trigger: 'Open',
            label: 'Panel',
            content: (_) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Focus(focusNode: first, child: const Text('First')),
                Focus(
                  focusNode: second,
                  autofocus: true,
                  child: const Text('Second'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(second.hasPrimaryFocus, isTrue);
    popover.close();
    await tester.pumpAndSettle();
  });

  testWidgets('a pressed popover leaves focus in one nested in it', (
    tester,
  ) async {
    final popover = PopoverController<void, void>();
    final nested = PopoverController<void, void>();
    popover.addListener(() {
      if (popover.isOpen && !nested.isOpen) nested.open();
    });
    final inner = FocusNode();
    addTearDown(inner.dispose);
    await tester.pumpWidget(
      app(
        (_) => Center(
          child: SdkPopover<void, void>(
            controller: popover,
            trigger: 'Open',
            label: 'Panel',
            content: (_) => SdkPopover<void, void>(
              controller: nested,
              trigger: 'More',
              label: 'More',
              content: (_) =>
                  Focus(focusNode: inner, child: const Text('Inner')),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(popover.isOpen, isTrue);
    expect(nested.isOpen, isTrue);
    expect(inner.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  // Upstream's fix for open-on-hover popovers: a tap's press moves them.
  testWidgets('a tap moves an open-on-hover popover to another trigger', (
    tester,
  ) async {
    final c = PopoverController<String, void>(
      openOnHover: true,
      delay: Duration.zero,
    );
    await tester.pumpWidget(
      app(
        (_) => Row(
          children: [
            SdkPopover<String, void>(
              controller: c,
              trigger: 'One',
              payload: 'one',
              label: 'Preview',
              content: (value) => Text('Shows $value'),
            ),
            const SizedBox(width: 200),
            SdkPopoverTrigger<String, void>(
              controller: c,
              payload: 'two',
              child: const Text('Two'),
            ),
          ],
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(find.text('One')));
    await tester.pumpAndSettle();
    expect(find.text('Shows one'), findsOneWidget);
    await tester.tap(find.text('Two'));
    await tester.pumpAndSettle();
    expect(find.text('Shows two'), findsOneWidget);
    c.close();
    await mouse.removePointer();
    await tester.pumpAndSettle();
  });

  testWidgets('an open popover follows a new anchor at once', (tester) async {
    final c = PopoverController<void, void>();
    final left = GlobalKey(), right = GlobalKey();
    var anchor = left;
    late StateSetter update;
    await tester.pumpWidget(
      app(
        (_) => StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return Stack(
              children: [
                Positioned(
                  left: 100,
                  top: 40,
                  child: SizedBox(key: left, width: 20, height: 20),
                ),
                Positioned(
                  left: 400,
                  top: 40,
                  child: SizedBox(key: right, width: 20, height: 20),
                ),
                Positioned(
                  left: 0,
                  top: 200,
                  child: SdkPopover<void, void>(
                    controller: c,
                    trigger: 'Open',
                    label: 'Preview',
                    anchorKey: anchor,
                    content: (_) => const Text('Hi'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
    c.open();
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(find.text('Hi')).dx;
    update(() => anchor = right);
    await tester.pump();
    expect(tester.getTopLeft(find.text('Hi')).dx, before + 300);
    c.close();
    await tester.pumpAndSettle();
  });
}
