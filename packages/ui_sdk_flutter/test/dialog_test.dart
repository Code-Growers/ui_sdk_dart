import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('a retained viewport preserves its content across close', (
    tester,
  ) async {
    final controller = DialogController<void, void>();
    final editorController = TextEditingController(), editorFocus = FocusNode();
    addTearDown(editorController.dispose);
    addTearDown(editorFocus.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Center(
            child: SdkDialog<void, void>(
              title: 'Preview',
              trigger: 'Open',
              controller: controller,
              scrollViewport: true,
              keepMounted: true,
              content: (_) => SizedBox(
                width: 140,
                child: EditableText(
                  controller: editorController,
                  focusNode: editorFocus,
                  style: const TextStyle(color: Color(0xff000000)),
                  cursorColor: const Color(0xff000000),
                  backgroundCursorColor: const Color(0xff000000),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final editor = find.byType(EditableText);
    expect(editor, findsNothing);
    final before = tester.state(find.byType(EditableText, skipOffstage: false));
    controller.open();
    await tester.pumpAndSettle();
    expect(tester.state(editor), same(before));
    controller.close();
    await tester.pumpAndSettle();
    expect(editor, findsNothing);
    expect(
      tester.state(find.byType(EditableText, skipOffstage: false)),
      same(before),
    );
    controller.open();
    await tester.pumpAndSettle();
    expect(tester.state(editor), same(before));
  });

  testWidgets('a dialog viewport scrolls tall content', (tester) async {
    final c = DialogController<void, void>();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkDialog<void, void>(
            title: 'Preview',
            controller: c,
            scrollViewport: true,
            content: (_) => const SizedBox(
              width: 200,
              height: 1400,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Text('End'),
              ),
            ),
          ),
        ),
      ),
    );
    c.open();
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, greaterThan(0));
    c.close();
    await tester.pumpAndSettle();
    expect(find.byType(SingleChildScrollView), findsNothing);
  });

  for (final family in ['dialog', 'nonmodal dialog', 'drawer']) {
    testWidgets('$family can skip focus return on close and removal', (
      tester,
    ) async {
      final owner = DrawerController<void, void>(controlledOpen: false);
      final destination = FocusNode(), editor = FocusNode();
      addTearDown(destination.dispose);
      addTearDown(editor.dispose);
      var visible = true, returnFocus = true;
      late StateSetter rebuild;
      Widget content(void _) =>
          Focus(focusNode: editor, child: const Text('Editor'));
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => StatefulBuilder(
              builder: (_, setState) {
                rebuild = setState;
                return Column(
                  children: [
                    Focus(
                      focusNode: destination,
                      child: const Text('Destination'),
                    ),
                    if (visible && family == 'drawer')
                      SdkDrawer<void, void>(
                        trigger: 'Open',
                        controller: owner,
                        title: 'Preview',
                        initialFocus: editor,
                        finalFocus: destination,
                        returnFocus: returnFocus,
                        content: content,
                      )
                    else if (visible)
                      SdkDialog<void, void>(
                        controller: owner,
                        title: 'Preview',
                        modal: family == 'dialog',
                        initialFocus: editor,
                        finalFocus: destination,
                        returnFocus: returnFocus,
                        content: content,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      for (final remove in [false, true]) {
        owner.syncOpen(true);
        await tester.pumpAndSettle();
        expect(editor.hasPrimaryFocus, isTrue);
        if (remove) {
          rebuild(() => visible = false);
        } else {
          owner.syncOpen(false);
          rebuild(() => returnFocus = false);
        }
        await tester.pumpAndSettle();
        expect(destination.hasPrimaryFocus, isFalse);
      }
    });
  }
  for (final family in ['dialog', 'drawer']) {
    testWidgets(
      'closing a $family returns focus to the button that opened it, though a '
      'field took focus as it mounted',
      (tester) async {
        final c = DrawerController<void, void>();
        final opener = FocusNode(), goal = FocusNode();
        addTearDown(opener.dispose);
        addTearDown(goal.dispose);
        Widget content(void _) =>
            Focus(focusNode: goal, autofocus: true, child: const Text('Goal'));
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, __, ___) => Column(
                children: [
                  Focus(
                    focusNode: opener,
                    child: GestureDetector(
                      onTap: c.open,
                      child: const Text('Open from state'),
                    ),
                  ),
                  if (family == 'drawer')
                    SdkDrawer<void, void>(
                      controller: c,
                      title: 'Goals',
                      content: content,
                    )
                  else
                    SdkDialog<void, void>(
                      controller: c,
                      title: 'Goals',
                      content: content,
                    ),
                ],
              ),
            ),
          ),
        );
        for (final close in ['Escape', 'Close']) {
          opener.requestFocus();
          await tester.pump();
          await tester.tap(find.text('Open from state'));
          await tester.pumpAndSettle();
          expect(goal.hasPrimaryFocus, isTrue);
          if (close == 'Escape') {
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          } else {
            await tester.tap(find.text('Close'));
          }
          await tester.pumpAndSettle();
          expect(c.isOpen, isFalse);
          expect(opener.hasPrimaryFocus, isTrue, reason: close);
        }
      },
    );
  }
  for (final popover in [false, true]) {
    testWidgets(
      'an outside field keeps focus when a nonmodal popup closes (popover=$popover)',
      (tester) async {
        final c = PopoverController<void, void>(controlledOpen: false);
        final outside = FocusNode(),
            inside = FocusNode(),
            preferred = FocusNode();
        Widget editor(void _) =>
            Focus(focusNode: inside, child: const Text('Editor'));
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, __, ___) => Column(
                children: [
                  Focus(focusNode: outside, child: const Text('Outside field')),
                  Focus(
                    focusNode: preferred,
                    child: const Text('Preferred return'),
                  ),
                  if (popover)
                    SdkPopover<void, void>(
                      label: 'Preview',
                      trigger: 'Open',
                      controller: c,
                      initialFocusNode: inside,
                      finalFocusNode: preferred,
                      content: editor,
                    )
                  else
                    SdkDialog<void, void>(
                      title: 'Preview',
                      modal: false,
                      controller: c,
                      initialFocus: inside,
                      finalFocus: preferred,
                      content: editor,
                    ),
                ],
              ),
            ),
          ),
        );
        c.syncOpen(true);
        await tester.pumpAndSettle();
        expect(inside.hasPrimaryFocus, isTrue);
        outside.requestFocus();
        await tester.pumpAndSettle();
        expect(outside.hasPrimaryFocus, isTrue);
        c.syncOpen(false);
        await tester.pumpAndSettle();
        expect(outside.hasPrimaryFocus, isTrue);
        await tester.pumpWidget(const SizedBox());
        for (final node in [inside, outside, preferred]) {
          node.dispose();
        }
      },
    );
  }
  for (final drawer in [false, true]) {
    testWidgets(
      'keyboard opening can focus the panel itself (drawer=$drawer)',
      (tester) async {
        final c = DrawerController<void, void>();
        final editor = FocusNode();
        addTearDown(editor.dispose);
        Widget content(void _) => Focus(
          focusNode: editor,
          autofocus: true,
          child: const Text('Editor'),
        );
        for (final chosen in [false, true]) {
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xffffffff),
              home: drawer
                  ? SdkDrawer<void, void>(
                      title: 'Edit',
                      trigger: 'Open',
                      controller: c,
                      focusPanelOnOpen: true,
                      initialFocus: chosen ? editor : null,
                      content: content,
                    )
                  : SdkDialog<void, void>(
                      title: 'Edit',
                      trigger: 'Open',
                      controller: c,
                      focusPanelOnOpen: true,
                      initialFocus: chosen ? editor : null,
                      content: content,
                    ),
              pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
                settings: settings,
                pageBuilder: (context, _, _) => builder(context),
              ),
            ),
          );
          final trigger = Focus.of(tester.element(find.text('Open')));
          trigger.requestFocus();
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          final expected = chosen
              ? editor
              : Focus.of(tester.element(find.text('Edit')));
          expect(expected.hasPrimaryFocus, isTrue);
          c.close();
          await tester.pumpAndSettle();
          expect(trigger.hasPrimaryFocus, isTrue);
        }
      },
    );
  }
  for (final modal in [false, true]) {
    testWidgets(
      'a keyboard-opened dialog takes the first or autofocus control (modal=$modal)',
      (tester) async {
        final c = DialogController<void, void>();
        final first = FocusNode(), second = FocusNode();
        addTearDown(first.dispose);
        addTearDown(second.dispose);
        for (final autofocus in [false, true]) {
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xffffffff),
              home: SdkDialog<void, void>(
                title: 'Preview',
                trigger: 'Open',
                controller: c,
                modal: modal,
                content: (_) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Focus(focusNode: first, child: const Text('First')),
                    Focus(
                      focusNode: second,
                      autofocus: autofocus,
                      child: const Text('Second'),
                    ),
                  ],
                ),
              ),
              pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
                settings: settings,
                pageBuilder: (context, _, _) => builder(context),
              ),
            ),
          );
          Focus.of(tester.element(find.text('Open'))).requestFocus();
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect((autofocus ? second : first).hasPrimaryFocus, isTrue);
          c.close();
          await tester.pumpAndSettle();
        }
      },
    );
  }
  for (final modal in [false, true]) {
    testWidgets(
      'a touch-opened dialog takes panel focus unless an editor is selected (modal=$modal)',
      (tester) async {
        final c = DialogController<void, void>(controlledOpen: false);
        final editor = FocusNode();
        final text = TextEditingController();
        addTearDown(editor.dispose);
        addTearDown(text.dispose);
        for (final chosen in [false, true]) {
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xffffffff),
              home: SdkDialog<void, void>(
                title: 'Preview',
                trigger: 'Open',
                controller: c,
                modal: modal,
                initialFocus: chosen ? editor : null,
                content: (_) => EditableText(
                  controller: text,
                  focusNode: editor,
                  autofocus: true,
                  style: const TextStyle(),
                  cursorColor: const Color(0xff000000),
                  backgroundCursorColor: const Color(0xffffffff),
                ),
              ),
              pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
                settings: settings,
                pageBuilder: (context, _, _) => builder(context),
              ),
            ),
          );
          await tester.tap(find.text('Open'));
          c.syncOpen(true);
          await tester.pumpAndSettle();
          final expected = chosen
              ? editor
              : Focus.of(tester.element(find.text('Preview')));
          expect(expected.hasPrimaryFocus, isTrue);
          expect(tester.testTextInput.isVisible, chosen);
          c.syncOpen(false);
          await tester.pumpAndSettle();
        }
      },
    );
  }
  for (final outerModal in [true, false]) {
    for (final childKind in ['nonmodal dialog', 'modal dialog', 'popover']) {
      testWidgets(
        'route Back reaches a nested $childKind first (outer modal=$outerModal)',
        (tester) async {
          final nav = GlobalKey<NavigatorState>();
          final reasons = <PopupReason>[];
          void change(PopupOpenChange<PopupReason, void> change) {
            if (change.value) return;
            reasons.add(change.reason);
            if (reasons.length == 1) change.cancel();
          }

          final outer = DialogController<void, void>();
          final inner = DialogController<void, void>(onOpenChange: change);
          final preview = PopoverController<void, void>(onOpenChange: change);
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
            PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Center(
                child: SdkDialog<void, void>(
                  title: 'Parent',
                  trigger: 'Open parent',
                  controller: outer,
                  modal: outerModal,
                  content: (_) => childKind == 'popover'
                      ? SdkPopover<void, void>(
                          label: 'Preview',
                          trigger: 'Open child',
                          controller: preview,
                          content: (_) => const Text('Inside'),
                        )
                      : SdkDialog<void, void>(
                          title: 'Child',
                          trigger: 'Open child',
                          controller: inner,
                          modal: childKind == 'modal dialog',
                          content: (_) => const Text('Inside'),
                        ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Open parent'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Open child'));
          await tester.pumpAndSettle();
          Future<void> back() async {
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
          }

          await back();
          expect(find.text('Inside'), findsOneWidget);
          expect(outer.isOpen, isTrue);
          await back();
          expect(reasons, [PopupReason.back, PopupReason.back]);
          expect(find.text('Inside'), findsNothing);
          expect(outer.isOpen, isTrue);
          await back();
          expect(outer.isOpen, isFalse);
          expect(find.text('Open parent'), findsOneWidget);
          await back();
          expect(find.text('Home'), findsOneWidget);
        },
      );
    }
  }
  for (final kind in ['popover', 'nonmodal dialog', 'modal dialog']) {
    testWidgets('a $kind shortcut returns to the invoking editor selection', (
      tester,
    ) async {
      final editor = FocusNode(), inside = FocusNode();
      final text = TextEditingController(text: 'abcdefgh');
      addTearDown(editor.dispose);
      addTearDown(inside.dispose);
      addTearDown(text.dispose);
      final preview = PopoverController<void, void>();
      final dialog = DialogController<void, void>();
      Widget content(void _) =>
          Focus(focusNode: inside, child: const Text('Panel content'));
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EditableText(
                    controller: text,
                    focusNode: editor,
                    style: const TextStyle(),
                    cursorColor: const Color(0xff000000),
                    backgroundCursorColor: const Color(0xffffffff),
                  ),
                  if (kind == 'popover')
                    SdkPopover<void, void>(
                      controller: preview,
                      label: 'Preview',
                      trigger: 'Open',
                      triggerShortcut: 'Control+i',
                      initialFocusNode: inside,
                      content: content,
                    )
                  else
                    SdkDialog<void, void>(
                      controller: dialog,
                      title: 'Dialog',
                      trigger: 'Open',
                      triggerShortcut: 'Control+i',
                      initialFocus: inside,
                      modal: kind == 'modal dialog',
                      content: content,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      editor.requestFocus();
      await tester.pump();
      const selection = TextSelection(baseOffset: 6, extentOffset: 2);
      text.selection = selection;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyI);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(inside.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(editor.hasPrimaryFocus, isTrue);
      expect(text.selection, selection);
    });
  }
  testWidgets(
    'a nonmodal dialog follows its detached opener in both directions',
    (tester) async {
      final c = DialogController<void, void>();
      final first = FocusNode(), after = FocusNode();
      addTearDown(first.dispose);
      addTearDown(after.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SdkDialog<void, void>(
                    controller: c,
                    trigger: 'Primary',
                    title: 'Dialog',
                    modal: false,
                    content: (_) => Focus(
                      focusNode: first,
                      child: const Text('Panel content'),
                    ),
                  ),
                  SdkDialogTrigger<void, void>(
                    controller: c,
                    label: 'Detached',
                  ),
                  Focus(focusNode: after, child: const Text('After')),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final owner = Focus.of(tester.element(find.text('Detached')));
      owner.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(c.isOpen, isTrue);
      owner.requestFocus();
      await tester.pump();
      expect(owner.hasPrimaryFocus, isTrue);
      Future<void> tab({bool back = false}) async {
        if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
      }

      await tab();
      expect(first.hasPrimaryFocus, isTrue);
      await tab(back: true);
      expect(owner.hasPrimaryFocus, isTrue);
      await tab();
      await tab();
      expect(
        Focus.of(tester.element(find.text('Close'))).hasPrimaryFocus,
        isTrue,
      );
      await tab();
      expect(after.hasPrimaryFocus, isTrue);
      expect(c.isOpen, isTrue);
    },
  );

  testWidgets(
    'detached trigger announces expansion only while the page is interactive',
    (tester) async {
      final c = DialogController<void, void>();
      var modal = true;
      late StateSetter update;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return Column(
                  children: [
                    SdkDialogTrigger<void, void>(
                      controller: c,
                      label: 'Detached',
                    ),
                    SdkDialog<void, void>(
                      controller: c,
                      title: 'Panel',
                      trigger: 'Primary',
                      modal: modal,
                      trapFocus: true,
                      content: (_) => const Text('Panel content'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Tristate expanded(String label) => tester
          .getSemantics(find.text(label))
          .getSemanticsData()
          .flagsCollection
          .isExpanded;
      expect(expanded('Detached'), Tristate.none);
      update(() => modal = false);
      await tester.pumpAndSettle();
      expect(expanded('Detached'), Tristate.isFalse);
      await tester.tap(find.text('Detached'));
      await tester.pumpAndSettle();
      expect(expanded('Detached'), Tristate.isTrue);
      expect(expanded('Primary'), Tristate.isFalse);
      c.close();
      await tester.pumpAndSettle();
      update(() => modal = true);
      await tester.pumpAndSettle();
      expect(expanded('Detached'), Tristate.none);
    },
  );

  for (final keepOpen in [false, true]) {
    testWidgets(
      'focus-only dialog wraps Tab and leaves the page interactive (keep open=$keepOpen)',
      (tester) async {
        final c = DialogController<void, void>(
          closeOnOutsidePress: keepOpen ? false : null,
        );
        final first = FocusNode(), outside = FocusNode();
        var taps = 0, trap = true;
        late StateSetter update;
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, __, ___) => StatefulBuilder(
                builder: (_, setState) {
                  update = setState;
                  return Column(
                    children: [
                      Focus(
                        focusNode: outside,
                        child: GestureDetector(
                          onTap: () {
                            taps++;
                            outside.requestFocus();
                          },
                          child: const Text('Outside'),
                        ),
                      ),
                      SdkDialog<void, void>(
                        title: 'Panel',
                        controller: c,
                        modal: false,
                        trapFocus: trap,
                        initialFocus: first,
                        content: (_) => Focus(
                          focusNode: first,
                          child: const Text('Inside'),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
        final session = c.open();
        await tester.pumpAndSettle();
        expect(first.hasPrimaryFocus, isTrue);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(Focus.of(tester.element(find.text('Close'))).hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(first.hasPrimaryFocus, isTrue);
        update(() => trap = false);
        await tester.pumpAndSettle();
        expect(
          first.nearestScope!.traversalEdgeBehavior,
          TraversalEdgeBehavior.parentScope,
        );
        update(() => trap = true);
        await tester.pumpAndSettle();
        expect(
          first.nearestScope!.traversalEdgeBehavior,
          TraversalEdgeBehavior.closedLoop,
        );
        await tester.tap(find.text('Outside'));
        await tester.pumpAndSettle();
        expect(taps, 1);
        expect(c.isOpen, keepOpen);
        if (keepOpen) {
          expect(outside.hasPrimaryFocus, isTrue);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(c.isOpen, isFalse);
        }
        expect(
          (await session!).reason,
          keepOpen ? PopupReason.escapeKey : PopupReason.outsidePress,
        );
        await tester.pumpWidget(const SizedBox());
        first.dispose();
        outside.dispose();
      },
    );
  }

  for (final family in [
    'menu',
    'dialog',
    'nonmodal dialog',
    'popover',
    'date picker',
  ]) {
    for (final (openNext, skipReturn) in [
      (false, false),
      (true, false),
      if (family == 'menu' || family == 'date picker') (false, true),
    ]) {
      testWidgets('owner close uses current focus unless a second popup opens '
          '($family, next=$openNext, skip=$skipReturn)', (tester) async {
        final first = PopoverController<void, void>(controlledOpen: false);
        final second = PopoverController<void, void>();
        final picker = DatePickerController(controlledOpen: false);
        final menu = SdkMenuController(const [
          MenuEntry('one', 'First option'),
        ], controlledOpen: false);
        void sync(bool open) {
          if (family == 'menu') {
            menu.syncOpen(open);
          } else if (family == 'date picker') {
            picker.syncOpen(open);
          } else {
            first.syncOpen(open);
          }
        }

        final old = FocusNode(),
            updated = FocusNode(),
            inside = FocusNode(),
            next = FocusNode();
        var destination = old, returnFocus = true;
        late StateSetter rebuild;
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, __, ___) => StatefulBuilder(
                builder: (_, setState) {
                  rebuild = setState;
                  Widget content(void _) =>
                      Focus(focusNode: inside, child: const Text('Inside'));
                  return Column(
                    children: [
                      Focus(focusNode: old, child: const Text('Old')),
                      Focus(focusNode: updated, child: const Text('Updated')),
                      if (family == 'date picker')
                        SdkDatePicker(
                          label: 'Day',
                          controller: picker,
                          finalFocus: destination,
                          returnFocus: returnFocus,
                        )
                      else if (family == 'menu')
                        SdkMenu(
                          label: 'Menu',
                          controller: menu,
                          finalFocus: destination,
                          returnFocus: returnFocus,
                        )
                      else if (family == 'popover')
                        SdkPopover<void, void>(
                          controller: first,
                          label: 'First',
                          trigger: 'Open',
                          initialFocusNode: inside,
                          finalFocusNode: destination,
                          content: content,
                        )
                      else
                        SdkDialog<void, void>(
                          controller: first,
                          title: 'First',
                          modal: family == 'dialog',
                          initialFocus: inside,
                          finalFocus: destination,
                          content: content,
                        ),
                      SdkPopover<void, void>(
                        controller: second,
                        label: 'Second',
                        trigger: 'Next',
                        initialFocusNode: next,
                        content: (_) => Focus(
                          focusNode: next,
                          child: const Text('Next action'),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
        sync(true);
        await tester.pumpAndSettle();
        if (family == 'menu') {
          expect(find.text('First option'), findsOneWidget);
        } else if (family == 'date picker') {
          expect(find.byType(SdkCalendar), findsOneWidget);
        } else {
          expect(inside.hasPrimaryFocus, isTrue);
        }
        sync(false);
        rebuild(() {
          destination = updated;
          returnFocus = !skipReturn;
        });
        if (openNext) second.open();
        await tester.pumpAndSettle();
        expect((openNext ? next : updated).hasPrimaryFocus, !skipReturn);
        expect(old.hasPrimaryFocus, isFalse);
        await tester.pumpWidget(const SizedBox());
        menu.dispose();
        for (final node in [old, updated, inside, next]) {
          node.dispose();
        }
      });
    }
  }

  testWidgets(
    'a detached dialog trigger takes over without an outside dismissal and toggles on its next press',
    (tester) async {
      final changes = <bool>[];
      final c = DialogController<String, void>(
        closeOnOutsidePress: true,
        onOpenChange: (e) => changes.add(e.value),
      );
      final inside = FocusNode();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Column(
              children: [
                SdkDialog(
                  controller: c,
                  modal: false,
                  title: 'Details',
                  trigger: 'First',
                  payload: 'one',
                  content: (payload) =>
                      Focus(focusNode: inside, child: Text(payload ?? '')),
                ),
                SdkDialogTrigger(
                  controller: c,
                  label: 'Second',
                  payload: 'two',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('First'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second'));
      await tester.pumpAndSettle();
      expect(changes, [true]);
      expect(c.payload, 'two');
      inside.requestFocus();
      await tester.pump();
      c.close();
      await tester.pumpAndSettle();
      expect(Focus.of(tester.element(find.text('Second'))).hasFocus, isTrue);
      await tester.tap(find.text('Second'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second'));
      await tester.pumpAndSettle();
      expect(changes, [true, false, true, false]);
      await tester.pumpWidget(const SizedBox());
      inside.dispose();
    },
  );

  testWidgets(
    'a detached dialog uses the observation row of its opening trigger',
    (tester) async {
      final registry = ObservationRegistry();
      final dialog = DialogController<String, void>();
      Widget trigger(String file) => SdkObservationRow(
        label: file,
        child: SdkDialogTrigger(
          label: 'Delete $file',
          payload: 'same',
          controller: dialog,
        ),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SdkObservationScope(
              registry: registry,
              child: Column(
                children: [
                  trigger('Report.pdf'),
                  trigger('Assets.zip'),
                  SdkDialog(
                    title: 'Delete file',
                    controller: dialog,
                    modal: false,
                    content: (_) => const Text('Confirm'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      AgentComponent snapshot() =>
          registry.snapshot(component: 'dialog').single;
      expect(snapshot().row, isNull);
      await tester.tap(find.text('Delete Assets.zip'));
      await tester.pumpAndSettle();
      expect(snapshot().row, 'Assets.zip');
      expect(
        (await registry.act([
          AgentStep('Report.pdf', 'setOpen', [false]),
        ])).status,
        AgentStatus.unavailable,
      );
      expect(
        (await registry.act([
          AgentStep('Assets.zip', 'setOpen', [false]),
        ])).status,
        AgentStatus.completed,
      );
      await tester.pumpAndSettle();
      expect(snapshot().row, isNull);
    },
  );

  testWidgets(
    'a shared overlay host renders queued confirmations and notifications',
    (tester) async {
      final overlays = createOverlays();
      final result = overlays.confirm(
        const ConfirmOptions('Publish report?', confirmLabel: 'Publish'),
      );
      overlays.toaster.show('Ready', persistent: true);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) =>
                SdkOverlayHost(registry: overlays, child: const SizedBox()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(overlays.hasHost, true);
      expect(find.text('Ready'), findsOneWidget);
      expect(find.text('Publish report?'), findsOneWidget);
      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();
      expect(await result, true);
      await tester.pumpWidget(const SizedBox());
      expect(overlays.hasHost, false);
    },
  );

  testWidgets('dialog honors the caller’s initial and final focus nodes', (
    tester,
  ) async {
    final dialog = DialogController<void, void>();
    final editor = FocusNode(), after = FocusNode();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Column(
            children: [
              Focus(focusNode: after, child: const Text('After')),
              SdkDialog(
                title: 'Dialog',
                controller: dialog,
                initialFocus: editor,
                finalFocus: after,
                content: (_) =>
                    Focus(focusNode: editor, child: const Text('Inside')),
              ),
            ],
          ),
        ),
      ),
    );
    dialog.open();
    await tester.pumpAndSettle();
    expect(editor.hasPrimaryFocus, true);
    dialog.close();
    await tester.pumpAndSettle();
    expect(after.hasPrimaryFocus, true);
    await tester.pumpWidget(const SizedBox());
    editor.dispose();
    after.dispose();
  });

  testWidgets(
    'persistent actions keep their element above nested modal routes',
    (tester) async {
      final parent = DialogController<void, void>(),
          inner = DialogController<void, void>();
      int calls = 0;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff222222),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => SdkDialog(
              title: 'Parent',
              controller: parent,
              persistentContent: (_) => Align(
                alignment: Alignment.topLeft,
                child: GestureDetector(
                  onTap: () => calls++,
                  child: const Text('Help'),
                ),
              ),
              content: (_) => SdkDialog(
                title: 'Inner',
                controller: inner,
                content: (_) => const Text('Nested'),
              ),
            ),
          ),
        ),
      );
      parent.open();
      await tester.pumpAndSettle();
      final element = tester.element(find.text('Help'));
      await tester.tap(find.text('Help'));
      inner.open();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Help'));
      expect(tester.element(find.text('Help')), same(element));
      expect(calls, 2);
      expect(inner.isOpen, true);
      inner.close();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Help'));
      expect(calls, 3);
      parent.close();
      await tester.pumpAndSettle();
      expect(find.text('Help'), findsNothing);
    },
  );

  testWidgets(
    'closing the parent settles its nested route during a pending action',
    (tester) async {
      final parent = DialogController<void, void>(),
          inner = DialogController<void, void>();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff222222),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => SdkDialog(
              title: 'Outer',
              controller: parent,
              content: (_) => SdkDialog(
                title: 'Inner',
                controller: inner,
                content: (_) => const Text('Content'),
              ),
            ),
          ),
        ),
      );
      parent.open();
      await tester.pumpAndSettle();
      final session = inner.open();
      await tester.pumpAndSettle();
      expect(inner.nested, true);
      expect(parent.stackDepth, 1);
      final gate = Completer<void>();
      final action = inner.pressClose(action: () => gate.future);
      parent.close();
      expect((await session!).reason, PopupReason.parentClose);
      gate.complete();
      expect(await action, false);
      expect(parent.stackDepth, 0);
      await tester.pumpAndSettle();
    },
  );
  testWidgets('modal completion runs after entrance and exit transition', (
    tester,
  ) async {
    final c = DialogController<void, void>(), completed = <bool>[];
    final destination = FocusNode(), editor = FocusNode();
    addTearDown(destination.dispose);
    addTearDown(editor.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Column(
            children: [
              Focus(focusNode: destination, child: const Text('Next step')),
              Focus(focusNode: editor, child: const Text('Editor')),
              SdkDialog(
                controller: c,
                title: 'Details',
                finalFocus: destination,
                onOpenChangeComplete: completed.add,
                content: (_) => const Text('Report'),
              ),
            ],
          ),
        ),
      ),
    );
    c.open();
    await tester.pump();
    expect(completed, isEmpty);
    await tester.pumpAndSettle();
    expect(completed, [true]);
    c.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(completed, [true]);
    expect(destination.hasPrimaryFocus, isTrue);
    editor.requestFocus();
    await tester.pumpAndSettle();
    expect(completed, [true, false]);
    expect(editor.hasPrimaryFocus, isTrue);
  });
  testWidgets('confirm host queues two questions and honors cancel', (
    tester,
  ) async {
    late BuildContext caller;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => SdkConfirmHost(
            child: Builder(
              builder: (ctx) {
                caller = ctx;
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    final first = sdkConfirm(
      caller,
      const ConfirmOptions('Overwrite?', confirmLabel: 'Overwrite'),
    );
    final second = sdkConfirm(caller, const ConfirmOptions('Archive?'));
    await tester.pumpAndSettle();
    expect(find.text('Overwrite?'), findsOneWidget);
    await tester.tap(find.text('Overwrite'));
    await tester.pumpAndSettle();
    expect(await first, true);
    expect(find.text('Archive?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await second, false);
  });

  testWidgets(
    'a route opens from an external controller and escape settles its result',
    (tester) async {
      final c = DialogController<String, String>();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkDialog(
                title: 'Confirm',
                trigger: 'Open',
                controller: c,
                content: (s) => Text(s ?? ''),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final result = c.open(payload: 'Changes pending');
      await tester.pumpAndSettle();
      expect(find.text('Changes pending'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(c.isOpen, false);
      expect(find.text('Changes pending'), findsNothing);
      final closed = await result!;
      expect(
        (closed.reason, closed.source),
        (PopupReason.escapeKey, ChangeSource.keyboard),
      );
    },
  );

  testWidgets('a confirmation is out of an agent\'s reach, and a double tap '
      'leaves the next question open', (tester) async {
    final registry = ObservationRegistry();
    final queue = ConfirmQueue<ConfirmOptions>();
    await tester.pumpWidget(
      SdkObservationScope(
        registry: registry,
        child: WidgetsApp(
          color: const Color(0xff000000),
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: SdkConfirmHost(queue: queue, child: const SizedBox.expand()),
        ),
      ),
    );
    expect(registry.snapshot(), isEmpty);
    // Opened without a question, it has nothing to approve.
    unawaited(queue.controller.open());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Continue'), findsNothing);
    queue.controller.close();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));

    final first = queue(const ConfirmOptions('Archive?'));
    bool? answer;
    unawaited(
      queue(const ConfirmOptions('Delete?')).then((value) => answer = value),
    );
    await tester.pumpAndSettle();
    expect(registry.snapshot(), isEmpty);
    await tester.tap(find.text('Continue'));
    expect(await first, true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Delete?'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(answer, isNull);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(answer, true);
  });
}
