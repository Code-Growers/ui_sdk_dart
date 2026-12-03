import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  for (final presentation in [
    PopupPresentation.popover,
    PopupPresentation.sheet,
  ]) {
    testWidgets(
      'a retained date picker keeps the calendar state and refocuses the day ($presentation)',
      (tester) async {
        final owner = DatePickerController(today: DateTime.utc(2026, 1, 15));
        var retain = true;
        late StateSetter rebuild;
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, __, ___) => StatefulBuilder(
                builder: (_, setState) {
                  rebuild = setState;
                  return SdkDatePicker(
                    label: 'Day',
                    controller: owner,
                    keepMounted: retain,
                    presentation: presentation,
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final all = find.byType(SdkCalendar, skipOffstage: false);
        expect(find.byType(SdkCalendar), findsNothing);
        final calendar = tester.state(all);
        for (var i = 0; i < 2; i++) {
          owner.setOpen(true);
          await tester.pumpAndSettle();
          expect(tester.state(find.byType(SdkCalendar)), same(calendar));
          final focus = FocusManager.instance.primaryFocus?.context;
          expect(
            focus?.findAncestorWidgetOfExactType<SdkCalendar>(),
            isNotNull,
          );
          owner.setOpen(false);
          await tester.pumpAndSettle();
          expect(find.byType(SdkCalendar), findsNothing);
          expect(tester.state(all), same(calendar));
          expect(
            FocusManager.instance.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<SdkCalendar>(),
            isNull,
          );
        }
        rebuild(() => retain = false);
        await tester.pumpAndSettle();
        expect(all, findsNothing);
      },
    );
  }
  testWidgets('owner close preserves focus outside the date picker', (
    tester,
  ) async {
    final c = DatePickerController(controlledOpen: false, dismissible: false);
    final outside = FocusNode(), preferred = FocusNode();
    addTearDown(outside.dispose);
    addTearDown(preferred.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Column(
            children: [
              Focus(focusNode: outside, child: const Text('Outside')),
              Focus(
                focusNode: preferred,
                child: const Text('Preferred return'),
              ),
              SdkDatePicker(label: 'Day', controller: c, finalFocus: preferred),
            ],
          ),
        ),
      ),
    );
    c.syncOpen(true);
    await tester.pumpAndSettle();
    outside.requestFocus();
    await tester.pump();
    expect(outside.hasPrimaryFocus, isTrue);
    c.syncOpen(false);
    await tester.pumpAndSettle();
    expect(outside.hasPrimaryFocus, isTrue);
  });
  testWidgets(
    'range trigger announces the committed dates and updates on clear',
    (tester) async {
      final c = DatePickerController(range: true, locale: 'en-US');
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff222222),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkDatePicker(label: 'Stay', controller: c),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.text('Choose dates');
      expect(tester.getSemantics(button).label, 'Choose dates');
      c.setValue([DateTime.utc(2026, 10, 16), DateTime.utc(2026, 10, 20)]);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(button).label,
        'Choose dates, Friday, October 16, 2026 to Tuesday, October 20, 2026',
      );
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(button).label, 'Choose dates');
    },
  );
  testWidgets(
    'Alt+Down in a date field focuses the calendar day for keyboard selection',
    (tester) async {
      final c = DatePickerController(initial: [DateTime.utc(2026, 12, 7)]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff222222),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkDatePicker(label: 'Release', controller: c),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(EditableText));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pumpAndSettle();
      expect(c.isOpen, true);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pumpAndSettle();
      expect(c.calendar.focused, DateTime.utc(2026, 11, 7));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose date'));
      await tester.pumpAndSettle();
      expect(c.calendar.focused, DateTime.utc(2026, 12, 7));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(c.calendar.focused, DateTime.utc(2026, 12, 8));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(c.value, [DateTime.utc(2026, 12, 8)]);
      expect(c.isOpen, false);
    },
  );
  testWidgets(
    'inherited language updates the editor and keeps unfinished typing',
    (tester) async {
      final c = DatePickerController(initial: [DateTime.utc(2026, 12, 7)]);
      late StateSetter update;
      var language = 'de';
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff222222),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (context, _, __) => StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return Localizations.override(
                  context: context,
                  locale: Locale(language),
                  child: SdkDatePicker(label: 'Date', controller: c),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      String editor() => tester
          .widget<EditableText>(find.byType(EditableText))
          .controller
          .text;
      expect(editor(), '07.12.2026');
      expect(c.calendar.weekStartsOn, 1);
      update(() => language = 'en');
      await tester.pumpAndSettle();
      expect(editor(), '12/07/2026');
      await tester.enterText(find.byType(EditableText), '15 mars');
      update(() => language = 'fr');
      await tester.pumpAndSettle();
      expect(editor(), '15 mars');
      expect(c.validDraft, true);
      expect(c.commit(0), true);
      expect(c.value.single.month, 3);
      expect(c.value.single.day, 15);
    },
  );
  testWidgets('calendar month control and preset update the picker editor', (
    tester,
  ) async {
    final day = DateTime.utc(2026, 4, 16);
    final c = DatePickerController(
      today: DateTime.utc(2026, 3, 1),
      min: DateTime.utc(2026, 3, 1),
      max: DateTime.utc(2026, 12, 1),
    );
    final preset = DatePickerPreset('Release day', [day]);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff222222),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Align(
            alignment: Alignment.topLeft,
            child: SdkDatePicker(
              label: 'Release',
              presentation: PopupPresentation.sheet,
              controller: c,
              monthSelectLabel: 'Month',
              yearSelectLabel: 'Year',
              presets: [preset],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('March'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('May'));
    await tester.tap(find.text('May'));
    await tester.pumpAndSettle();
    expect(c.calendar.month, DateTime.utc(2026, 5));
    await tester.tap(find.text('Release day'));
    await tester.pumpAndSettle();
    expect(c.value, [day]);
    expect(c.isOpen, false);
    expect(c.text(0), '04/16/2026');
  });
  testWidgets(
    'Form validates uncommitted drafts and saves only valid civil dates',
    (tester) async {
      final key = GlobalKey<FormState>(),
          c = DatePickerController(
            initial: [DateTime.utc(2026, 11, 1)],
            required: true,
            locale: 'de',
          );
      List<DateTime>? saved;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff222222),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Form(
              key: key,
              child: SdkDatePicker(
                label: 'Date',
                controller: c,
                onSaved: (value) => saved = value,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), '2026-11-31');
      expect(key.currentState!.validate(), false);
      key.currentState!.reset();
      await tester.pump();
      expect(c.text(0), '01.11.2026');
      await tester.enterText(find.byType(EditableText), '7. Dezember 2026');
      expect(key.currentState!.validate(), true);
      key.currentState!.save();
      expect(saved, [DateTime.utc(2026, 12, 7)]);
    },
  );
  testWidgets('typing and calendar selection update the same committed date', (
    tester,
  ) async {
    final picker = DatePickerController(today: DateTime.utc(2024, 2, 29));
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff222222),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Align(
            alignment: Alignment.topLeft,
            child: SdkDatePicker(label: 'Release date', controller: picker),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '2024-03-12');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(picker.value.single, DateTime.utc(2024, 3, 12));
    await tester.tap(find.text('Choose date'));
    await tester.pumpAndSettle();
    expect(find.text('March 2024'), findsOneWidget);
    await tester.tap(find.text('14'));
    await tester.pumpAndSettle();
    expect(picker.value.single, DateTime.utc(2024, 3, 14));
    expect(picker.isOpen, isFalse);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '03/14/2024',
    );
  });
}
