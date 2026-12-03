import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  for (final detached in [false, true]) {
    testWidgets(
      'Tab follows the popover opener across its overlay (detached=$detached)',
      (tester) async {
        final c = PopoverController<void, void>();
        final first = FocusNode(debugLabel: 'first'),
            last = FocusNode(debugLabel: 'last');
        final after = FocusNode(debugLabel: 'after');
        for (final node in [first, last, after]) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SdkPopover<void, void>(
                      controller: c,
                      trigger: 'Built in',
                      label: 'Preview',
                      initialFocus: PopoverFocus.none,
                      content: (_) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Focus(focusNode: first, child: const Text('First')),
                          Focus(focusNode: last, child: const Text('Last')),
                        ],
                      ),
                    ),
                    if (detached)
                      SdkPopoverTrigger<void, void>(
                        controller: c,
                        child: const Text('Detached'),
                      ),
                    Focus(focusNode: after, child: const Text('After')),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final trigger = find.text(detached ? 'Detached' : 'Built in');
        final owner = Focus.of(tester.element(trigger));
        owner.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(c.isOpen, isTrue);
        expect(owner.hasPrimaryFocus, isTrue);
        Future<void> tab({bool back = false}) async {
          if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pumpAndSettle();
        }

        await tab();
        expect(first.hasPrimaryFocus, isTrue, reason: 'trigger enters popup');
        await tab(back: true);
        expect(
          owner.hasPrimaryFocus,
          isTrue,
          reason: 'first control returns to trigger',
        );
        expect(c.isOpen, isTrue);
        await tab();
        await tab();
        expect(last.hasPrimaryFocus, isTrue, reason: 'interior tab order');
        await tab();
        expect(
          after.hasPrimaryFocus,
          isTrue,
          reason: 'last control resumes after opener',
        );
        expect(c.isOpen, isFalse);
      },
    );
  }
  for (final kind in ['popover', 'popover with arrow', 'menu with arrow']) {
    testWidgets(
      '$kind flips above its anchor when the keyboard covers the preferred side',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetViewInsets);

        const arrow = SizedBox(key: ValueKey('arrow'), width: 10, height: 6);
        final widget = kind == 'menu with arrow'
            ? SdkMenu(
                label: 'Open',
                gap: 4,
                controller: SdkMenuController(const [
                  MenuEntry('one', 'First'),
                  MenuEntry('two', 'Second'),
                ]),
                presentation: PopupPresentation.popover,
                arrowBuilder: (_) => arrow,
              )
            : SdkPopover(
                label: 'Preview',
                trigger: 'Open',
                controller: PopoverController<void, void>(),
                arrow: kind == 'popover with arrow' ? arrow : null,
                content: (_) =>
                    const SizedBox(height: 60, child: Text('First')),
              );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Center(child: widget),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final trigger = find.text('Open');
        final row = find.text('First');
        await tester.tap(trigger);
        await tester.pumpAndSettle();
        final original = tester.getTopLeft(row).dy;
        expect(original, greaterThan(tester.getBottomLeft(trigger).dy));
        tester.view.viewInsets = const FakeViewPadding(bottom: 412);
        await tester.pumpAndSettle();
        expect(
          tester.getBottomLeft(row).dy,
          lessThan(tester.getTopLeft(trigger).dy),
        );
        if (kind.endsWith('with arrow')) {
          expect(
            tester.getCenter(find.byKey(const ValueKey('arrow'))).dy,
            closeTo(tester.getTopLeft(trigger).dy - 4, 1),
          );
        }
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(row).dy, closeTo(original, 1));
      },
    );
  }

  testWidgets(
    'a touch focuses the popup, hover leaves focus in place, and keyboard opens the editor',
    (tester) async {
      final c = PopoverController<void, void>();
      final editor = FocusNode(), before = FocusNode();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Focus(focusNode: before, child: const Text('Before')),
                  SdkPopover(
                    controller: c,
                    trigger: 'Open',
                    label: 'Preview',
                    content: (_) =>
                        Focus(focusNode: editor, child: const Text('Editor')),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      before.requestFocus();
      await tester.pump();
      c.open(reason: PopupReason.triggerHover);
      await tester.pumpAndSettle();
      expect(before.hasPrimaryFocus, isTrue);
      c.close();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final popupScope = FocusScope.of(tester.element(find.text('Editor')));
      expect(popupScope.hasPrimaryFocus, isTrue);
      c.close();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(editor.hasPrimaryFocus, isTrue);
      await tester.pumpWidget(const SizedBox());
      editor.dispose();
      before.dispose();
    },
  );

  testWidgets('popover completion runs after entrance and exit transition', (
    tester,
  ) async {
    final c = PopoverController<String, void>(), completed = <bool>[];
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => SdkPopover(
            controller: c,
            label: 'Details',
            trigger: 'Show',
            transitionDuration: const Duration(milliseconds: 120),
            onOpenChangeComplete: completed.add,
            content: (payload) => Text(payload ?? 'No record'),
          ),
        ),
      ),
    );
    c.open(payload: 'Report');
    await tester.pump();
    expect(completed, isEmpty);
    await tester.pumpAndSettle();
    expect(completed, [true]);
    c.close();
    await tester.pump();
    expect(completed, [true]);
    expect(find.text('Report'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(completed, [true, false]);
    expect(c.payload, 'Report');
  });

  testWidgets('second trigger reanchors one open popover without closing', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    String? row() => registry.snapshot(component: 'popover').single.row;
    final changes = <bool>[];
    final c = PopoverController<String, String>(
      onOpenChange: (e) => changes.add(e.value),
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
                    label: 'First record',
                    child: SdkPopover(
                      controller: c,
                      trigger: 'First',
                      label: 'Details',
                      payload: 'A',
                      gap: 0,
                      align: PopupAlign.start,
                      content: (p) => Text('Result $p'),
                    ),
                  ),
                  const SizedBox(width: 50),
                  SdkObservationRow(
                    label: 'Second record',
                    child: SdkPopoverTrigger(
                      controller: c,
                      payload: 'B',
                      child: const Text('Second'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(row(), isNull);
    await tester.tap(find.text('First'));
    await tester.pumpAndSettle();
    expect(row(), 'First record');
    c.open(payload: 'virtual', anchor: (x: 120, y: 80, width: 10, height: 15));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Result virtual')),
      const Offset(120, 95),
    );
    await tester.tap(find.text('Second'));
    await tester.pumpAndSettle();
    expect(changes, [true]);
    expect(c.payload, 'B');
    expect(row(), 'Second record');
    expect(
      tester.getTopLeft(find.text('Result B')),
      tester.getBottomLeft(find.text('Second')),
    );
    c.close();
    await tester.pumpAndSettle();
    expect(row(), isNull);
  });

  testWidgets(
    'anchored overlay opens with payload, escapes and allows an outside action',
    (tester) async {
      final sources = <ChangeSource>[];
      final c = PopoverController<String, int>(
        onOpenChange: (e) => sources.add(e.source),
      );
      var outside = 0;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () => outside++,
                    child: const Text('Outside'),
                  ),
                  SdkPopover(
                    controller: c,
                    label: 'Details',
                    trigger: 'Show',
                    payload: 'Build',
                    content: (p) => Text('Details for $p'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      expect(find.text('Details for Build'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Details for Build')).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.text('Show')).dy),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(c.isOpen, isFalse);
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Outside'));
      await tester.pumpAndSettle();
      expect(c.isOpen, isFalse);
      expect(outside, 1);
      expect(sources, [
        ChangeSource.touch,
        ChangeSource.keyboard,
        ChangeSource.touch,
        ChangeSource.touch,
      ]);
    },
  );
}
