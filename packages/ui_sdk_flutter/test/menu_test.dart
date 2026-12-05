import 'dart:ui'
    show SemanticsRole, ViewFocusEvent, ViewFocusState, ViewFocusDirection;

import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'closing returns to the previous input and preserves focus moved by a menu action',
    (tester) async {
      final initial = FocusNode(), next = FocusNode();
      final c = SdkMenuController(
        const [MenuEntry('edit', 'Edit')],
        onAction: (_) {
          next.requestFocus();
        },
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Focus(focusNode: initial, child: const Text('Initial')),
                  Focus(focusNode: next, child: const Text('Next')),
                  SdkMenu(label: 'Tools', controller: c),
                ],
              ),
            ),
          ),
        ),
      );
      initial.requestFocus();
      await tester.pumpAndSettle();
      final result = c.show();
      await tester.pumpAndSettle();
      expect(initial.hasFocus, isFalse);
      c.close();
      await tester.pumpAndSettle();
      await result;
      expect(initial.hasPrimaryFocus, isTrue);
      await tester.tap(find.text('Tools'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(c.open, isFalse);
      expect(next.hasPrimaryFocus, isTrue);
      await tester.pumpWidget(const SizedBox());
      initial.dispose();
      next.dispose();
      c.dispose();
    },
  );

  testWidgets(
    'a controller can open without taking focus and refocus the same menu',
    (tester) async {
      final c = SdkMenuController(const [
        MenuEntry('one', 'First'),
        MenuEntry('two', 'Last'),
      ]);
      final editor = FocusNode();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Focus(focusNode: editor, child: const Text('Editor')),
                  SdkMenu(label: 'Commands', controller: c),
                ],
              ),
            ),
          ),
        ),
      );
      editor.requestFocus();
      await tester.pumpAndSettle();
      final result = c.show(focus: MenuFocus.none);
      await tester.pumpAndSettle();
      expect(editor.hasPrimaryFocus, isTrue);
      expect(c.active, isNull);
      expect(c.show(focus: MenuFocus.last), same(result));
      await tester.pumpAndSettle();
      expect(editor.hasFocus, isFalse);
      expect(c.active, 'two');
      c.show(focus: MenuFocus.popup);
      await tester.pumpAndSettle();
      expect(c.active, 'two');
      c.show();
      await tester.pumpAndSettle();
      expect(c.active, 'one');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect((await result).reason, MenuReason.escape);
      await tester.pumpWidget(const SizedBox());
      editor.dispose();
      c.dispose();
    },
  );

  testWidgets(
    'a menu action settles show and removing the surface settles the next opening',
    (tester) async {
      final c = SdkMenuController(const [MenuEntry('run', 'Run')]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkMenu(label: 'Tools', controller: c),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final first = c.show();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await first, (
        reason: MenuReason.item,
        source: ChangeSource.keyboard,
        value: null,
      ));
      final next = c.show();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      expect((await next).reason, MenuReason.unmount);
      c.dispose();
    },
  );
  testWidgets(
    'losing the menu window requests one close while waiting for the owner',
    (tester) async {
      final reasons = <MenuReason>[];
      final c = SdkMenuController(
        const [MenuEntry('one', 'One')],
        controlledOpen: true,
        onOpenChange: (e) => reasons.add(e.reason),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkMenu(label: 'Tools', controller: c),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      void blur(int id) => tester.binding.handleViewFocusChanged(
        ViewFocusEvent(
          viewId: id,
          state: ViewFocusState.unfocused,
          direction: ViewFocusDirection.undefined,
        ),
      );
      blur(tester.view.viewId + 1);
      expect(reasons, isEmpty);
      blur(tester.view.viewId);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      expect(reasons, [MenuReason.windowBlur]);
      expect(c.open, isTrue);
      c.syncOpen(false);
      await tester.pumpAndSettle();
      expect(find.text('One'), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    },
  );

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.stylus]) {
    testWidgets(
      'a ${kind.name} trigger press opens immediately and a held release selects',
      (tester) async {
        final calls = <String>[], sources = <ChangeSource>[];
        final c = SdkMenuController(
          const [MenuEntry('run', 'Run')],
          onActionWithDetails: (id, details) {
            calls.add(id);
            expect(details.input.event, isA<PointerUpEvent>());
            sources.add(details.source);
          },
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SdkMenu(label: 'Tools', controller: c),
                    const SizedBox(width: 50),
                    SdkMenuTrigger(
                      controller: c,
                      payload: 'second',
                      child: const Text('More'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final gesture = await tester.createGesture(kind: kind);
        await gesture.down(tester.getCenter(find.text('Tools')));
        await tester.pumpAndSettle();
        expect(c.open, isTrue);
        expect(c.active, isNull);
        await gesture.up(timeStamp: const Duration(milliseconds: 25));
        await tester.pumpAndSettle();
        expect(c.open, isTrue);
        expect(calls, isEmpty);
        await gesture.down(
          tester.getCenter(find.text('More')),
          timeStamp: const Duration(seconds: 1),
        );
        await tester.pumpAndSettle();
        expect(c.payload, 'second');
        await gesture.moveTo(
          tester.getCenter(find.text('Run')),
          timeStamp: const Duration(milliseconds: 1190),
        );
        await gesture.up(timeStamp: const Duration(milliseconds: 1200));
        await tester.pumpAndSettle();
        expect(calls, ['run']);
        expect(sources, [
          kind == PointerDeviceKind.mouse
              ? ChangeSource.mouse
              : ChangeSource.pen,
        ]);
        expect(c.open, isFalse);
        await gesture.removePointer();
      },
    );
  }

  for (final presentation in [
    PopupPresentation.popover,
    PopupPresentation.sheet,
  ]) {
    testWidgets(
      'kept ${presentation.name} menu preserves custom state across close and reopen',
      (tester) async {
        final c = SdkMenuController(const [
          MenuEntry('draft', 'Draft'),
          MenuEntry(
            'sub',
            'Options',
            kind: MenuEntryKind.submenu,
            children: [MenuEntry('child', 'Option')],
          ),
        ]);
        final focus = FocusNode();
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Center(
                child: SdkMenu(
                  label: 'Tools',
                  controller: c,
                  presentation: presentation,
                  keepMounted: true,
                  itemBuilder: (entry, _, _) => entry.id == 'draft'
                      ? Focus(focusNode: focus, child: const Text('Draft'))
                      : Text(entry.label),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final all = find.text('Draft', skipOffstage: false);
        final element = tester.element(all);
        expect(find.text('Draft'), findsNothing);
        expect(focus.canRequestFocus, isFalse);
        await tester.tap(find.text('Tools'));
        await tester.pumpAndSettle();
        expect(tester.element(find.text('Draft')), same(element));
        await tester.tap(find.text('Options'));
        await tester.pumpAndSettle();
        expect(c.path, ['sub']);
        expect(find.text('Option'), findsOneWidget);
        expect(tester.element(all), same(element));
        expect(
          focus.canRequestFocus,
          presentation == PopupPresentation.popover,
        );
        c.back();
        await tester.pumpAndSettle();
        focus.requestFocus();
        await tester.pump();
        expect(focus.hasFocus, isTrue);
        c.setOpen(false);
        await tester.pumpAndSettle();
        expect(find.text('Draft'), findsNothing);
        expect(focus.canRequestFocus, isFalse);
        expect(focus.hasFocus, isFalse);
        expect(tester.element(all), same(element));
        await tester.tap(find.text('Tools'));
        await tester.pumpAndSettle();
        expect(tester.element(find.text('Draft')), same(element));
        await tester.pumpWidget(const SizedBox());
        focus.dispose();
        c.dispose();
      },
    );
  }

  testWidgets(
    'a hovering pointer can highlight a sheet row without opening its submenu',
    (tester) async {
      final c = SdkMenuController(const [
        MenuEntry('a', 'Alpha'),
        MenuEntry(
          'more',
          'More',
          kind: MenuEntryKind.submenu,
          children: [MenuEntry('b', 'Beta')],
        ),
      ]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkMenu(
                label: 'Commands',
                controller: c,
                presentation: PopupPresentation.sheet,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Commands'));
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await mouse.moveTo(tester.getCenter(find.text('More')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(c.active, 'more');
      expect(c.path, isEmpty);
      await mouse.removePointer();
    },
  );
  for (final keep in [false, true]) {
    testWidgets(
      'menu indicator follows radio selection with keepMounted=$keep',
      (tester) async {
        final c = SdkMenuController(const [
          MenuRadioGroup(
            'size',
            'Size',
            initialValue: 'small',
            children: [
              MenuEntry('small', 'Small', kind: MenuEntryKind.radio),
              MenuEntry('large', 'Large', kind: MenuEntryKind.radio),
            ],
          ),
          MenuEntry('action', 'Action'),
        ]);
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Center(
                child: SdkMenu(
                  label: 'Tools',
                  controller: c,
                  keepIndicatorMounted: keep,
                  indicatorBuilder: (entry, checked) =>
                      Text('${entry.id} $checked'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Tools'));
        await tester.pumpAndSettle();
        expect(find.text('action false'), findsNothing);
        expect(find.text('small true'), findsOneWidget);
        final before = tester.element(find.text('small true'));
        expect(find.text('large false'), keep ? findsOneWidget : findsNothing);
        await tester.tap(find.text('Large'));
        await tester.pumpAndSettle();
        expect(find.text('large true'), findsOneWidget);
        expect(find.bySemanticsLabel('large true'), findsNothing);
        if (keep) {
          expect(tester.element(find.text('small false')), same(before));
        } else {
          expect(find.text('small false'), findsNothing);
        }
      },
    );
  }

  testWidgets('radio menu semantics follow the app supplied group value', (
    tester,
  ) async {
    const row = MenuEntry(
      'small',
      'Small',
      kind: MenuEntryKind.radio,
      closeOnSelect: false,
    );
    MenuRadioGroup group(String? value) => MenuRadioGroup(
      'size',
      'Size',
      controlled: true,
      value: value,
      children: const [row],
    );
    final values = <String>[];
    final c = SdkMenuController([
      group(null),
    ], onRadioChange: (_, e) => values.add(e.value));
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Center(
            child: SdkMenu(label: 'Commands', controller: c),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Commands'));
    await tester.pumpAndSettle();
    bool? checked() => tester
        .widget<Semantics>(
          find.byWidgetPredicate(
            (w) =>
                w is Semantics &&
                w.properties.role == SemanticsRole.menuItemRadio,
          ),
        )
        .properties
        .checked;
    expect(checked(), isFalse);
    await tester.tap(find.text('Small'));
    await tester.pumpAndSettle();
    expect(values, ['small']);
    expect(checked(), isFalse);
    c.replaceEntries([group('small')]);
    await tester.pump();
    expect(checked(), isTrue);
  });

  testWidgets(
    'group labels name a semantic container and keyboard navigation skips them',
    (tester) async {
      final c = SdkMenuController(const [
        MenuEntry(
          'files',
          'File actions',
          kind: MenuEntryKind.group,
          children: [MenuEntry('new', 'New'), MenuEntry('save', 'Save')],
        ),
      ]);
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkMenu(label: 'Commands', controller: c),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Commands'));
      await tester.pumpAndSettle();
      expect(find.text('File actions'), findsOneWidget);
      expect(find.bySemanticsLabel('File actions'), findsOneWidget);
      expect(c.active, 'new');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      expect(c.active, 'save');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(c.open, isFalse);
      semantics.dispose();
    },
  );

  testWidgets('disabled menu triggers may receive focus without activating', (
    tester,
  ) async {
    final c = SdkMenuController(const [MenuEntry('item', 'Item')]);
    final focusable = ValueNotifier(false);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => ValueListenableBuilder<bool>(
            valueListenable: focusable,
            builder: (_, allow, _) => Column(
              children: [
                SdkMenu(
                  label: 'Tools',
                  controller: c,
                  disabled: true,
                  focusableWhenDisabled: allow,
                ),
                SdkMenuTrigger(
                  controller: c,
                  disabled: true,
                  focusableWhenDisabled: allow,
                  child: const Text('More'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    FocusNode focus(String label) => Focus.of(tester.element(find.text(label)));
    for (final label in ['Tools', 'More']) {
      expect(focus(label).canRequestFocus, isFalse);
    }
    focusable.value = true;
    await tester.pumpAndSettle();
    for (final label in ['Tools', 'More']) {
      focus(label).requestFocus();
      await tester.pump();
      expect(focus(label).hasPrimaryFocus, isTrue);
      for (final key in [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.enter,
      ]) {
        await tester.sendKeyEvent(key);
        expect(c.open, isFalse);
      }
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(c.open, isFalse);
    }
    await tester.pumpWidget(const SizedBox());
    c.dispose();
    focusable.dispose();
  });

  testWidgets(
    'primary and detached menu trigger shortcuts toggle with the opener payload',
    (tester) async {
      final events = <MenuReason>[];
      final c = SdkMenuController(const [
        MenuEntry('one', 'One'),
      ], onOpenChange: (event) => events.add(event.reason));
      var shortcut = 'ctrl+d', disabled = false, root = true;
      late StateSetter update;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return Column(
                  children: [
                    if (root)
                      SdkMenu(
                        label: 'Commands',
                        controller: c,
                        triggerShortcut: 'ctrl+p',
                        payload: 'primary',
                        modality: MenuModality.modal,
                      ),
                    SdkMenuTrigger(
                      controller: c,
                      shortcut: shortcut,
                      payload: 'detached',
                      disabled: disabled,
                      child: const Text('More'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
      }

      await press(LogicalKeyboardKey.keyP);
      expect(c.payload, 'primary');
      expect(c.active, 'one');
      await press(LogicalKeyboardKey.keyP);
      expect(c.open, isFalse);
      await press(LogicalKeyboardKey.keyD);
      expect(c.payload, 'detached');
      await press(LogicalKeyboardKey.keyD);
      expect(c.open, isFalse);
      update(() => shortcut = 'ctrl+m');
      await tester.pumpAndSettle();
      await press(LogicalKeyboardKey.keyD);
      expect(c.open, isFalse);
      update(() => disabled = true);
      await tester.pumpAndSettle();
      await press(LogicalKeyboardKey.keyM);
      update(() {
        disabled = false;
        root = false;
      });
      await tester.pumpAndSettle();
      await press(LogicalKeyboardKey.keyM);
      expect(c.open, isFalse);
      expect(events, List.filled(4, MenuReason.shortcut));
    },
  );

  testWidgets('menu item shortcuts follow mounted triggers across routes', (
    tester,
  ) async {
    final calls = <String>[];
    final menu = SdkMenuController(const [
      MenuEntry(
        'tools',
        'Tools',
        kind: MenuEntryKind.submenu,
        children: [MenuEntry('save', 'Save', shortcut: 'ctrl+s')],
      ),
    ], onAction: calls.add);
    final nav = GlobalKey<NavigatorState>();
    final attached = ValueNotifier(false);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        navigatorKey: nav,
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Center(
            child: SdkMenu(label: 'Commands', controller: menu),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> press() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
    }

    await press();
    expect(menu.open, isFalse);
    expect(calls, ['save']);
    nav.currentState!.push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => ValueListenableBuilder<bool>(
          valueListenable: attached,
          builder: (_, present, _) => present
              ? Center(
                  child: SdkMenuTrigger(
                    controller: menu,
                    child: const Text('More'),
                  ),
                )
              : const SizedBox(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await press();
    expect(calls, ['save']);
    attached.value = true;
    await tester.pumpAndSettle();
    await press();
    attached.value = false;
    await tester.pumpAndSettle();
    await press();
    expect(calls, ['save', 'save']);
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    await press();
    await tester.pumpWidget(const SizedBox());
    await press();
    expect(calls, ['save', 'save', 'save']);
    attached.dispose();
    menu.dispose();
  });

  testWidgets(
    'open modal menu handles an opted-out shortcut with a visible hint',
    (tester) async {
      final calls = <String>[];
      final c = SdkMenuController(
        const [MenuEntry('save', 'Save', shortcut: 'ctrl+s')],
        itemShortcuts: false,
        onAction: calls.add,
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkMenu(
                label: 'Commands',
                controller: c,
                modality: MenuModality.modal,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> press() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
      }

      await press();
      expect(calls, isEmpty);
      await tester.tap(find.text('Commands'));
      await tester.pumpAndSettle();
      expect(find.text(formatShortcut('ctrl+s', apple: false)), findsOneWidget);
      await press();
      expect(c.open, isFalse);
      await press();
      expect(calls, ['save']);
      c.replaceEntries(const [MenuEntry('again', 'Again', shortcut: 'ctrl+s')]);
      c.itemShortcuts = true;
      await press();
      expect(calls, ['save', 'again']);
    },
  );

  testWidgets(
    'disabled menu commands stay in keyboard traversal without running',
    (tester) async {
      var calls = 0;
      final menu = SdkMenuController(const [
        MenuEntry('undo', 'Undo'),
        MenuEntry('divider', '', kind: MenuEntryKind.separator),
        MenuEntry('redo', 'Redo', disabled: true, kind: MenuEntryKind.checkbox),
        MenuEntry('next', 'Next'),
      ], onAction: (_) => calls++);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkMenu(label: 'Edit', controller: menu),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(menu.active, 'redo');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.tap(find.text('Redo'));
      await tester.pumpAndSettle();
      expect(menu.open, isTrue);
      expect(menu.checked(menu.items[2]), isFalse);
      expect(calls, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(menu.active, 'next');
    },
  );

  testWidgets(
    'a menubar trigger crossed on the way to the panel opens only after pointer rest',
    (tester) async {
      final bar = MenubarController([
        for (final name in ['File', 'Edit'])
          MenubarEntry(
            name,
            name,
            SdkMenuController([MenuEntry('item', '$name item')]),
          ),
      ]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkMenubar(label: 'Bar', controller: bar),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('File'));
      await tester.pumpAndSettle();
      final menu = tester.widget<SdkMenu>(
        find.byWidgetPredicate((w) => w is SdkMenu && w.label == 'File'),
      );
      final edge =
          tester.getTopLeft(find.byKey(menu.rootPanelKey!)) +
          const Offset(10, 0);
      MouseRegion region(String label) => tester.widget<MouseRegion>(
        find.byWidgetPredicate(
          (w) =>
              w is MouseRegion &&
              w.child is SdkMenu &&
              (w.child as SdkMenu).label == label,
        ),
      );
      final file = region('File'), edit = region('Edit');
      void cross() {
        file.onExit!(
          PointerExitEvent(
            kind: PointerDeviceKind.mouse,
            position: edge - const Offset(0, 30),
          ),
        );
        edit.onEnter!(
          PointerEnterEvent(
            kind: PointerDeviceKind.mouse,
            position: edge - const Offset(0, 20),
          ),
        );
      }

      cross();
      await tester.pump(const Duration(milliseconds: 200));
      expect(bar.open, 'File');
      edit.onExit!(
        PointerExitEvent(kind: PointerDeviceKind.mouse, position: edge),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(bar.open, 'File');
      cross();
      await tester.pump(const Duration(milliseconds: 300));
      expect(bar.open, 'Edit');
      expect(bar.entries.last.menu.active, isNull);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect((bar.open, bar.entries.last.menu.active), ('Edit', null));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(bar.entries.last.menu.active, 'item');
      bar.dispose();
    },
  );

  testWidgets(
    'a disabled menubar trigger holds pointer switching until Escape or blur',
    (tester) async {
      final bar = MenubarController([
        for (final name in ['File', 'Help', 'View'])
          MenubarEntry(
            name,
            name,
            SdkMenuController([MenuEntry('item', '$name item')]),
            disabled: name == 'Help',
          ),
      ]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkMenubar(label: 'Bar', controller: bar),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      Future<void> point(String name) async {
        await mouse.moveTo(tester.getCenter(find.text(name)));
        await tester.pumpAndSettle();
      }

      await point('View');
      expect(bar.open, isNull);
      await tester.tap(find.text('File'));
      await tester.pumpAndSettle();
      await point('Help');
      expect(bar.open, isNull);
      expect(
        Focus.of(tester.element(find.text('Help'))).hasPrimaryFocus,
        isTrue,
      );
      await point('View');
      expect(bar.open, 'View');
      await point('Help');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await point('File');
      expect(bar.open, isNull);
      await mouse.removePointer();
      bar.dispose();
    },
  );

  testWidgets(
    'agent opening uses only an enabled trigger and keeps its payload',
    (tester) async {
      final registry = ObservationRegistry();
      Object? chosen;
      late final SdkMenuController c;
      c = SdkMenuController(const [
        MenuEntry('save', 'Save'),
      ], onAction: (_) => chosen = c.payload);
      String? panelName;
      var enableDetached = false;
      late StateSetter update;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => SdkObservationScope(
              registry: registry,
              child: StatefulBuilder(
                builder: (_, setState) {
                  update = setState;
                  return Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SdkMenu(
                          label: 'Tools',
                          disabled: true,
                          controller: c,
                          contentLabel: (_) => panelName,
                        ),
                        const SizedBox(width: 80),
                        SdkMenuTrigger(
                          controller: c,
                          disabled: !enableDetached,
                          payload: 'detached',
                          child: const Text('Detached'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final open = AgentStep('Tools', 'setOpen', [true]);
      final press = AgentStep('Tools', 'press', ['Save']);
      for (final step in [open, press]) {
        expect((await registry.act([step])).status, AgentStatus.refused);
        expect(c.open, false);
        expect(chosen, isNull);
      }
      update(() => enableDetached = true);
      await tester.pumpAndSettle();
      expect((await registry.act([open])).status, AgentStatus.completed);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Save')).dx,
        closeTo(tester.getTopLeft(find.text('Detached')).dx, 8),
      );
      final panel = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.role == SemanticsRole.menu,
      );
      String? name() => tester.widget<Semantics>(panel).properties.label;
      expect(name(), 'Detached');
      update(() => panelName = 'Row actions');
      await tester.pumpAndSettle();
      expect(name(), 'Row actions');
      update(() => panelName = null);
      await tester.pumpAndSettle();
      expect(name(), 'Detached');
      expect((await registry.act([press])).status, AgentStatus.completed);
      expect(chosen, 'detached');
    },
  );

  testWidgets(
    'menu areas place a decorative arrow and return focus to the configured node',
    (tester) async {
      final c = SdkMenuController(const [MenuEntry('save', 'Save report')]);
      final finalFocus = FocusNode();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Focus(
                    focusNode: finalFocus,
                    child: const Text('Return here'),
                  ),
                  SdkMenu(
                    label: 'Tools',
                    controller: c,
                    side: PopupSide.right,
                    gap: 12,
                    arrowBuilder: (_) => const Text('Arrow'),
                    itemBuilder: (item, _, __) =>
                        Text(item.label.toUpperCase()),
                    finalFocus: finalFocus,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Tools'));
      await tester.pumpAndSettle();
      final content = tester.getRect(find.text('SAVE REPORT'));
      expect(
        content.left,
        closeTo(tester.getRect(find.text('Tools')).right + 12, 1),
      );
      expect(tester.getCenter(find.text('Arrow')).dx, closeTo(content.left, 1));
      expect(find.bySemanticsLabel('Arrow'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(c.open, false);
      expect(finalFocus.hasFocus, true);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
      finalFocus.dispose();
    },
  );

  testWidgets('modal menubar lets another menu trigger receive a tap', (
    tester,
  ) async {
    final first = SdkMenuController(const [MenuEntry('one', 'One')]);
    final second = SdkMenuController(const [MenuEntry('two', 'Two')]);
    final bar = MenubarController([
      MenubarEntry('first', 'First', first, shortcut: 'ctrl+f'),
      MenubarEntry('second', 'Second', second),
    ], modality: MenuModality.modal);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkMenubar(label: 'Bar', controller: bar),
          ),
        ),
      ),
    );
    await tester.tap(find.text('First'));
    await tester.pumpAndSettle();
    expect(first.open, true);
    await tester.tap(find.text('Second'));
    await tester.pumpAndSettle();
    expect((first.open, second.open, bar.open), (false, true, 'second'));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect((first.open, second.open, bar.open), (true, false, 'first'));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(first.open, false);
  });

  testWidgets(
    'a detached anchor opens the menu at its own position with its payload',
    (tester) async {
      Object? chosen;
      final registry = ObservationRegistry();
      late final SdkMenuController c;
      c = SdkMenuController(
        const [
          MenuEntry(
            'files',
            'File commands',
            kind: MenuEntryKind.submenu,
            children: [MenuEntry('save', 'Save')],
          ),
        ],
        onAction: (_) {
          chosen = c.payload;
        },
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => SdkObservationScope(
              registry: registry,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SdkObservationRow(
                      label: 'Ada',
                      child: SdkMenu(
                        label: 'First',
                        payload: 'first',
                        controller: c,
                      ),
                    ),
                    const SizedBox(width: 80),
                    SdkObservationRow(
                      label: 'Bea',
                      child: SdkMenuTrigger(
                        controller: c,
                        payload: 'other',
                        child: const Text('Other'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      String? row() => registry.query(component: 'menu').single.row;
      expect(row(), isNull);
      await tester.tap(find.text('First'));
      await tester.pumpAndSettle();
      expect(row(), 'Ada');
      await tester.tap(find.text('File commands'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Other'));
      await tester.pumpAndSettle();
      expect(row(), 'Bea');
      expect(c.path, ['files']);
      expect(c.active, 'save');
      expect(c.payload, 'other');
      expect(
        tester.getTopLeft(find.text('File commands')).dx,
        closeTo(tester.getTopLeft(find.text('Other')).dx, 8),
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(chosen, 'other');
      expect(row(), isNull);
    },
  );

  testWidgets('menu placement uses a separate widget or virtual rectangle', (
    tester,
  ) async {
    final target = GlobalKey();
    final c = SdkMenuController(const [MenuEntry('run', 'Run')]);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Stack(
            children: [
              Positioned(
                left: 45,
                top: 50,
                child: SizedBox(key: target, width: 25, height: 20),
              ),
              Center(
                child: SdkMenu(
                  label: 'Actions',
                  controller: c,
                  anchorKey: target,
                ),
              ),
              Align(
                alignment: Alignment.bottomRight,
                child: SdkMenuTrigger(
                  controller: c,
                  payload: 'opener',
                  child: const Text('Open'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Run')), const Offset(45, 70));
    final opener = c.activeTrigger;
    c.show(
      payload: 'selection',
      anchor: (x: 120, y: 70, width: 25, height: 15),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Run')), const Offset(120, 85));
    expect(c.activeTrigger, same(opener));
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();
    expect(c.open, isFalse);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets(
    'secondary click places a menu at the pointer and opens an adjacent submenu',
    (tester) async {
      final c = SdkMenuController(const [
        MenuEntry(
          'more',
          'More',
          kind: MenuEntryKind.submenu,
          children: [MenuEntry('save', 'Save')],
        ),
      ]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkMenu(
                label: 'Actions',
                controller: c,
                contextTrigger: true,
              ),
            ),
          ),
        ),
      );
      final point =
          tester.getTopLeft(find.text('Actions')) + const Offset(3, 4);
      await tester.tapAt(
        point,
        buttons: kSecondaryMouseButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('More')), point);
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Save')),
        tester.getTopRight(find.text('More')),
      );
    },
  );

  testWidgets(
    'menubar opens an overlay and switches to another menu with arrows',
    (tester) async {
      final a = SdkMenuController(const [
            MenuEntry(
              'check',
              'Pin',
              kind: MenuEntryKind.checkbox,
              closeOnSelect: false,
            ),
          ]),
          b = SdkMenuController(const [MenuEntry('help', 'Help topics')]);
      final bar = MenubarController([
        MenubarEntry('file', 'File', a),
        MenubarEntry('help', 'Help', b),
      ]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkMenubar(label: 'Actions', controller: bar),
            ),
          ),
        ),
      );
      await tester.tap(find.text('File'));
      await tester.pumpAndSettle();
      expect(find.text('Pin'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(a.checked(a.entries.first), true);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('Help topics'), findsOneWidget);
      expect(a.open, false);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(b.open, false);
      await tester.pumpWidget(const SizedBox());
      bar.dispose();
    },
  );

  testWidgets(
    'a menu closes with reason unmount when the trigger holding it open leaves',
    (tester) async {
      final c = SdkMenuController(const [MenuEntry('run', 'Run')]);
      final shown = ValueNotifier(true);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => ValueListenableBuilder<bool>(
              valueListenable: shown,
              builder: (_, show, _) => Column(
                children: [
                  SdkMenu(label: 'Tools', controller: c),
                  if (show)
                    SdkMenuTrigger(
                      controller: c,
                      payload: 'row',
                      child: const Text('More'),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(c.open, isTrue);
      shown.value = false;
      // The menu waits a task in case the trigger mounts again.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect(c.open, isFalse);
      expect(c.closeReason, MenuReason.unmount);
      await tester.pumpAndSettle();
    },
  );
}
