import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  for (final side in ToastSide.values) {
    testWidgets('placed $side toasts respect the safe area and keyboard', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.padding = const FakeViewPadding(
        top: 28,
        left: 12,
        right: 16,
        bottom: 20,
      );
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewInsets);
      final queue = Toaster()
        ..show('Notification', persistent: true, dismissible: false);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkToastRegion(toaster: queue, placed: true, side: side),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final toast = find.text('Notification');
      expect(tester.getTopRight(toast).dx, 374);
      final bottom = side == ToastSide.bottom;
      double edge() =>
          bottom ? tester.getBottomLeft(toast).dy : tester.getTopLeft(toast).dy;
      expect(edge(), bottom ? 824 : 28);
      tester.view.padding = const FakeViewPadding(top: 28, left: 12, right: 16);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      expect(edge(), bottom ? 604 : 28);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(edge(), bottom ? 844 : 28);
    });
  }

  // Port of upstream toast-above-persistent.test.ts: the placed region stays
  // above another persistent layer attached after it, and after a modal
  // route raises them.
  testWidgets(
    'the toast region stays above a persistent layer attached after it',
    (tester) async {
      final q = Toaster(), dialog = DialogController<void, void>();
      late BuildContext page;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (context, _, _) {
              page = context;
              return Column(
                children: [
                  SdkDialog(
                    title: 'Dialog',
                    controller: dialog,
                    content: (_) => const Text('Dialog content'),
                  ),
                  SdkToastRegion(toaster: q, placed: true),
                ],
              );
            },
          ),
        ),
      );
      q.show('Saved', persistent: true);
      await tester.pumpAndSettle();
      var covered = 0;
      final window = OverlayEntry(
        builder: (_) => Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => covered++,
          ),
        ),
      );
      final release = PersistentOverlay.attach(Overlay.of(page), window);
      addTearDown(release);
      await tester.pumpAndSettle();
      expect(find.text('Saved').hitTestable(), findsOneWidget);
      dialog.open();
      await tester.pumpAndSettle();
      expect(find.text('Saved').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Saved'));
      expect(covered, 0);
      dialog.close();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('a placed toast stays interactive after a modal route opens', (
    tester,
  ) async {
    final q = Toaster(), dialog = DialogController<void, void>();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Column(
            children: [
              SdkDialog(
                title: 'Dialog',
                controller: dialog,
                content: (_) => const Text('Dialog content'),
              ),
              SdkToastRegion(
                toaster: q,
                placed: true,
                closeLabel: 'Dismiss toast',
              ),
            ],
          ),
        ),
      ),
    );
    q.show('Saved', persistent: true);
    await tester.pumpAndSettle();
    final before = tester.element(find.text('Saved'));
    dialog.open();
    await tester.pumpAndSettle();
    expect(tester.element(find.text('Saved')), same(before));
    await tester.tap(find.text('Dismiss toast'));
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsNothing);
    expect(dialog.isOpen, true);
    dialog.close();
    await tester.pumpAndSettle();
  });

  testWidgets('drag moves a toast with the pointer and dismisses on release', (
    tester,
  ) async {
    final q = Toaster();
    q.show('Swipe me', persistent: true);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) =>
              Center(child: SdkToastRegion(toaster: q)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final label = find.text('Swipe me');
    final initial = tester.getCenter(label);
    final gesture = await tester.startGesture(initial);
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(100, 0));
    await tester.pump();
    expect(tester.getCenter(label).dx, greaterThan(initial.dx + 80));
    expect(q.entries, hasLength(1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(q.entries, isEmpty);
    expect(label, findsNothing);
  });
  testWidgets(
    'shows newest visible entries and supports focus, Escape and actions',
    (tester) async {
      final q = Toaster(), gate = Completer<void>();
      q.show(
        'First',
        persistent: true,
        action: ToastAction('Undo', run: () => gate.future),
      );
      q.show('Second', persistent: true);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) =>
                Center(child: SdkToastRegion(toaster: q, maxVisible: 1)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('First'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.f6);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('First'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await tester.pump();
      expect(q.pending(q.entries.first.id), isTrue);
      gate.complete();
      await tester.pumpAndSettle();
      expect(q.entries, isEmpty);
    },
  );

  // Ports of the upstream toast-attention.test.ts cases for a shared shortcut.
  for (final newest in [0, 1]) {
    testWidgets(
      'a shortcut two regions share moves focus to the newest toast, in region $newest',
      (tester) async {
        final toasters = [Toaster(), Toaster()], opener = FocusNode();
        addTearDown(opener.dispose);
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Column(
                children: [
                  Focus(focusNode: opener, child: const Text('Opener')),
                  for (final toaster in toasters)
                    SdkToastRegion(toaster: toaster),
                ],
              ),
            ),
          ),
        );
        toasters[1 - newest].show('Saved', persistent: true);
        toasters[newest].show('Deleted', persistent: true);
        await tester.pumpAndSettle();
        opener.requestFocus();
        await tester.pump();
        bool inToast(String title) =>
            Focus.of(tester.element(find.text(title))).hasFocus;
        await tester.sendKeyEvent(LogicalKeyboardKey.f6);
        await tester.pumpAndSettle();
        expect(inToast('Deleted'), isTrue);
        expect(inToast('Saved'), isFalse);
        await tester.sendKeyEvent(LogicalKeyboardKey.f6);
        await tester.pumpAndSettle();
        expect(opener.hasPrimaryFocus, isTrue);
      },
    );
  }
}
