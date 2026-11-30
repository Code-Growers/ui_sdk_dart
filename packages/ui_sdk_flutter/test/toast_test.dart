import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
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
}
